import SwiftUI
import UniformTypeIdentifiers
struct PageActions:View {
    var s:Store
    var page:Page
    @State private var alarm=false
    @State private var museum=false
    @State private var date=Date().addingTimeInterval(3600)
    func change(_ update:(inout Page)->Void){
        if let i=s.index(page.id){update(&s.library.pages[i])}
    }
    func chooseCover(){
        let panel=NSOpenPanel();panel.allowedContentTypes=[.image]
        if panel.runModal() == .OK,let url=panel.url {
            guard let size=try? url.resourceValues(forKeys:[.fileSizeKey]).fileSize,size<=25_000_000,let bytes=try? Data(contentsOf:url),NSImage(data:bytes) != nil else{s.status="Choose an image under 25 MB.";return}
            change{$0.coverPainting=nil;$0.cover=bytes;$0.coverShade=nil}
        }
    }
    func setAlarm(_ d:Date?){
        change{$0.reminder=d}
        s.notify(page.id,d);alarm=false
    }
    var body:some View {
        HStack(spacing:8){
            Glyph(page.pinned ? "pin.fill":"pin","Pin in sidebar"){change{$0.pinned.toggle()}}
            Glyph(page.reminder == nil ? "bell":"bell.fill","Reminder"){date=page.reminder ?? Date().addingTimeInterval(3600);alarm=true}
                .popover(isPresented:$alarm){
                    VStack(alignment:.leading,spacing:15){
                        Text("Remind me").font(.headline)
                        DatePicker("When",selection:$date).labelsHidden()
                        HStack{
                            Button("Tomorrow"){date=days(1)}
                            Button("In a year"){date=Calendar.current.date(byAdding:.year,value:1,to:Date())!}
                            Button("In 5 years"){date=Calendar.current.date(byAdding:.year,value:5,to:Date())!}
                        }.buttonStyle(SecondaryAction())
                        HStack{
                            if page.reminder != nil {Button("Clear"){setAlarm(nil)}}
                            Spacer()
                            Button("Set reminder"){setAlarm(date)}.buttonStyle(Primary()).disabled(date<=Date())
                        }
                    }.padding(20)
                }
            Menu{
                Button(s.library.home==page.id ? "Use Today as home":"Set as home"){s.library.home=s.library.home==page.id ? nil:page.id}
                Button(page.remember ? "Remove page from Memories":"Include page in Memories"){change{$0.remember.toggle()}}
                Divider()
                Button(page.wide==true ? "Use reading width":"Use full width"){change{$0.wide=page.wide != true}}
                Menu("Cover"){
                    Button("Art collection…"){museum=true}
                    Button("Choose photo…"){chooseCover()}
                    ForEach(0..<6,id:\.self){n in
                        Button(["Forest","Ocean","Clay","Iris","Lagoon","Sunrise"][n]){change{$0.cover=nil;$0.coverPainting=nil;$0.coverShade=n}}
                    }
                    Button("Remove cover"){change{$0.cover=nil;$0.coverPainting=nil;$0.coverShade=nil}}
                }
                Button("Duplicate"){s.copy(page)}
                Button("Save as template"){s.copy(page,template:true)}
                Divider()
                Button("Move to Trash",role:.destructive){s.trash(page.id)}
            }label:{Image(systemName:"ellipsis.circle").font(.title3).frame(width:28,height:28)}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        }.foregroundStyle(Color.pine)
            .sheet(isPresented:$museum){
                MuseumPicker(selected:page.coverPainting.flatMap(Painting.init(rawValue:))){art in
                    change{$0.cover=nil;$0.coverShade=nil;$0.coverPainting=art.rawValue}
                }
            }
    }
}

