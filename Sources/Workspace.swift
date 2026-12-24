import SwiftUI
struct Workspace:View {
    @Bindable var s:Store
    @AppStorage("hideUnlockButton") private var hideUnlockButton=false
    @State private var deleting:UUID?
    @State private var dropTarget:Route?
    @FocusState private var searchFocus:Bool
    var pages:[Page]{s.library.active}
    var opts:Options{s.library.options}
    var width:CGFloat {if s.boardActive{return 2400};if case .page(let id)=s.route,let i=s.index(id),s.library.pages[i].wide==true{return 1600};return CGFloat(opts.pageWidth)}
    var body:some View {
        HStack(spacing:0){
            if s.sidebar {sidebar.frame(width:CGFloat(opts.sidebarWidth)).background{Atmosphere(opts:opts,rail:true)};Divider()}
            VStack(spacing:0){
                HStack(spacing:10){
                    Glyph("sidebar.left","Toggle sidebar"){s.sidebar.toggle()}
                    Glyph("chevron.left","Back"){s.back()}.disabled(s.history.isEmpty)
                    if !s.forwardPath.isEmpty {Glyph("chevron.right","Forward"){s.forward()}}
                    if s.demo {Text("Sample vault · Changes won’t be saved").captionStyle()}
                    else if !s.status.isEmpty {Text(s.status).foregroundStyle(.red);Glyph("xmark","Dismiss"){s.status=""}}
                    Spacer()
                    if s.demo {Button("Exit preview"){s.lock()}.buttonStyle(.link)}
                    if s.canDesign {DesignButton(s:s)}
                    if case .page(let id)=s.route,let p=pages.first(where:{$0.id==id}) {PageActions(s:s,page:p).id(id)}
                    else if case .folder(let id)=s.route,let f=s.library.folders.first(where:{$0.id==id}) {
                        let recipe=f.defaultPage ?? .note
                        HStack(spacing:5){
                            Button{s.newPage(recipe,in:id)}label:{Label(recipe == .note ? "New page":recipe.rawValue,systemImage:opts.family == .water ? "plus.circle.fill":opts.family == .forest ? "square.and.pencil":"plus")}.buttonStyle(Primary())
                            Menu{CreationMenu(s:s,folder:f)}label:{Image(systemName:"chevron.down").frame(width:24,height:28)}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Create in this folder")
                        }
                    }
                    else {Button{ s.making=true } label:{Label("New page",systemImage:opts.family == .water ? "plus.circle.fill":opts.family == .forest ? "square.and.pencil":"plus")}.buttonStyle(Primary())}
                }.padding(.leading,s.sidebar ? 20:86).padding(.trailing,24).frame(height:64)
                if pages.contains(where:{($0.reminder ?? .distantFuture)<=s.now}),s.route != .reminders {
                    banner("bell","You have a reminder"){s.go(.reminders)}
                }
                if let id=s.memory,let p=pages.first(where:{$0.id==id && s.library.eligible($0) && ($0.reminder ?? .distantPast)<=s.now}),s.route != .memories {
                    banner("sparkles","A memory · "+p.name){s.memory=nil;s.go(.page(id))}
                }
                if !s.lastTrash.isEmpty && s.route != .trash {
                    HStack{
                        Text(s.lastTrash.count==1 ? "Page moved to Trash":"Pages moved to Trash").captionStyle()
                        Button("Undo"){for id in Array(s.lastTrash){s.restorePage(id)}}.foregroundStyle(Color.pine)
                        Spacer();Glyph("xmark","Dismiss"){s.lastTrash=[]}
                    }.padding(.horizontal,22).frame(height:34).background(Color.mist)
                }
                ScrollViewReader{scroll in
                ScrollView{
                    VStack(alignment:.leading,spacing:22) {content}
                        .frame(maxWidth:width,alignment:.leading).padding(.horizontal,s.boardActive ? 24:44).padding(.top,s.boardActive ? 6:24).padding(.bottom,100).frame(maxWidth:.infinity)
                }.id(s.route)
                .task(id:s.jumpTo){
                    guard let target=s.jumpTo else{return}
                    try? await Task.sleep(nanoseconds:160_000_000)
                    guard s.jumpTo==target,!Task.isCancelled else{return}
                    scroll.scrollTo(target,anchor:.center)
                    s.jumpTo=nil;s.jumpRange=nil
                }
                }
            }
        }.background{Atmosphere(opts:opts)}
        .font(opts.family.type(13))
        .symbolRenderingMode(opts.family.symbolMode)
        .buttonStyle(.plain)
        .sheet(isPresented:$s.command){CommandsPanel(s:s)}
        .sheet(isPresented:$s.making){TemplateSheet(s:s)}
        .sheet(isPresented:$s.changing){Gate(s:s,changing:true)}
        .sheet(item:$s.naming){NameSheet(s:s,request:$0)}
        .sheet(isPresented:$s.reviewing){HighlightReview(s:s)}
        .alert("Remove folder?",isPresented:Binding(get:{s.removingFolder != nil},set:{if !$0{s.removingFolder=nil}}),presenting:s.removingFolder){folder in
            Button("Remove folder",role:.destructive){s.removeFolder(folder)}
            Button("Cancel",role:.cancel){}
        }message:{folder in Text("Pages in “"+folder.name+"” will be unfiled. Subfolders will move up one level. No pages will be deleted.")}
        .alert("Import report",isPresented:Binding(get:{!s.importReport.isEmpty},set:{if !$0{s.importReport=""}})){Button("OK"){}}
            message:{Text(s.importReport)}
        .alert("Delete permanently?",isPresented:Binding(get:{deleting != nil},set:{if !$0{deleting=nil}}),presenting:deleting){id in
            Button("Delete",role:.destructive){s.lastTrash.removeAll{$0==id};s.library.pages.removeAll{$0.id==id}}
            Button("Cancel",role:.cancel){}
        }
    }
    @ViewBuilder func banner(_ icon:String,_ title:String,action:@escaping ()->Void)->some View {
        HStack{
            Button(action:action){Label(title,systemImage:icon).lineLimit(1)}
            Spacer()
            if icon=="sparkles"{Glyph("xmark","Dismiss"){s.memory=nil}}
        }.padding(.horizontal,20).frame(height:36).background(Color.mist)
    }
    func nav(_ route:Route,_ title:String,_ symbol:String)->some View {
        Button{s.go(route)} label:{
            HStack(spacing:11){
                SymbolView(value:symbol).frame(width:17).foregroundStyle(Color.pine)
                Text(title).lineLimit(1)
                Spacer(minLength:0)
                if route == .search {Text("⌘K").captionStyle()}
                if route == s.home && route != .today {Image(systemName:"house.fill").font(.caption)}
            }.padding(.horizontal,11).frame(height:34).contentShape(Rectangle())
                .background{NavigationSelection(selected:s.route==route)}
        }.font(opts.family.type(14,s.route==route ? .semibold:.regular))
    }
    var tags:[String] {Array(Set(pages.flatMap{$0.labels})).sorted()}
    var sidebar:some View {
        VStack(alignment:.leading,spacing:2) {
            Button{s.go(s.home)} label:{
                HStack(spacing:8){Image(systemName:opts.family.mark).font(.title2);Text("Prife").font(display(26))}
            }.foregroundStyle(Color.pine).padding(.leading,11).padding(.top,46).padding(.bottom,21)
            ScrollView{
                VStack(alignment:.leading,spacing:2) {
                    nav(.search,"Search","magnifyingglass")
                    ForEach(opts.nav){d in
                        if d == .random {Button{run(.random,s)}label:{HStack{SymbolView(value:opts.navigationIcon(d));Text(d.rawValue)}.padding(.leading,11).frame(height:34)}}
                        else {nav(d.route,d.rawValue,opts.navigationIcon(d))}
                    }
                    if opts.showPinned && pages.contains(where:{$0.pinned}){
                        sideTitle("Pinned")
                        ForEach(pages.filter{$0.pinned}){p in nav(.page(p.id),p.name,p.icon).contextMenu{PageMenu(s:s,page:p)}}
                    }
                    if opts.showFolders {
                        HStack{Text("Folders").captionStyle();Spacer();Glyph("plus","New folder"){s.naming=NameRequest()}}
                            .padding(.horizontal,10).padding(.top,16).contentShape(Rectangle())
                            .contextMenu{
                                Button("New folder…"){s.naming=NameRequest()}
                                Button("Expand all"){for i in s.library.folders.indices {s.library.folders[i].collapsed=false}}
                                Button("Collapse all"){for i in s.library.folders.indices {s.library.folders[i].collapsed=true}}
                            }
                        ForEach(s.library.tree(visibleOnly:true)){f in FolderSidebar(s:s,folder:f)}
                    }
                    if opts.showTags && !tags.isEmpty {
                        sideTitle("Tags")
                        ForEach(tags,id:\.self){t in filingDestination(.tag(t),t,"number")}
                    }
                }
            }
            Divider()
            HStack{
                Glyph("gearshape","Settings"){s.go(.settings)}
                Glyph("slider.horizontal.3","Customize"){s.go(.personalize)}
                    .contextMenu{
                        ForEach(StudioTheme.allCases){theme in
                            Button{ s.library.options.studio=theme }label:{Label(theme.title,systemImage:theme==opts.family ? "checkmark":"paintpalette")}
                        }
                    }
                Glyph("trash","Trash"){s.go(.trash)}
                Spacer()
                Button{s.lock()}label:{Label(s.demo ? "Exit":"Lock",systemImage:"lock")}.padding(.trailing,10)
            }.foregroundStyle(Color.muted).padding(.vertical,12)
        }.padding(.horizontal,13)
    }
    func filingDestination(_ route:Route,_ name:String,_ icon:String)->some View {
        nav(route,name,icon)
            .contextMenu{
                Button("New page with tag"){s.go(route);s.add(Recipe.note.make())}
                Button("New from template…"){s.go(route);s.making=true}
            }
            .overlay(RoundedRectangle(cornerRadius:8).stroke(dropTarget==route ? Color.pine:.clear,lineWidth:2).allowsHitTesting(false))
            .dropDestination(for:PrifeDrag.self){items,_ in
                guard let first=items.first else{return false}
                return s.filePage(first,at:route)
            }isTargeted:{over in
                if over {dropTarget=route}else if dropTarget==route {dropTarget=nil}
            }
    }
    func sideTitle(_ str:String)->some View {Text(str).captionStyle().padding(.leading,11).padding(.top,22).padding(.bottom,5)}
    func title(_ str:String)->some View {Text(str).font(display(35)).tracking(-0.8)}
    func section(_ str:String)->some View {Text(str).font(look.style.family.type(16,.semibold))}
    @ViewBuilder var content:some View {
        switch s.route {
        case .today:Today(s:s)
        case .personalize:Personalize(s:s,opts:$s.library.options)
        case .tasks:title("Tasks");TaskIndex(s:s,openOnly:false)
        case .media:title("Photo library");PhotosIndex(s:s)
        case .insights:title("Insights");Insights(s:s)
        case .all:
            HStack{
                title("All pages");Spacer()
                Glyph("highlighter","Review highlights"){s.reviewing=true}
                Glyph("folder.badge.plus","New folder"){s.naming=NameRequest()}
                Glyph("paperclip","Import files"){s.chooseFiles(in:nil)}
            }
            rows(pages)
        case .page(let id):
            if let i=s.index(id),!s.library.pages[i].trashed {
                Editor(s:s,page:pageBinding(s.library.pages[i])).id(id)
            } else {Text("This page is no longer available.").captionStyle()}
        case .folder(let id):
            if let f=s.library.folders.first(where:{$0.id==id}){FolderDetail(s:s,folder:f).id(id)}
            else{Text("Folder removed.")}
        case .tag(let t):title("#"+t);rows(pages.filter{$0.labels.contains(t)})
        case .trash:title("Trash");rows(s.library.pages.filter{$0.trashed})
        case .templates:title("My templates");Text("Save a page as a template from its ••• menu. Open a template here to create a copy.").foregroundStyle(Color.muted)
            rows(s.library.pages.filter{$0.template && !$0.trashed})
        case .search:
            HStack{Image(systemName:"magnifyingglass");TextField("Search titles, tags, writing and tables",text:$s.query).textFieldStyle(.plain).font(.title3).focused($searchFocus)}.box().task{await Task.yield();searchFocus=true}
            if !s.query.isEmpty {
                ForEach(s.library.orderedFolders.filter{$0.name.localizedCaseInsensitiveContains(s.query) || $0.caption?.localizedCaseInsensitiveContains(s.query)==true}){f in
                    Button{s.go(.folder(f.id))}label:{HStack{SymbolView(value:f.icon ?? "folder");Text(s.library.path(f.id));Spacer();Image(systemName:"chevron.right")}.foregroundStyle(Color.pine).contentShape(Rectangle())}.contextMenu{FolderMenu(s:s,f:f)}
                }
            }
            rows(pages.filter{$0.matches(s.query)})
        case .calendar:
            title("Calendar")
            HStack(alignment:.top,spacing:32){
                DatePicker("Day",selection:$s.selectedDay,displayedComponents:.date).labelsHidden().datePickerStyle(.graphical).fixedSize()
                VStack(alignment:.leading,spacing:15){
                    section(s.selectedDay.formatted(date:.long,time:.omitted))
                    Button("Open daily journal"){s.daily(s.selectedDay)}.buttonStyle(Primary())
                    Text("Pages created or due on this day").captionStyle()
                }
            }
            rows(pages.filter{keyDay($0.created)==keyDay(s.selectedDay) || $0.reminder.map{keyDay($0)==keyDay(s.selectedDay)}==true})
        case .reminders:
            title("Reminders")
            Text("Use the bell on any page to schedule a private reminder.").foregroundStyle(Color.muted)
            rows(pages.filter{$0.reminder != nil}.sorted{$0.reminder!<$1.reminder!})
        case .memories:
            title("Memories")
            Text("Choose pages or whole folders to revisit. Older pages get priority, and the rhythm adapts to your active time and visits. Future reminders stay out until they’re due.").font(.system(size:15)).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
            Button("Surprise me"){if let id=s.library.pick(Date(),automatic:false){s.showMemory(id)}}.buttonStyle(Primary()).disabled(s.library.pick(Date(),automatic:false)==nil)
            if let id=s.memory,let p=pages.first(where:{$0.id==id && s.library.eligible($0) && ($0.reminder ?? .distantPast)<=s.now}){
                VStack(alignment:.leading,spacing:12){
                    Text(p.created.formatted(date:.long,time:.omitted)).captionStyle()
                    Text(p.name).font(display(25))
                    Text(p.snippet)
                    Button("Open page →"){s.memory=nil;s.go(.page(id))}.buttonStyle(.link)
                }.frame(maxWidth:.infinity,alignment:.leading).box(22)
            }
            section("Included pages");rows(pages.filter{s.library.eligible($0)})
        case .settings:preferences
        }
    }
    func pageBinding(_ p:Page)->Binding<Page> {
        Binding(get:{s.index(p.id).map{s.library.pages[$0]} ?? p},set:{value in
            if let i=s.index(p.id){var v=value;v.edited=Date();s.library.pages[i]=v}
        })
    }
    var preferences:some View {
        VStack(alignment:.leading,spacing:22){
            title("Settings")
            Button("Customize appearance and tools"){s.go(.personalize)}.buttonStyle(Primary())
            section("Home")
            Picker("Open Prife to",selection:$s.library.home){
                Text("Today").tag(nil as UUID?)
                ForEach(s.library.orderedFolders){f in Text("Folder · "+s.library.path(f.id)).tag(Optional(f.id))}
                ForEach(pages){p in Text(p.name).tag(Optional(p.id))}
            }.frame(maxWidth:420)
            Divider()
            section("Privacy")
            Picker("Lock after inactivity",selection:$s.library.idle){ForEach([1,2,5,10,15,30,60],id:\.self){n in Text("\(n) min").tag(n)}}.frame(width:280)
            if !s.demo {
                VStack(alignment:.leading,spacing:6){
                    Toggle("Hide the Unlock button",isOn:$hideUnlockButton).toggleStyle(.switch)
                    Text("On the scrambled screen, click Prife or press ⌘L to enter your key. Press Esc to hide the form.").captionStyle()
                }
            }
            Toggle("Lock when switching to another app",isOn:$s.library.lockAway).toggleStyle(.switch)
            if !s.demo {
                HStack{
                    Button("Change vault key"){s.error="";s.changing=true}.buttonStyle(Primary())
                    Button("Save encrypted backup…"){s.backup()}.buttonStyle(SecondaryAction())
                }
                Text("Backups use the key that was active when you saved them.").captionStyle()
            }
            Divider()
            section("Last 7 days")
            let w=s.library.week(Date())
            Text("\(w.opens) visits   ·   \(w.seconds/60) active minutes")
            if opts.cadence == -1 {Text("Memories are manual only.").captionStyle()}
            else {Text("Memories every ~\(Int(s.library.interval(Date())/3600)) hours when eligible pages are available.").captionStyle()}
            Text("Usage stays encrypted on this Mac. Only pages you include can resurface.").captionStyle()
        }
    }
    @ViewBuilder func rows(_ list:[Page])->some View {
        if list.isEmpty {Text(s.route == .search ? "No matching pages." : "No pages here yet.").foregroundStyle(Color.muted).padding(.top,16)}
        else {
            LazyVStack(spacing:0){
                ForEach(s.route == .reminders ? list:s.library.sortedPages(list)){p in
                    HStack{
                        PageRow(s:s,page:p).disabled(p.trashed)
                        if p.trashed {
                            Button("Restore"){
                                s.restorePage(p.id)
                            }.buttonStyle(.link)
                            Glyph("trash","Delete permanently"){deleting=p.id}
                        } else {Glyph("trash","Move to Trash"){s.trash(p.id)}.foregroundStyle(Color.muted)}
                    }
                    Divider()
                }
            }
        }
    }
}
struct PageRow:View {
    var s:Store
    var page:Page
    var icon:some View {
        SymbolView(value:page.icon).font(.system(size:17)).foregroundStyle(Color.pine).frame(width:25,height:34)
            .contentShape(Rectangle())
    }
    func open(){
        if page.template {s.copy(page)}else if !page.trashed {s.go(.page(page.id))}
    }
    var body:some View {
        HStack(spacing:12){
            if page.template || page.trashed {
                icon.onTapGesture{open()}
            }else{
                icon.help("Drag to a folder or tag")
                    .draggable(PrifeDrag(token:s.dragToken(page.id))){Image(systemName:"doc").padding(8).background(Color.mist)}
                    .onTapGesture{open()}
            }
            Button(action:open){details}.buttonStyle(.plain)
        }
        .contentShape(Rectangle()).contextMenu{PageMenu(s:s,page:page)}
    }
    var details:some View {
        HStack(spacing:14){
            VStack(alignment:.leading,spacing:4){
                Text(page.name).font(look.style.family.type(15,.medium)).lineLimit(1)
                if let folder=page.folder,s.route == .search || s.route == .all {Text(s.library.path(folder)).captionStyle().lineLimit(1)}
                if !s.library.options.hidePreviews && !page.snippet.isEmpty && page.snippet != page.name {Text(page.snippet).lineLimit(1).captionStyle()}
            }
            Spacer(minLength:12)
            if let date=page.reminder {
                Label(date.formatted(date:.abbreviated,time:.shortened),systemImage:"bell").font(.caption).foregroundStyle(date<=s.now ? Color.ember:Color.muted)
            } else { Text(page.edited.formatted(.dateTime.month(.abbreviated).day())).captionStyle() }
        }.padding(.vertical,s.library.options.compact ? 5:13).frame(minHeight:s.library.options.compact ? 36:56).contentShape(Rectangle())
    }
}
struct Today:View {
    var s:Store
    var body:some View {
        VStack(alignment:.leading,spacing:18){
            TodayHeader(s:s)
            if let desk=s.library.dashboard,desk.layout?.active==true {
                BoardView(s:s,page:Binding(get:{s.library.dashboard ?? desk},set:{s.library.dashboard=$0}),home:true)
            } else {
                ForEach(opts.widgets){widget in WidgetBody(s:s,widget:widget)}
                if opts.widgets.isEmpty {Button("Choose sections"){s.go(.personalize)}.buttonStyle(Primary())}
            }
        }
    }
    var opts:Options{s.library.options}
}
struct WidgetBody:View {
    var s:Store
    var widget:Widget
    var inCard=false
    @State private var thought=""
    var body:some View {component(widget)}
    var opts:Options{s.library.options}
    @ViewBuilder func component(_ widget:Widget)->some View {
        switch widget {
        case .clock:
            TimelineView(.periodic(from:.now,by:1)){ctx in
                VStack(alignment:.leading,spacing:5){
                    Text(ctx.date.formatted(date:.omitted,time:.shortened)).font(display(31)).minimumScaleFactor(0.5).lineLimit(1)
                    Text(ctx.date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())).captionStyle()
                }
            }
        case .daily:
            Button{s.daily(Date())}label:{Label("Open today’s journal",systemImage:"book.closed")}.buttonStyle(Primary())
        case .calendar:
            DatePicker("Day",selection:Binding(get:{s.selectedDay},set:{s.selectedDay=$0;s.go(.calendar)}),displayedComponents:.date).labelsHidden().datePickerStyle(.graphical)
        case .painting:GalleryCard()
        case .capture:
            HStack(spacing:14){
                Image(systemName:opts.family == .water ? "paintbrush.pointed.fill":opts.family == .forest ? "pencil.tip":"square.and.pencil").font(.title3).foregroundStyle(Color.pine)
                TextField("Capture a thought…",text:$thought,axis:.vertical).textFieldStyle(.plain).font(opts.family.type(16)).lineLimit(1...5).onSubmit{capture()}
                Glyph("arrow.up.circle.fill","Save as a page"){capture()}.disabled(thought.isEmpty)
            }.box(18)
        case .shortcuts:
            if opts.shortcuts.isEmpty {Text("Add shortcuts in Customize → Today.").captionStyle()}
            if !opts.shortcuts.isEmpty {
                LazyVGrid(columns:[GridItem(.adaptive(minimum:125),alignment:.leading)],alignment:.leading,spacing:13){
                    ForEach(opts.shortcuts){r in
                        Button{if r == .journal{s.daily(Date())}else{s.add(r.make())}}label:{Label(r == .journal ? "Daily journal":r.rawValue,systemImage:opts.family.shortcut(r))}
                    }
                }.foregroundStyle(Color.pine).font(look.style.family.type(13,.medium))
            }
        case .schedule:
            if let plan=s.library.active.filter({$0.pinned}).flatMap({$0.blocks}).first(where:{$0.kind == .schedule})?.plan {
                let minutes=Calendar.current.component(.hour,from:s.now)*60+Calendar.current.component(.minute,from:s.now)
                let i=plan.periods.lastIndex(where:{$0.start<=minutes}) ?? 0
                HStack{
                    Image(systemName:"clock")
                    Text("Now").fontWeight(.semibold)
                    Text(plan.periods[i].name.isEmpty ? "Open time":plan.periods[i].name)
                    Spacer();Text(clockText(plan.periods[i].start)+" – "+clockText(plan.end(i))).monospacedDigit()
                }.padding(16).background(Color.mist,in:RoundedRectangle(cornerRadius:10))
            } else {Button("Pin a timetable to show your current period"){s.go(.all)}.buttonStyle(.link)}
        case .goals:
            let goals=s.library.active.filter{$0.pinned}.flatMap{$0.blocks}.filter{$0.kind == .goal && $0.target>0}
            if goals.isEmpty {Button("Pin a page with a goal to see it here"){s.go(.all)}.buttonStyle(.link)}
            ForEach(Array(goals.prefix(3).indices),id:\.self){i in
                let b=goals[i]
                VStack{HStack{Text(b.text.isEmpty ? "Goal":b.text);Spacer();Text((b.current/b.target).formatted(.percent.precision(.fractionLength(0))))};ProgressView(value:min(1,max(0,b.current/b.target)))}
            }
        case .tasks:
            VStack(alignment:.leading){if !inCard {Text("Open tasks").font(.headline)};TaskIndex(s:s,openOnly:true)}
        case .habits,.events:
            let kind:Kind=widget == .habits ? .habit:.countdown
            VStack(alignment:.leading,spacing:12){
                if !inCard {Text(widget.rawValue).font(.headline)}
                let ps=s.library.active.filter{$0.blocks.contains{$0.kind==kind}}
                if ps.isEmpty {Text("Add a "+kind.rawValue.lowercased()+" block on any page.").captionStyle()}
                ForEach(ps){p in
                    ForEach(p.blocks.filter{$0.kind==kind}){b in
                        HStack{Button(b.text.isEmpty ? p.name:b.text){s.go(.page(p.id))};Spacer()
                            if kind == .habit {
                                let key=keyDay(s.now)
                                Glyph(b.logs[key] != nil ? "checkmark.circle.fill":"circle","Log today"){s.modify(p.id,b.id){$0.logs[key]=$0.logs[key]==nil ? 1:nil}}
                            }else{Text(b.date.formatted(date:.long,time:.omitted)).captionStyle()}
                        }
                    }
                }
            }
        case .activity:Insights(s:s)
        case .prompt:PromptView(s:s)
        case .pinned:
            VStack(alignment:.leading){if !inCard {Text("Pinned").font(.headline)};if !s.library.active.contains(where:{$0.pinned}) {Text("Pin a page to show it here.").captionStyle()};ForEach(s.library.active.filter{$0.pinned}){p in PageRow(s:s,page:p)}}
        case .recent:
            if s.library.active.isEmpty {
                Divider()
                Text("Start a page").font(display(24))
                Text("Mix writing, photos, schedules and trackers on any page. Pin a timetable or goal to see it here.").foregroundStyle(Color.muted)
                Button("Browse templates"){s.making=true}.buttonStyle(Primary())
            } else {
                VStack(spacing:0){
                    if !inCard {HStack{Text("Recent pages").font(look.style.family.type(17,.semibold));Spacer();Button("View all"){s.go(.all)}.buttonStyle(.link)}.padding(.bottom,10)}
                    ForEach(s.library.active.prefix(opts.recentLimit)){p in PageRow(s:s,page:p);Divider()}
                }
            }
        }
    }
    func capture(){
        guard !thought.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else{return}
        var p=Page(title:String(thought.prefix(46)));p.blocks=[Block(.text,thought)]
        s.library.pages.insert(p,at:0);thought=""
    }
}
struct TemplateSheet:View {
    var s:Store
    @State private var query=""
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            HStack{Text("New page").font(display(30));Spacer();Glyph("xmark","Close"){s.making=false}}
            if let id=s.currentFolder {Label(s.library.path(id),systemImage:"folder").captionStyle().lineLimit(1)}
            TextField("Search templates",text:$query).textFieldStyle(.roundedBorder)
            Button{s.newBoard()}label:{
                HStack{Image(systemName:"rectangle.3.group");Text("Freeform page").fontWeight(.medium);Text("Start with an empty board").captionStyle();Spacer();Image(systemName:"arrow.right")}.frame(maxWidth:.infinity).padding(12).background(Color.mist,in:RoundedRectangle(cornerRadius:10))
            }.buttonStyle(.plain)
            ScrollView{LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:10){
                ForEach(Recipe.allCases.filter{query.isEmpty || $0.rawValue.localizedCaseInsensitiveContains(query)}){r in
                    Button{s.add(r.make())}label:{
                        HStack(spacing:12){Image(systemName:look.style.family.shortcut(r)).font(.title3).foregroundStyle(Color.pine).frame(width:22);Text(r.rawValue);Spacer()}
                            .frame(height:24).box(12).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            }.frame(height:325)
            let saved=s.library.pages.filter{$0.template && !$0.trashed}
            if !saved.isEmpty {Menu("My templates"){ForEach(saved){p in Button(p.name){s.copy(p)}}}}
            Text("Every page supports all tools. Use + inside a page to combine them.").captionStyle()
        }.padding(30).frame(width:660).background(Color.paper)
    }
}
