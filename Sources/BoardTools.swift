import SwiftUI
struct BlueprintGallery:View {
    @Bindable var s:Store
    var page:Page
    var apply:(Blueprint)->Void
    @Environment(\.dismiss) private var dismiss
    @State private var name=""
    @State private var removing:Blueprint?
    var body:some View {
        VStack(alignment:.leading,spacing:15){
            HStack{
                Text("Board layouts").font(display(27))
                Spacer();Glyph("xmark","Close"){dismiss()}
            }
            Text("Choose a layout to reuse matching cards. The rest stay in Hidden. Layouts save positions and card styles without copying your writing.").foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
            HStack{
                TextField("Name this layout",text:$name).textFieldStyle(.roundedBorder)
                Button("Save current layout"){
                    let blueprint=Blueprint.capture(name:name,page:page,source:s.library.active)
                    var list=s.library.blueprints ?? [];list.insert(blueprint,at:0);s.library.blueprints=list;name=""
                }.buttonStyle(Primary()).disabled(name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || page.layout?.visible.isEmpty != false)
            }
            ScrollView{
                LazyVGrid(columns:[GridItem(.adaptive(minimum:150))],spacing:18){
                    ForEach((s.library.blueprints ?? [])+Blueprint.builtins){layout in
                        VStack(alignment:.leading,spacing:6){
                            Button{
                                apply(layout);dismiss()
                            }label:{
                                VStack(alignment:.leading,spacing:8){
                                    PlanPreview(blueprint:layout)
                                    Text(layout.name).font(.system(size:14,weight:.medium)).lineLimit(1)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain).help("Apply "+layout.name)
                            if s.library.blueprints?.contains(where:{$0.id==layout.id})==true {
                                Button("Remove saved layout"){removing=layout}.font(.caption).buttonStyle(.link)
                            }
                        }
                    }
                }.padding(4)
            }
        }.padding(25).frame(width:630,height:535).background(Color.paper)
            .alert("Remove saved layout?",isPresented:Binding(get:{removing != nil},set:{if !$0{removing=nil}}),presenting:removing){value in
                Button("Remove",role:.destructive){s.library.blueprints?.removeAll{$0.id==value.id}}
                Button("Cancel",role:.cancel){}
            }message:{_ in Text("Pages using this layout will be kept.")}
    }
}
struct PlanPreview:View {
    let blueprint:Blueprint
    var body:some View {
        GeometryReader{geo in
            let height=CGFloat(max(1,blueprint.slots.map{$0.tile.bottom}.max() ?? 1))
            ZStack(alignment:.topLeading){
                Color.mist
                ForEach(blueprint.slots.indices,id:\.self){i in
                    let t=blueprint.slots[i].tile
                    let x=geo.size.width/24,y=geo.size.height/height
                    let color=t.tint>0 ? palette[t.tint-1]:Color.pine
                    RoundedRectangle(cornerRadius:4).fill(color.opacity(0.16+0.08*Double(i%3)))
                        .frame(width:max(2,x*CGFloat(t.w)-4),height:max(2,y*CGFloat(t.h)-4))
                        .offset(x:CGFloat(t.x)*x+2,y:CGFloat(t.y)*y+2)
                }
            }
        }.frame(height:102).padding(5).background(Color.mist,in:RoundedRectangle(cornerRadius:9))
    }
}
struct MirrorPicker:View {
    var s:Store
    var except:UUID
    var pick:(Page,Block)->Void
    @Environment(\.dismiss) var dismiss
    @State private var query=""
    var body:some View {
        VStack(alignment:.leading,spacing:12){
            HStack{Text("Live block").font(display(25));Spacer();Glyph("xmark","Close"){dismiss()}}
            Text("Show a block from another page. Your edits will appear in both places.").captionStyle()
            TextField("Search pages and blocks",text:$query).textFieldStyle(.roundedBorder)
            ScrollView{
                LazyVStack(alignment:.leading,spacing:9){
                    let pages=s.library.active.filter{$0.id != except && $0.matches(query)}
                    if pages.isEmpty {Text("No other matching pages.").captionStyle()}
                    ForEach(pages){p in
                        Text(p.name).fontWeight(.semibold).padding(.top,10)
                        ForEach(p.blocks){b in
                            Button{pick(p,b);dismiss()}label:{
                                HStack{Label(b.kind.rawValue,systemImage:b.kind.icon)
                                    if !s.library.options.hidePreviews {Text(String((b.strings.first{!$0.isEmpty} ?? "").prefix(55))).lineLimit(1).captionStyle()}
                                    Spacer();Image(systemName:"plus")
                                }.padding(8).background(Color.mist,in:RoundedRectangle(cornerRadius:7))
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }
        }.padding(24).frame(width:510,height:485).background(Color.paper)
    }
}
struct EditTile:View {
    @Environment(\.dismiss) private var dismiss
    @State var value:Tile
    var save:(Tile)->Void
    var body:some View{
        VStack(alignment:.leading,spacing:16){
            Text("Card header").font(display(23))
            HStack{
                IconChooser(value:Binding(get:{value.icon ?? "circle.grid.3x2.fill"},set:{value.icon=$0}))
                TextField("Custom title",text:$value.label).textFieldStyle(.roundedBorder)
            }
            HStack{Button("Reset"){value.label="";value.icon=nil}.buttonStyle(.link);Spacer();Button("Cancel"){dismiss()};Button("Apply"){save(value);dismiss()}.buttonStyle(Primary())}
        }.padding(24).frame(width:385).background(Color.paper)
    }
}
