import SwiftUI
extension Store {
    func modify(_ page:UUID,_ block:UUID,_ f:(inout Block)->Void){
        if let i=index(page),let j=library.pages[i].blocks.firstIndex(where:{$0.id==block}){
            f(&library.pages[i].blocks[j]);library.pages[i].edited=Date()
        }
    }
}
struct TaskIndex:View {
    var s:Store
    var openOnly:Bool
    @State private var show=false
    var body:some View {
        let all=s.library.active.flatMap{p in p.blocks.filter{$0.kind == .list || $0.kind == .board}.flatMap{b in b.items.filter{!$0.text.isEmpty}.map{TaskRow(page:p.id,block:b.id,item:$0,name:p.name,final:b.kind == .list ? 1:2)}}}
        let open=all.filter{$0.item.state != $0.final}
        if !openOnly {Toggle("Include completed · \(all.count-open.count)",isOn:$show).toggleStyle(.switch)}
        if open.isEmpty && !show {Text("No open tasks.").captionStyle()}
        ForEach(Array((show ? all:open).prefix(openOnly ? 5:Int.max)),id:\.identity){r in
            HStack{
                Glyph(r.item.state==r.final ? "checkmark.circle.fill":"circle","Toggle task"){
                    s.modify(r.page,r.block){b in if let i=b.items.firstIndex(where:{$0.id==r.item.id}) {b.items[i].state=r.item.state==r.final ? 0:r.final}}
                }
                Text(r.item.text).lineLimit(2)
                Spacer()
                Button(r.name){s.go(.page(r.page))}.buttonStyle(.link).lineLimit(1)
            }
        }
        if openOnly && open.count>5 {Button("All tasks"){s.go(.tasks)}.buttonStyle(.link)}
    }
    struct TaskRow {
        var page:UUID,block:UUID,item:Item,name:String,final:Int
        var identity:String {page.uuidString+block.uuidString+item.id.uuidString}
    }
}
struct PhotosIndex:View {
    var s:Store
    var body:some View{
        let photos=s.library.active.flatMap{p in p.blocks.flatMap{$0.photos}.map{(p,$0)}}
        if photos.isEmpty {Text("Photos from your sketches and photo diaries appear here.").captionStyle()}
        LazyVGrid(columns:[GridItem(.adaptive(minimum:165))],spacing:18){
            ForEach(photos.indices,id:\.self){i in
                let p=photos[i].0
                if let image=NSImage(data:photos[i].1.data){
                    Button{s.go(.page(p.id))}label:{
                        VStack(alignment:.leading){
                            GeometryReader{g in Image(nsImage:image).resizable().scaledToFill().frame(width:g.size.width,height:140).clipped()}.frame(height:140).clipShape(RoundedRectangle(cornerRadius:10))
                            Text(p.name).lineLimit(1)
                        }
                    }
                }
            }
        }
    }
}
struct Insights:View {
    var s:Store
    var body:some View {
        let pages=s.library.active
        let stats=s.library.week(s.now)
        VStack(alignment:.leading,spacing:12){
            Text("Last seven days").font(.headline)
            HStack{Text("\(stats.opens) visits");Spacer();Text("\(stats.seconds/60) active minutes");Spacer();Text("\(pages.count) total pages")}
            let week=(-6...0).map{days($0,s.now)}
            let counts=week.map{d in s.library.usage[keyDay(d)]?.seconds ?? 0}
            let peak=Double(max(counts.max() ?? 1,1))
            HStack(alignment:.bottom){
                ForEach(week.indices,id:\.self){i in
                    VStack{
                        Text("\(counts[i]/60)m").captionStyle()
                        RoundedRectangle(cornerRadius:4).fill(Color.pine.opacity(0.74)).frame(height:3+72*Double(counts[i])/peak)
                        Text(week[i].formatted(.dateTime.weekday(.abbreviated))).captionStyle()
                    }
                }
            }
            Text("Pages by tool").font(.headline).padding(.top,10)
            let countsByTool=Kind.allCases.map{k in (k,pages.filter{$0.blocks.contains{$0.kind==k}}.count)}.filter{$0.1>0}.sorted{$0.1>$1.1}
            ForEach(countsByTool,id:\.0){kind,n in
                HStack{Label(kind.rawValue,systemImage:kind.icon).frame(width:175,alignment:.leading);ProgressView(value:Double(n)/Double(max(1,pages.count)));Text("\(n)")}
            }
        }.box(18)
    }
}
struct PromptView:View {
    var s:Store
    @State var prompt=""
    var body:some View {
        VStack(alignment:.leading,spacing:12){
            Text(prompt).font(display(21))
            HStack{
                Button("Write about this"){var p=Recipe.note.make();p.title=prompt;s.add(p)}.buttonStyle(.link).disabled(prompt.isEmpty)
                Spacer()
                Glyph("shuffle","Another prompt"){shuffle()}
            }
        }.box(18).onAppear{shuffle()}
    }
    func shuffle(){let p=s.library.options.prompts;prompt=p.filter{$0 != prompt}.randomElement() ?? p.first ?? ""}
}
