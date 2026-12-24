import SwiftUI

extension Store {
    var canDesign:Bool {
        if case .page(let id)=route{return library.active.contains{$0.id==id}}
        return route == .today
    }
    var boardActive:Bool {
        if case .page(let id)=route,let i=index(id){return library.pages[i].layout?.active==true}
        return route == .today && library.dashboard?.layout?.active==true
    }
    func arrange(){
        guard unlocked,canDesign else{return}
        if boardActive {designing.toggle();return}
        if route == .today {
            var page=library.dashboard ?? Page(title:"Today",blocks:[])
            var board=page.layout ?? Board(widgets:library.options.widgets)
            board.active=true;board.sync(page.blocks)
            page.layout=board;library.dashboard=page
        }else if case .page(let id)=route,let i=index(id){
            var page=library.pages[i]
            var board=page.layout ?? Board(blocks:page.blocks)
            board.active=true;board.sync(page.blocks);page.layout=board
            library.pages[i]=page
        }
        designing=true
    }
    func newBoard(){
        var p=Page(icon:"rectangle.3.group",blocks:[])
        p.layout=Board()
        add(p);designing=true
    }
}
struct DesignButton:View {
    var s:Store
    var body:some View {
        let family=s.library.options.family
        Button{s.arrange()}label:{
            Label(s.designing ? "Done":s.boardActive ? "Arrange":"Design",systemImage:s.designing ? "checkmark":"rectangle.3.group")
                .font(family.type(13,.medium)).padding(.horizontal,12).frame(height:32)
                .foregroundStyle(s.designing ? Color.onAccent:Color.pine)
                .background(s.designing ? Color.pine:Color.mist,in:family.shape(13))
                .overlay(family.shape(13).strokeBorder(family == .mono ? Color.ink:Color.rule))
        }.help("Arrange and resize · ⌘E")
    }
}

struct BoardView:View {
    var s:Store
    @Binding var page:Page
    var home:Bool
    @State private var undo=[Page]()
    @State private var redo=[Page]()
    @State private var selected:UUID?
    @State private var enlarged:Tile?
    @State private var moving:Tile?
    @State private var newTile:UUID?
    @State private var blueprint=false
    @State private var linking=false
    @State private var styling:Tile?
    @State private var wallpaper=false
    @State private var target=false
    @State private var badImage=false
    @State private var warning:Tile?

