import Foundation
import CommonCrypto
import CryptoKit
import Security

enum Method:UInt8, CaseIterable,Identifiable {
    case password=1, pin, pattern, words, symbols, emoji, colors, paired, file, combined
    var id:UInt8 {rawValue}
    var title:String {
        ["Password","PIN","Pattern","Passphrase","Symbol sequence","Emoji sequence","Color sequence","PIN + pattern","Key file","Password + key file"][Int(rawValue)-1]
    }
    var icon:String {
        ["key","number","circle.grid.3x3","text.word.spacing","heart","face.smiling","paintpalette","square.grid.3x3","doc.badge.gearshape","lock.doc"][Int(rawValue)-1]
    }
    var hint:String {
        switch self {
        case .password:return "At least 15 characters"
        case .pin:return "At least 10 digits"
        case .pattern:return "Connect at least 10 different dots"
        case .words:return "At least 6 words and 20 characters"
        case .symbols,.emoji,.colors:return "Choose at least 12 in order, with 5 different tiles"
        case .paired:return "Use a 6+ digit PIN and connect 10+ dots"
        case .file:return "Choose a Prife key file"
        case .combined:return "Choose a key file and use a 15+ character password"
        }
    }
    var visual:Bool {[Method.pattern,.symbols,.emoji,.colors,.paired].contains(self)}
    var usesFile:Bool {self == .file || self == .combined}
    var staged:Bool {visual || usesFile}
    static let tokens=Array("ABCDEFGHIJKLMNOPQRSTUVWX")
    func valid(_ s:String)->Bool {
        switch self {
        case .password:return s.count>=15 && !s.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty
        case .pin:return s.count>=10 && s.allSatisfy{$0.isASCII && $0.isNumber}
        case .pattern:return s.count>=10 && Set(s).count==s.count && s.allSatisfy{"ABCDEFGHIJKLMNOP".contains($0)}
        case .words:return s.count>=20 && s.split(whereSeparator:{$0.isWhitespace}).count>=6
        case .symbols,.colors,.emoji:
            return s.count>=12 && Set(s).count>=5 && s.allSatisfy{Self.tokens.prefix(self == .colors ? 16:24).contains($0)}
        case .paired:
            let pair=s.split(separator:":",maxSplits:1)
            return pair.count==2 && pair[0].count>=6 && pair[0].allSatisfy{$0.isASCII && $0.isNumber} && Method.pattern.valid(String(pair[1]))
        case .file:return Data(base64Encoded:s)?.count==32
        case .combined:
            let parts=s.split(separator:":",maxSplits:1)
            return parts.count==2 && Method.file.valid(String(parts[0])) && Method.password.valid(String(parts[1]))
        }
    }
}
enum VaultError:Error {case invalid,random,derive}
struct Vault {
    static let magic=Data("PRIFE01".utf8)
    static let headerLength=magic.count+1+16
    let header:Data
    let key:SymmetricKey
    static func method(_ data:Data)throws->Method {
        guard data.count>=headerLength, data.starts(with:magic),let m=Method(rawValue:data[magic.count]) else {throw VaultError.invalid}
        return m
    }
    init(_ secret:String, header:Data)throws {
        self.header=Data(header.prefix(Self.headerLength))
        _=try Self.method(header)
        let salt=[UInt8](self.header.suffix(16))
        var output=[UInt8](repeating:0,count:32)
        let password=secret.precomposedStringWithCanonicalMapping
        let status=password.withCString { ptr in
            CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2),ptr,password.utf8.count,salt,salt.count,CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),600_000,&output,32)
        }
        guard status==kCCSuccess else {throw VaultError.derive}
        key=SymmetricKey(data:output)
        _ = output.withUnsafeMutableBytes{memset_s($0.baseAddress,32,0,32)}
    }
    init(_ secret:String,method:Method)throws {
        guard method.valid(secret) else {throw VaultError.invalid}
        var salt=[UInt8](repeating:0,count:16)
        guard SecRandomCopyBytes(kSecRandomDefault,16,&salt)==errSecSuccess else {throw VaultError.random}
        try self.init(secret,header:Self.magic+Data([method.rawValue])+Data(salt))
    }
    func seal(_ library:Library)throws->Data {
        let encoder=PropertyListEncoder()
        encoder.outputFormat = .binary
        let plain=try encoder.encode(library)
        let box=try AES.GCM.seal(plain,using:key,authenticating:header)
        guard let body=box.combined else {throw VaultError.invalid}
        return header+body
    }
    func open(_ bytes:Data)throws->Library {
        guard bytes.starts(with:header) else {throw VaultError.invalid}
        let box=try AES.GCM.SealedBox(combined:bytes.dropFirst(header.count))
        let plain=try AES.GCM.open(box,using:key,authenticating:header)
        return try PropertyListDecoder().decode(Library.self,from:plain)
    }
    func write(_ library:Library,to url:URL)throws {
        try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        try seal(library).write(to:url,options:.atomic)
    }
}