struct PageCover:View {
    @Binding var page:Page
    @State private var editing=false
    @State private var museum=false
    @State private var photo:NSImage?
    var art:Painting?{page.coverPainting.flatMap(Painting.init(rawValue:))}
    var body:some View {
        ZStack(alignment:.topTrailing){
            if let image=art?.image ?? photo {
                ArtCrop(image:image,blur:page.coverBlur ?? 0,focus:page.coverFocus ?? 0.5)
            }
            Glyph("slider.horizontal.3","Adjust cover"){editing=true}.padding(3).background(.regularMaterial,in:Circle()).padding(10)
                .popover(isPresented:$editing){
                    VStack(alignment:.leading,spacing:14){
                        if let art {
                            Text(art.title).font(display(20))
                            Text(art.credit).captionStyle()
                        }
                        AdjustArt(blur:Binding(get:{page.coverBlur ?? 0},set:{page.coverBlur=$0}),
                                  height:Binding(get:{page.coverHeight ?? 156},set:{page.coverHeight=$0}),
                                  focus:Binding(get:{page.coverFocus ?? 0.5},set:{page.coverFocus=$0}))
                        HStack{
                            Button("Change artwork…"){editing=false;museum=true}
                            Spacer()
                            Button("Reset"){page.coverBlur=nil;page.coverHeight=nil;page.coverFocus=nil}
                        }.buttonStyle(SecondaryAction())
                    }.padding(18).frame(width:342)
                }
        }.frame(maxWidth:.infinity).frame(height:page.coverHeight ?? 156)
            .clipShape(RoundedRectangle(cornerRadius:12))
            .onChange(of:page.cover,initial:true){_,data in photo=data.flatMap{NSImage(data:$0)}}
            .contextMenu{
                Button("Adjust cover…"){editing=true}
                Button("Art collection…"){museum=true}
                Button("Remove cover"){page.cover=nil;page.coverPainting=nil}
            }
            .sheet(isPresented:$museum){
                MuseumPicker(selected:art){page.cover=nil;page.coverPainting=$0.rawValue}
            }
    }
}
struct Editor:View {
    var s:Store
    @Binding var page:Page
    @FocusState private var titleFocus:Bool
    @State private var removed:Block?
    @State private var position=0
    @State private var target:UUID?
    var body:some View {
        VStack(alignment:.leading,spacing:17){
            if page.cover != nil || page.coverPainting != nil {
                PageCover(page:$page)
            }else if let n=page.coverShade {
                ZStack{
                    palette[n].opacity(0.18)
                    SymbolView(value:page.icon).font(.system(size:48)).foregroundStyle(palette[n])
                }.frame(height:112).clipShape(RoundedRectangle(cornerRadius:12))
            }
            HStack(spacing:13){
                Menu{
                    Button("Unfiled"){page.folder=nil}
                    if let id=page.folder {Button("Show in folder"){s.go(.folder(id))};Divider()}
                    ForEach(s.library.orderedFolders){f in Button(s.library.path(f.id)){page.folder=f.id}}
                    Divider()
                    Button("New folder and move here…"){s.naming=NameRequest(parent:page.folder,filing:[page.id])}
                }label:{Label(s.library.folders.first(where:{$0.id==page.folder})?.name ?? "Unfiled",systemImage:"folder")}.menuStyle(.borderlessButton).fixedSize()
                TextField("Add tags",text:$page.tags).textFieldStyle(.plain).help("Separate tags with spaces")
                if s.library.eligible(page){Label("Memories",systemImage:"sparkles")}
                Text(page.created.formatted(date:.abbreviated,time:.omitted))
            }.captionStyle()
            HStack(spacing:12){
                IconChooser(value:$page.icon,size:26)
                TextField("Untitled",text:$page.title,axis:.vertical).font(display(34)).textFieldStyle(.plain).focused($titleFocus)
                    .onKeyPress(.return,phases:.down){event in
                        guard event.modifiers.isEmpty,let first=page.blocks.first(where:{$0.kind == .text}),page.layout?.active != true else{return .ignored}
                        titleFocus=false;s.jumpRange=NSRange(location:0,length:0);s.jumpTo=first.id;return .handled
                    }
            }
            if let d=page.reminder {
                HStack{
                    Label(d.formatted(date:.long,time:.shortened),systemImage:"bell")
                    if d<=s.now {
                        Button("Mark done"){page.reminder=nil;s.notify(page.id,nil)}.buttonStyle(.link)
                    }
                }.foregroundStyle(Color.ember)
            }
            Divider()
            if page.layout?.active==true {
                BoardView(s:s,page:$page,home:false)
            }else{
            ForEach(page.blocks){block in
                BlockRow(s:s,pageID:page.id,block:binding(block),action:{op in edit(block,op)})
                    .id(block.id)
                    .overlay{if target==block.id {RoundedRectangle(cornerRadius:9).stroke(Color.pine,lineWidth:2).allowsHitTesting(false)}}
                    .dropDestination(for:PrifeDrag.self){values,_ in
                        var result=page
                        guard let item=values.first,s.reorder(item,in:&result,onto:block.id) else{return false}
                        page=result
                        return true
                    }isTargeted:{over in if over {target=block.id}else if target==block.id{target=nil}}
            }
            HStack{
                addMenu{kind in page.blocks.append(Block(kind))}
                if let removed {Button("Undo removal"){page.blocks.insert(removed,at:min(position,page.blocks.count));self.removed=nil}.buttonStyle(.link)}
                Spacer()
                if look.style.wordCount {Text("\(page.blocks.flatMap{$0.strings}.joined(separator:" ").split(whereSeparator:{$0.isWhitespace}).count) words").captionStyle()}
            }.padding(.top,6)
            }
            let links=s.library.active.filter{p in p.blocks.contains{$0.reference==page.id}}
            if !links.isEmpty {
                Divider();Text("Linked from").captionStyle()
                ForEach(links){p in Button(p.name){s.go(.page(p.id))}.buttonStyle(.link)}
            }
        }.task{
            guard page.title.isEmpty else{return}
            await Task.yield()
            if !Task.isCancelled && page.title.isEmpty {titleFocus=true}
        }
    }
    func binding(_ b:Block)->Binding<Block> {
        Binding(get:{page.blocks.first{$0.id==b.id} ?? b},set:{v in
            if let i=page.blocks.firstIndex(where:{$0.id==b.id}) {page.blocks[i]=v}
        })
    }
    func edit(_ b:Block,_ op:Int){
        guard let i=page.blocks.firstIndex(where:{$0.id==b.id}) else{return}
        switch op {
        case -1,1:if page.blocks.indices.contains(i+op){page.blocks.swapAt(i,i+op)}
        case 0:position=i;removed=page.blocks.remove(at:i)
        case 3:page.blocks.insert(Block(.text),at:i)
        case 4:page.blocks.insert(Block(.text),at:i+1)
        case 5:page.blocks.insert(Block(.list),at:i+1)
        case 6:page.blocks.insert(Block(.heading),at:i)
        default:var copy=b;copy.id=UUID();page.blocks.insert(copy,at:i+1)
        }
    }
}
func addMenu(_ add:@escaping(Kind)->Void)->some View {
    Menu{
        ForEach(Array(Kind.allCases.dropFirst(16))+Array(Kind.allCases.prefix(16))){kind in Button {add(kind)}label:{Label(kind.rawValue,systemImage:kind.icon)}}
    }label:{Label("Add block",systemImage:"plus.circle").font(.system(size:14,weight:.medium))}
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().foregroundStyle(Color.pine)
}
struct BlockRow:View {
    var s:Store
    var pageID:UUID
    @Binding var block:Block
    var action:(Int)->Void
    @State private var flipped=false
    var body:some View {
        HStack(alignment:.top,spacing:8){
            Image(systemName:"line.3.horizontal").font(.system(size:12)).foregroundStyle(Color.muted.opacity(0.65))
                .frame(width:18,height:24).contentShape(Rectangle()).help("Drag onto another block to move")
                .draggable(PrifeDrag(token:s.dragToken(pageID,block.id))){Label(block.kind.rawValue,systemImage:block.kind.icon).padding(9).background(Color.mist)}
            Group{bodyContent}.frame(maxWidth:.infinity,alignment:.leading)
            Menu{blockMenu}label:{Image(systemName:"ellipsis").frame(width:22,height:24).foregroundStyle(Color.muted)}
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Move, duplicate or remove")
        }.contextMenu{blockMenu}
    }
    @ViewBuilder var blockMenu:some View {
        Button("Insert heading above"){action(6)}
        Button("Insert writing above"){action(3)}
        Button("Insert writing below"){action(4)}
        Button("Insert checklist below"){action(5)}
        Divider()
        Button("Move up"){action(-1)}
        Button("Move down"){action(1)}
        Button("Duplicate"){action(2)}
        ExportBlock(s:s,pageID:pageID,block:block)
        Divider()
        Button("Remove block",role:.destructive){action(0)}
    }
    @ViewBuilder var bodyContent:some View {
        switch block.kind {
        case .print,.sticky,.sticker,.banner:Decor(block:$block)
        case .text:Writing(s:s,pageID:pageID,block:$block)
        case .heading:TextField("Heading",text:$block.text,axis:.vertical).font(display(24)).textFieldStyle(.plain)
        case .quote:HStack{Rectangle().fill(Color.pine).frame(width:3);TextField("Quote",text:$block.text,axis:.vertical).font(display(19).italic()).textFieldStyle(.plain).padding(10)}.fixedSize(horizontal:false,vertical:true)
        case .code:TextField("Code",text:$block.text,axis:.vertical).font(.system(size:14,design:.monospaced)).textFieldStyle(.plain).lineLimit(3...).box()
        case .line:Divider().padding(.vertical,10)
        case .card:
            VStack(alignment:.leading,spacing:12){
                TextField("Question",text:$block.text,axis:.vertical).font(.title3).textFieldStyle(.plain)
                if flipped || block.detail.isEmpty {Divider();TextField("Answer",text:$block.detail,axis:.vertical).textFieldStyle(.plain).onAppear{flipped=true}}
                Button(flipped ? "Hide answer":"Reveal answer"){flipped.toggle()}.buttonStyle(.link)
            }.box()
        case .link:
            HStack{
                Picker("Page",selection:$block.reference){
                    Text("Choose a page").tag(nil as UUID?)
                    ForEach(s.library.active.filter{$0.id != pageID}){p in Text(p.name).tag(Optional(p.id))}
                }
                if let id=block.reference {Glyph("arrow.up.right","Open page"){s.go(.page(id))}}
            }.box()
        case .schedule:Timetable(plan:$block.plan)
        case .canvas:Studio(block:$block)
        case .grid:GridEditor(block:$block)
        case .board,.list:Tasks(block:$block)
        case .file:Attachment(block:$block)
        case .goal,.countdown,.habit,.mood,.timer:Tracker(block:$block,day:s.now)
        default:MoreTools(block:$block)
        }
    }
}
struct Attachment:View {
    @Binding var block:Block
    @State private var error=""
    var body:some View {
        HStack{
            Image(systemName:"paperclip")
            if let bytes=block.data {
                Text(block.text);Spacer()
                Button("Export unencrypted copy…"){
                    let panel=NSSavePanel();panel.nameFieldStringValue=block.text
                    if panel.runModal() == .OK,let url=panel.url {do{try bytes.write(to:url,options:.atomic)}catch{self.error="Export failed"}}
                }.buttonStyle(.link)
            } else {
                Button("Attach a file…"){
                    let panel=NSOpenPanel()
                    if panel.runModal() == .OK,let url=panel.url {
                        guard let size=try? url.resourceValues(forKeys:[.fileSizeKey]).fileSize,size<=25_000_000,let data=try? Data(contentsOf:url) else {error="Choose a readable file under 25 MB.";return}
                        block.data=data;block.text=url.lastPathComponent;error=""
                    }
                }.buttonStyle(.link)
            }
            if !error.isEmpty{Text(error).foregroundStyle(.red)}
        }.box()
    }
}

