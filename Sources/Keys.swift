import SwiftUI
import Security
struct KeyInput {
    var text="",repeated="",sequence="",file=""
    func value(for mode:Method)->String {
        switch mode {
        case .paired:return text+":"+sequence
        case .pattern,.emoji,.colors,.symbols:return sequence
        case .file:return file
        case .combined:return file+":"+text
        default:return text
        }
    }
}
enum WordBank {
    static let words:[String]={
        guard let url=Bundle.main.url(forResource:"eff_large_wordlist",withExtension:"txt"),let text=try? String(contentsOf:url,encoding:.utf8) else{return []}
        return text.split(separator:"\n").compactMap{line in
            let tokens=line.split(separator:"\t");return tokens.count==2 ? String(tokens[1]):nil
        }
    }()
    static func generate()->String? {
        guard words.count==7776 else{return nil}
        var rng=SystemRandomNumberGenerator()
        return (0..<6).map{_ in words.randomElement(using:&rng)!}.joined(separator:" ")
    }
}
struct KeyFilePicker:View {
    @Binding var key:String
    var canGenerate:Bool
    @Binding var message:String
    var body:some View {
        HStack{
            if key.isEmpty {
                if canGenerate {Button("Create key file…"){generate()}.buttonStyle(SecondaryAction())}
                Button("Choose key file…"){choose()}.buttonStyle(SecondaryAction())
            }else{
                Label("Key file loaded",systemImage:"checkmark.circle.fill").foregroundStyle(Color.pine)
                Spacer();Button("Clear"){key=""}.buttonStyle(.link)
            }
        }.frame(maxWidth:.infinity,alignment:.leading).box(10)
    }
    func generate(){
        let panel=NSSavePanel();panel.nameFieldStringValue="Prife-"+String(UUID().uuidString.prefix(6))+".prifekey"
        panel.message="Save this secret file separately from your vault. You will need it each time you unlock."
        guard panel.runModal() == .OK,let url=panel.url else{return}
        var bytes=[UInt8](repeating:0,count:32)
        guard SecRandomCopyBytes(kSecRandomDefault,32,&bytes)==errSecSuccess else{message="Key generation failed.";return}
        let data=Data(bytes)
        do{
            try data.write(to:url,options:.withoutOverwriting)
            try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:url.path)
            key=data.base64EncodedString();message=""
        }catch{message="Use a new filename in a writable folder."}
    }
    func choose(){
        let panel=NSOpenPanel()
        guard panel.runModal() == .OK,let url=panel.url else{return}
        guard let size=try? url.resourceValues(forKeys:[.fileSizeKey]).fileSize,size==32,
              let bytes=try? Data(contentsOf:url),bytes.count==32 else{message="Choose a 32-byte Prife key file.";return}
        key=bytes.base64EncodedString();message=""
    }
}
struct SequenceInput:View {
    var mode:Method
    @Binding var sequence:String
    let glyphs=["moon","diamond","umbrella","camera","bolt","key","cloud","bell","heart","pencil","drop","star","leaf","house","tent","flame","book","eye","sun.max","cup.and.saucer","airplane","gift","clock","music.note"]
    let emoji=["🍎","🌙","🦊","🪴","🐋","🍒","🚲","🌻","🍉","🎈","🍄","🚀","🌊","🐝","🌵","🦋","🎲","🍐","🧩","🐌","🏠","⚽","🐧","🍋"]
    let colors=[0xF1BC34,0xC95042,0x92D5AF,0x2A7161,0x675EBF,0xF9975C,0xE56088,0x67412E,0x2356A7,0x75CDF5,0xD4A4FA,0xBADE63,0x992C78,0x8D908E,0x1B1D25,0xF9F1C8]
    let names=["Gold","Red","Mint","Forest","Purple","Orange","Pink","Brown","Blue","Sky","Lilac","Lime","Plum","Gray","Black","Cream"]
    var body:some View{
        VStack(spacing:9){
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:7),count:mode == .colors ? 8:6),spacing:7){
                ForEach(0..<(mode == .colors ? 16:24),id:\.self){i in
                    Button{sequence.append(Method.tokens[i])}label:{
                        Group{
                            if mode == .symbols {Image(systemName:glyphs[i]).font(.title3)}
                            else if mode == .emoji {Text(emoji[i]).font(.title2)}
                            else {Circle().fill(Color(hex:colors[i])).frame(width:26,height:26)}
                        }.frame(maxWidth:.infinity,minHeight:35).contentShape(Rectangle()).background(Color.mist,in:RoundedRectangle(cornerRadius:7))
                    }.buttonStyle(.plain).accessibilityLabel(mode == .colors ? names[i]:mode == .emoji ? emoji[i]:glyphs[i])
                }
            }
            HStack{
                Text("\(sequence.count) selected").captionStyle()
                Spacer()
                Glyph("delete.left","Undo last"){if !sequence.isEmpty {sequence.removeLast()}}
                Button("Clear"){sequence=""}.buttonStyle(.link)
            }
        }
    }
}
