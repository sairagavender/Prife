import SwiftUI

struct Excerpt:Identifiable {
    let page:UUID
    let block:UUID
    let title:String
    let marker:Marker
    let text:String
    let range:NSRange
    var id:String {page.uuidString+block.uuidString+String(range.location)}
    static func collect(_ pages:[Page])->[Excerpt] {
        var pieces=[Excerpt]()
        for p in pages {
            for b in p.blocks where b.kind == .text {
                guard let data=b.data,let rich=NSAttributedString(rtf:data,documentAttributes:nil) else{continue}
                rich.enumerateAttribute(.backgroundColor,in:NSRange(location:0,length:rich.length)){value,range,_ in
                    guard let color=value as? NSColor else{return}
                    let text=(rich.string as NSString).substring(with:range)
                    if !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty{
                        pieces.append(Excerpt(page:p.id,block:b.id,title:p.name,marker:Marker.match(color),text:text,range:range))
                    }
                }
            }
        }
        return pieces
    }
}
extension Store {
    func extractNote(_ text:NSAttributedString,from id:UUID){
        guard unlocked,text.length>0 else{return}
        let plain=text.string.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !plain.isEmpty else{return}
        let source=library.active.first{$0.id==id}
        var writing=Block(.text,text.string)
        writing.data=text.rtf(from:NSRange(location:0,length:text.length),documentAttributes:[:])
        var p=Page(title:String(plain.prefix(54)).components(separatedBy:.newlines)[0],folder:source?.folder,blocks:[writing])
        if let source {var link=Block(.link);link.reference=source.id;p.blocks.append(link)}
        add(p,inherit:false)
    }
}

struct HighlightReview:View {
    var s:Store
    var scope:Set<UUID>?
    @Environment(\.dismiss) var dismiss
    @State private var selected:Marker?
    @State private var query=""
    @State private var pieces=[Excerpt]()
    var body:some View {
        let results=pieces.filter{p in (selected==nil || selected==p.marker) && (query.isEmpty || p.text.localizedCaseInsensitiveContains(query) || p.title.localizedCaseInsensitiveContains(query))}
        VStack(alignment:.leading,spacing:16){
            HStack{
                Text("Highlights").font(display(29))
                Text(String(results.count)).captionStyle()
                Spacer()
                Glyph("xmark","Close highlights"){dismiss()}
            }
            HStack{
                TextField("Search highlights or page names",text:$query).textFieldStyle(.roundedBorder)
                Button("All"){selected=nil}.foregroundStyle(selected==nil ? Color.pine:Color.muted)
                ForEach(Marker.allCases){m in
                    Button{selected=selected==m ? nil:m}label:{
                        Circle().fill(Color(nsColor:m.color)).frame(width:19,height:19).padding(2).overlay(Circle().stroke(m==selected ? Color.pine:.clear,lineWidth:2))
                    }.accessibilityLabel(m.name).help(m.name)
                }
            }
            Divider()
            if results.isEmpty{
                Text(pieces.isEmpty ? "Select a passage in a Writing block and choose Highlight. Your highlighted passages will appear here.":"No matching highlights.").foregroundStyle(Color.muted)
                Spacer()
            }else{
                ScrollView{
                    LazyVStack(alignment:.leading,spacing:15){
                        ForEach(results){piece in
                            HStack(alignment:.top,spacing:14){
                                Capsule().fill(Color(nsColor:piece.marker.color)).frame(width:5)
                                Button{
                                    dismiss()
                                    s.go(.page(piece.page))
                                    s.jumpTo=piece.block
                                    s.jumpRange=piece.range
                                }label:{
                                    VStack(alignment:.leading,spacing:7){
                                        Text(piece.title).captionStyle()
                                        Text(piece.text).font(.system(size:16)).lineLimit(6)
                                    }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                                }.help("Show in original page")
                                Glyph("square.and.pencil","Make linked note"){
                                    dismiss();s.extractNote(NSAttributedString(string:piece.text),from:piece.page)
                                }
                            }.fixedSize(horizontal:false,vertical:true)
                            Divider()
                        }
                    }
                }
            }
        }.padding(24).frame(width:625,height:494).background(Color.paper).buttonStyle(.plain)
            .onAppear{pieces=Excerpt.collect(s.library.active.filter{scope?.contains($0.id) ?? true})}
    }
}