struct Rich:NSViewRepresentable {
    @Binding var block:Block
    let view:PrivateText
    func makeCoordinator()->Coordinator { Coordinator($block) }
    func makeNSView(context:Context)->PrivateText {
        let v=view
        v.isRichText=true;v.importsGraphics=false;v.allowsUndo=true;v.drawsBackground=false
        v.isAutomaticSpellingCorrectionEnabled=false;v.isContinuousSpellCheckingEnabled=false
        v.isAutomaticTextCompletionEnabled=false;v.isAutomaticTextReplacementEnabled=false
        v.isVerticallyResizable=false;v.isHorizontallyResizable=false
        v.textContainerInset = .zero;v.textContainer?.lineFragmentPadding=0;v.textContainer?.widthTracksTextView=true
        let size=CGFloat(look.style.writingSize)
        v.font=look.style.newTextFont(size:size)
        v.defaultFont=v.font ?? NSFont.systemFont(ofSize:size)
        v.load(block)
        context.coordinator.rendered=block.data
        v.delegate=context.coordinator
        return v
    }
    func updateNSView(_ v:PrivateText,context:Context){
        context.coordinator.binding=$block
        if v.window?.firstResponder !== v && (v.string != block.text || context.coordinator.rendered != block.data) {
            v.load(block);context.coordinator.rendered=block.data
            v.invalidateIntrinsicContentSize()
        }
    }
    func sizeThatFits(_ proposal:ProposedViewSize,nsView v:PrivateText,context:Context)->CGSize?{
        guard let w=proposal.width,w>0,let tc=v.textContainer,let lm=v.layoutManager else{return nil}
        tc.containerSize=CGSize(width:w,height:10000000)
        lm.ensureLayout(for:tc)
        return CGSize(width:w,height:max(90,ceil(lm.usedRect(for:tc).height)+26))
    }
    final class Coordinator:NSObject,NSTextViewDelegate {
        var rendered:Data?
        var binding:Binding<Block>
        init(_ binding:Binding<Block>){self.binding=binding}
        func textDidChange(_ notification:Notification){
            guard let v=notification.object as? NSTextView else{return}
            var b=binding.wrappedValue;b.text=v.string;b.data=v.rtf(from:NSRange(location:0,length:v.string.utf16.count));rendered=b.data;binding.wrappedValue=b
            v.invalidateIntrinsicContentSize()
        }
    }
}