    let row:CGFloat=28
    var board:Board {page.layout ?? Board()}
    var editing:Bool {s.designing}
    var body:some View {
        ScrollViewReader{reader in
            VStack(alignment:.leading,spacing:10){
                controls
                if editing {
                    HStack{
                        Text("Drag cards to move. Pull a lower-right corner to resize.").captionStyle()
                        Spacer()
                        if let t=moving {Text("\(t.w) × \(t.h)   ·   \(t.x), \(t.y)").captionStyle().monospacedDigit()}
                    }
                }
                GeometryReader{geo in
                    let unit=geo.size.width/24
                    ZStack(alignment:.topLeading){
                        if let value=board.wallpaper {Wallpaper(value:value).clipShape(RoundedRectangle(cornerRadius:13)).allowsHitTesting(false)}
                        BoardPaper(pattern:board.paper,unit:unit,row:row,show:editing)
                        Color.clear.contentShape(Rectangle()).contextMenu{
                            Button("New sticky note"){insert(.sticky)}
                            Button("New writing block"){insert(.text)}
                            Button("New checklist"){insert(.list)}
                            Button("New photo print"){insert(.print)}
                            Button("Link a block…"){linking=true}
                            Divider()
                            Button("Board background…"){wallpaper=true}
                            Button("Browse layouts…"){blueprint=true}
                            Button(editing ? "Done arranging":"Arrange"){s.arrange()}
                        }
                        if board.visible.isEmpty {empty}
                        ForEach(board.visible){t in
                            let tile=moving?.id==t.id ? moving ?? t:t
                            card(tile,original:t,unit:unit)
                                .offset(x:CGFloat(tile.x)*unit+CGFloat(board.gap)/2,y:CGFloat(tile.y)*row+CGFloat(board.gap)/2)
                                .zIndex(moving?.id==t.id ? 1000:0).id(t.id)
                        }
                    }.frame(width:geo.size.width,height:geo.size.height,alignment:.topLeading)
                    .contentShape(Rectangle())
                    .overlay{if target {RoundedRectangle(cornerRadius:13).stroke(Color.pine,lineWidth:3).allowsHitTesting(false)}}
                    .dropDestination(for:URL.self){urls,at in
                        guard unit>0 else{return false}
                        var accepted=false
                        for (offset,u) in urls.prefix(8).enumerated(){
                            guard let data=LocalPhoto.load(u) else{badImage=true;continue}
                            let block=LocalPhoto.printBlock(data)
                            var tile=Tile.blockTile(block);tile.x=Int(at.x/unit);tile.y=Int(at.y/row)+offset;tile.clamp()
                            change{p,b in p.blocks.append(block);b.append(tile);b.place(tile)}
                            accepted=true
                        }
                        return accepted
                    }isTargeted:{target=$0}
                }.frame(height:row*CGFloat(max(12,board.bottom+(editing ? 7:0),(moving?.bottom ?? 0)+2)))
                if !editing {Button{ s.arrange() }label:{Label("Arrange",systemImage:"rectangle.3.group")}.foregroundStyle(Color.pine)}
            }.onChange(of:newTile){_,id in
                if let id {DispatchQueue.main.async{withAnimation{reader.scrollTo(id,anchor:.center)};newTile=nil}}
            }
        }
        .alert("Choose a readable local photo under 25 MB.",isPresented:$badImage){Button("OK",role:.cancel){}}
        .alert("Remove this block?",isPresented:Binding(get:{warning != nil},set:{if !$0 {warning=nil}}),presenting:warning){t in
            Button("Remove block",role:.destructive){remove(t)}
            Button("Cancel",role:.cancel){}
        }message:{_ in Text("Its contents will be removed from this page. Choose Hide on board instead to keep the block.")}
        .sheet(isPresented:$wallpaper){WallpaperSheet(value:board.wallpaper ?? Backdrop()){value in update{$0.wallpaper=value}}}
        .sheet(isPresented:$blueprint){
            BlueprintGallery(s:s,page:page){layout in
                change{p,b in layout.apply(to:&p);b=p.layout ?? b};s.designing=true
            }
        }
        .sheet(isPresented:$linking){
            MirrorPicker(s:s,except:page.id){source,block in
                var tile=Tile.blockTile(block);tile.id=UUID()
                tile.mirror=Mirror(page:source.id,block:block.id)
                update{$0.append(tile)}
                newTile=tile.id;selected=tile.id
            }
        }
        .sheet(item:$styling){item in
            EditTile(value:item){v in alter(item){$0.label=v.label;$0.icon=v.icon}}
        }
        .sheet(item:$enlarged){t in
            VStack(alignment:.leading,spacing:14){
                HStack{Text(label(t)).font(.headline);Spacer();Button("Done"){enlarged=nil}.buttonStyle(Primary())}
                Divider()
                ScrollView{tileBody(t).frame(maxWidth:.infinity,alignment:.leading).padding(4)}
            }.padding(24).frame(width:790,height:525).background(Color.paper).buttonStyle(.plain)
        }
    }
    var empty:some View {
        VStack(spacing:14){
            Image(systemName:"rectangle.3.group").font(.system(size:31)).foregroundStyle(Color.pine)
            Text("Start with a blank board").font(display(23))
            Text("Add a block, choose a widget or drop photos from Finder.").foregroundStyle(Color.muted)
            Button("Browse layouts"){blueprint=true}.buttonStyle(Primary())
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    func insert(_ kind:Kind){
        let b=Block(kind)
        change{p,layout in p.blocks.append(b);layout.append(.blockTile(b))}
        newTile=b.id;selected=b.id
    }
    var insertion:some View {
        HStack(spacing:15){
            addMenu{insert($0)}
            Menu{
                Button{linking=true}label:{Label("Live block from a page…",systemImage:"link")}
                Divider()
                ForEach(Widget.allCases){w in
                    Button(w.rawValue){
                        let tile=Tile.widgetTile(w)
                        update{$0.append(tile)}
                        newTile=tile.id;selected=tile.id
                    }
                }
            }label:{Label("Widget",systemImage:"square.grid.2x2")}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().foregroundStyle(Color.pine)
        }
    }
    var controls:some View {
        HStack(spacing:7){
            insertion
            Glyph("link","Add a live block"){linking=true}.foregroundStyle(Color.pine)
            Glyph("rectangle.3.group","Board layouts"){blueprint=true}.foregroundStyle(Color.pine)
            if editing {
                Glyph("photo","Board background"){wallpaper=true}.foregroundStyle(Color.pine)
                Divider().frame(height:18)
                Glyph("arrow.uturn.backward","Undo layout"){if let p=undo.popLast(){redo.append(page);restore(p)}}.disabled(undo.isEmpty)
                Glyph("arrow.uturn.forward","Redo layout"){if let p=redo.popLast(){undo.append(page);restore(p)}}.disabled(redo.isEmpty)
            }
            Spacer(minLength:5)
            if board.tiles.contains(where:{$0.hidden}) {
                Menu("Hidden"){
                    ForEach(board.tiles.filter{$0.hidden}){tile in
                        Button(label(tile)){update{$0.unhide(tile.id)};newTile=tile.id}
                    }
                    Button("Show all"){update{b in for t in b.tiles.filter({$0.hidden}) {b.unhide(t.id)}}}
                }.fixedSize()
            }
            Menu{
                if !editing {Button("Arrange"){s.arrange()}}
                Button("Browse or save layouts…"){blueprint=true}
                Menu("Auto-arrange"){
                    Button("Pack gaps"){update{$0.pack()}}
                    ForEach(1...3,id:\.self){n in Button(n==1 ? "Single column":"\(n) columns"){update{$0.pack(n)}}}
                }
                Button("Board background…"){wallpaper=true}
                Menu("Grid style"){
                    ForEach(0..<4,id:\.self){n in Button(["Plain","Dots","Graph","Ruled"][n]+(board.paper==n ? " ✓":"")){update{$0.paper=n}}}
                }
                Menu("Spacing"){
                    ForEach([4,8,12,18],id:\.self){n in Button("\(n) pt"+(board.gap==n ? " ✓":"")){update{$0.gap=n}}}
                }
                Menu("Snap to grid"){
                    ForEach([1,2,3,4],id:\.self){n in Button("\(n) units"+(board.step==n ? " ✓":"")){update{$0.step=n}}}
                }
                Button(board.overlap ? "Prevent overlaps":"Allow overlaps"){
                    update{$0.overlap.toggle();if !$0.overlap{$0.pack()}}
                }
                Divider()
                Button("Start blank · Hide all"){
                    update{b in for i in b.tiles.indices {b.tiles[i].hidden=true}}
                    s.designing=true
                }
                Button("Restore all and tidy"){
                    update{b in
                        for i in b.tiles.indices {b.tiles[i].hidden=false;b.tiles[i].locked=false}
                        b.overlap=false;b.pack()
                    }
                }
                Divider()
                Button(home ? "Return to Today list":"Return to document"){
                    page.layout?.active=false;s.designing=false
                }
            }label:{Label("Layout",systemImage:"slider.horizontal.3")}.menuStyle(.borderlessButton).fixedSize()
        }.padding(.vertical,4)
    }
    func label(_ t:Tile)->String {
        if !t.label.isEmpty{return t.label}
        if let w=t.widget{return w.rawValue}
        if let m=t.mirror{return s.library.active.first{$0.id==m.page}?.name ?? "Live block"}
        return page.blocks.first{$0.id==t.id}?.kind.rawValue ?? "Block"
    }
    func minContent(_ t:Tile)->CGFloat {
        if let w=t.widget{
            switch w {case .activity,.schedule:return 350;case .calendar:return 290;case .clock,.painting:return 90;default:return 205}
        }
        let source=t.mirror.flatMap{m in s.library.active.first{$0.id==m.page}?.blocks.first{$0.id==m.block}}
        switch source?.kind ?? page.blocks.first(where:{$0.id==t.id})?.kind {
        case .board,.schedule,.ledger,.decision,.metric,.timeline:return 520
        case .goal,.habit,.rating:return 410
        case .canvas,.mood,.timer,.countdown,.counter,.text:return 340
        case .print,.sticky,.banner,.sticker:return 80
        default:return 165
        }
    }
    @ViewBuilder func tileBody(_ t:Tile)->some View {
        if let w=t.widget {WidgetBody(s:s,widget:w,inCard:true)}
        else if let m=t.mirror {
            if let block=s.library.active.first(where:{$0.id==m.page})?.blocks.first(where:{$0.id==m.block}) {
                let binding=Binding<Block>(get:{s.library.active.first{$0.id==m.page}?.blocks.first{$0.id==m.block} ?? block},set:{value in s.modify(m.page,m.block){$0=value}})
                BlockRow(s:s,pageID:m.page,block:binding,action:{_ in}).bodyContent
            }else{Text("The original block is unavailable.").captionStyle()}
        }
        else if let b=page.blocks.first(where:{$0.id==t.id}){
            let binding=Binding<Block>(get:{page.blocks.first{$0.id==b.id} ?? b},set:{value in
                if let i=page.blocks.firstIndex(where:{$0.id==b.id}) {page.blocks[i]=value}
            })
            BlockRow(s:s,pageID:page.id,block:binding,action:{_ in}).bodyContent
        }
    }
    func card(_ t:Tile,original:Tile,unit:CGFloat)->some View {
        let w=CGFloat(t.w)*unit-CGFloat(board.gap),h=CGFloat(t.h)*row-CGFloat(board.gap)
        let active=editing && selected==t.id
        let inset:CGFloat=t.plain ? 4:12
        return VStack(alignment:.leading,spacing:0){
            if !t.plain || editing {
                HStack(spacing:5){
                    HStack(spacing:6){
                        if t.locked {Image(systemName:"lock.fill").font(.system(size:11))}
                        else if let icon=t.icon {SymbolView(value:icon).font(.system(size:13))}
                        else if t.mirror != nil {Image(systemName:"link").font(.system(size:11))}
                        else if editing {Image(systemName:"line.3.horizontal").font(.system(size:11))}
                        Text(label(t)).font(.system(size:12,weight:.medium)).lineLimit(1)
                        Spacer(minLength:0)
                    }.frame(height:31).contentShape(Rectangle()).gesture(drag(original,unit:unit,resize:false))
                        .help(t.locked ? "Position locked":"Drag to move")
                    if w>156 {Glyph("arrow.up.left.and.arrow.down.right","Expand "+label(t)){enlarged=t}}
                    tileMenu(t)
                }.foregroundStyle(active ? Color.pine:Color.muted).padding(.leading,10).padding(.trailing,6).padding(.top,2)
            }
            ZStack{
                ScrollView([.horizontal,.vertical]){
                    VStack(alignment:.leading,spacing:10){tileBody(t)}
                        .frame(width:max(minContent(t),w-2*inset),alignment:.leading).padding(.horizontal,inset).padding(.vertical,7)
                }.scrollDisabled(editing).allowsHitTesting(!editing)
                if editing {
                    Color.clear.contentShape(Rectangle()).gesture(drag(original,unit:unit,resize:false)).onTapGesture{selected=t.id}
                }
            }.padding(.bottom,editing ? 15:4)
        }.frame(width:w,height:h,alignment:.topLeading)
            .background(t.plain && !editing ? Color.clear:Color.surface)
            .overlay{if t.tint>0 {palette[t.tint-1].opacity(0.105).allowsHitTesting(false)}}
            .clipShape(RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(active ? Color.pine:t.plain && !editing ? .clear:Color.rule,lineWidth:active ? 2:1).allowsHitTesting(false))
            .overlay(alignment:.bottomTrailing){
                if editing && !t.locked {
                    Image(systemName:"arrow.down.right").font(.system(size:12,weight:.bold)).foregroundStyle(Color.pine)
                        .frame(width:27,height:27).background(Color.mist,in:Circle()).contentShape(Rectangle()).padding(3)
                        .gesture(drag(original,unit:unit,resize:true)).help("Drag to resize").accessibilityLabel("Resize "+label(t))
                }
            }
            .shadow(color:.black.opacity(moving?.id==t.id ? 0.10:0),radius:9,y:4)
            .contextMenu{options(t)}
            .accessibilityElement(children:.contain)
            .accessibilityLabel(label(t)+" card, column "+String(t.x+1)+", row "+String(t.y+1)+", width "+String(t.w)+", height "+String(t.h))
    }
    func tileMenu(_ t:Tile)->some View {
        Menu{options(t)}label:{Image(systemName:"ellipsis").frame(width:19,height:24)}
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Card options")
    }
    @ViewBuilder func options(_ t:Tile)->some View {
        Button("Expand"){enlarged=t}
        if let m=t.mirror, s.library.active.contains(where:{$0.id==m.page}){
            Button("Open original page"){s.go(.page(m.page))}
        }
        if let b=page.blocks.first(where:{$0.id==t.id}){ExportBlock(s:s,pageID:page.id,block:b)}
        Button("Rename or change icon…"){styling=t}
        Button(t.locked ? "Unlock position":"Lock position"){alter(t){$0.locked.toggle()}}
        if !t.locked {
            Menu("Size and position"){
                Button("Wider"){place(t,2,0,true)}
                Button("Narrower"){place(t,-2,0,true)}
                Button("Taller"){place(t,0,2,true)}
                Button("Shorter"){place(t,0,-2,true)}
                Divider()
                Button("Left"){place(t,-1,0,false)}
                Button("Right"){place(t,1,0,false)}
                Button("Up"){place(t,0,-1,false)}
                Button("Down"){place(t,0,1,false)}
                Divider()
                Button("Full width"){place(t,24,0,true)}
                Button("Half width"){place(t,12-t.w,0,true)}
            }
            if board.overlap {
                Button("Bring to front"){update{b in b.tiles.removeAll{$0.id==t.id};b.tiles.append(t)}}
                Button("Send to back"){update{b in b.tiles.removeAll{$0.id==t.id};b.tiles.insert(t,at:0)}}
            }
        }
        Menu("Card color"){
            ForEach(0..<7,id:\.self){i in Button(["Default","Pine","Blue","Rust","Lilac","Teal","Orange"][i]){alter(t){$0.tint=i}}}
        }
        Button(t.plain ? "Show frame":"Hide frame when done"){alter(t){$0.plain.toggle()}}
        Button("Duplicate"){duplicate(t)}
        Divider()
        Button("Hide on board"){alter(t){$0.hidden=true}}
        Button(t.mirror != nil ? "Unlink card":t.widget==nil ? "Remove block":"Remove widget",role:.destructive){
            if t.mirror==nil && t.widget==nil {warning=t}else{remove(t)}
        }
    }
    func remove(_ t:Tile){
        change{p,b in p.blocks.removeAll{$0.id==t.id};b.tiles.removeAll{$0.id==t.id}}
        s.designing=true
    }
    func duplicate(_ t:Tile){
        var copy=t;copy.id=UUID();copy.locked=false
        change{p,b in
            if var block=p.blocks.first(where:{$0.id==t.id}) {block.id=copy.id;p.blocks.append(block)}
            b.append(copy)
        }
        newTile=copy.id
    }
    func compute(_ t:Tile,_ x:Int,_ y:Int,_ resize:Bool)->Tile{
        var v=t
        if resize {v.w=min(24-t.x,t.w+x);v.h+=y}
        else {v.x+=x;v.y+=y}
        v.clamp()
        return v
    }
    func place(_ t:Tile,_ x:Int,_ y:Int,_ resize:Bool){
        var target=compute(t,x,y,resize)
        if resize && x==24 {target.x=0;target.w=24}
        update{$0.place(target)}
    }
    func drag(_ t:Tile,unit:CGFloat,resize:Bool)->some Gesture {
        DragGesture(minimumDistance:3,coordinateSpace:.global)
            .onChanged{event in
                guard !t.locked,unit>0 else{return}
                selected=t.id
                let snap=CGFloat(board.step)
                let x=Int((event.translation.width/unit/snap).rounded())*board.step
                let y=Int((event.translation.height/row/snap).rounded())*board.step
                moving=compute(t,x,y,resize)
            }.onEnded{_ in
                if let m=moving,m.id==t.id {update{$0.place(m)}}
                moving=nil
            }
    }
    func alter(_ t:Tile,_ f:(inout Tile)->Void){update{b in if let i=b.tiles.firstIndex(where:{$0.id==t.id}){f(&b.tiles[i])}}}
    func update(_ f:(inout Board)->Void){change{_,b in f(&b)}}
    func change(_ f:(inout Page,inout Board)->Void){
        var p=page,b=board
        f(&p,&b)
        if b != board {
            undo.append(page);if undo.count>30{undo.removeFirst()};redo=[]
            p.layout=b;page=p
        }
    }
    func restore(_ saved:Page){
        var p=page
        p.layout=saved.layout
        p.blocks=saved.blocks.map{old in page.blocks.first(where:{$0.id==old.id}) ?? old}
        page=p
    }
}
struct BoardPaper:View {
    var pattern:Int
    var unit:CGFloat,row:CGFloat
    var show:Bool
    var body:some View{
        Canvas{ctx,size in
            guard unit>0,show || pattern != 0 else{return}
            var path=Path()
            for y in stride(from:0.0,through:size.height,by:row) {
                if pattern>=2 {path.move(to:CGPoint(x:0,y:y));path.addLine(to:CGPoint(x:size.width,y:y))}
                else {for i in 0...24 {path.addEllipse(in:CGRect(x:CGFloat(i)*unit-1,y:y-1,width:2,height:2))}}
            }
            if pattern==2 {for i in 0...24 {path.move(to:CGPoint(x:CGFloat(i)*unit,y:0));path.addLine(to:CGPoint(x:CGFloat(i)*unit,y:size.height))}}
            if pattern<2 {ctx.fill(path,with:.color(Color.muted.opacity(show ? 0.36:0.16)))}
            else {ctx.stroke(path,with:.color(Color.rule),lineWidth:0.6)}
        }.allowsHitTesting(false)
    }
}
