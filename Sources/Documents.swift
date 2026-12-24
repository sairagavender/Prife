import SwiftUI

enum FileKind:String,CaseIterable,Identifiable {
    case text="txt",rich="rtf",markdown="md",table="csv"
    var id:String{rawValue}
    var title:String{
        switch self{case .text:return "Plain text";case .rich:return "Rich text";case .markdown:return "Markdown";case .table:return "Table"}
    }
    var label:String{title+"  ."+rawValue}
    var block:Kind{
        switch self{case .text:return .code;case .rich:return .text;case .markdown:return .markdown;case .table:return .grid}
    }
    func make(_ name:String)->Page {
        let suffix="."+rawValue
        let title=name.lowercased().hasSuffix(suffix) ? name:name+suffix
        return Page(title:title,icon:block.icon,blocks:[Block(block)],fileKind:rawValue)
    }
    func bytes(_ value:Block)->Data? {
        switch self{
        case .text,.markdown:return Data(value.text.utf8)
        case .rich:
            if let data=value.data,value.kind == .text{return data}
            let a=NSAttributedString(string:value.text)
            return a.rtf(from:NSRange(location:0,length:a.length),documentAttributes:[:])
        case .table:
            let rows=value.cells.map{row in
                row.map{cell in "\"" + cell.replacingOccurrences(of:"\"",with:"\"\"") + "\""}.joined(separator:",")
            }
            return Data(rows.joined(separator:"\r\n").utf8)
        }
    }
}
struct ExportBlock:View {
    var s:Store
    var pageID:UUID
    var block:Block
    var formats:[FileKind] {
        switch block.kind{
        case .text:return [.rich,.text]
        case .markdown:return [.markdown,.text]
        case .grid:return [.table]
        case .heading,.quote,.code,.banner,.sticky:return [.text]
        default:return []
        }
    }
    var body:some View {
        if !formats.isEmpty {
            Menu("Export unencrypted block"){
                ForEach(formats){format in Button(format.label+"…"){save(format)}}
            }
        }
    }
    func save(_ format:FileKind){
        guard s.unlocked,let bytes=format.bytes(block) else{return}
        let session=s.generation
        let panel=NSSavePanel()
        panel.message="Export only this block. The exported file will be readable outside Prife."
        let base=s.library.active.first(where:{$0.id==pageID})?.name ?? "Prife"
        let clean=String(base.prefix(100)).replacingOccurrences(of:"/",with:"-").replacingOccurrences(of:":",with:"-")
        panel.nameFieldStringValue=clean.lowercased().hasSuffix("."+format.rawValue) ? clean:clean+"."+format.rawValue
        if panel.runModal() == .OK,let url=panel.url,s.unlocked,session==s.generation {
            do{try bytes.write(to:url,options:.atomic)}catch{s.status="Couldn’t export this block."}
        }
    }
}
