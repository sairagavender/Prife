import SwiftUI

@Observable final class Look {
    var style=Options()
    var dark:Bool {style.theme.dark}
    var background:Color {Color(hex:style.theme.paper)}
    var side:Color {Color(hex:style.theme.rail)}
    var tint:Color {Color(hex:style.theme.accent)}
}
let look=Look()

struct Arrange<T:RawRepresentable & Hashable>:View where T.RawValue==String {
    var choices:[T]
    @Binding var selected:[T]
    var body:some View {
        VStack(alignment:.leading,spacing:5){
            ForEach(selected,id:\.self){v in
                HStack{
                    Text(v.rawValue)
                    Spacer()
                    Glyph("chevron.up","Move up"){move(v,-1)}.disabled(selected.first==v)
                    Glyph("chevron.down","Move down"){move(v,1)}.disabled(selected.last==v)
                    Glyph("minus.circle","Hide"){selected.removeAll{$0==v}}
                }
            }
            let rest=choices.filter{!selected.contains($0)}
            if !rest.isEmpty {Menu("Add…"){ForEach(rest,id:\.self){v in Button(v.rawValue){selected.append(v)}}}.fixedSize()}
        }.frame(maxWidth:.infinity,alignment:.leading).box()
    }
    func move(_ x:T,_ n:Int){if let i=selected.firstIndex(of:x),selected.indices.contains(i+n){selected.swapAt(i,i+n)}}
}
struct Personalize:View {
    @Bindable var s:Store
    @Binding var opts:Options
    @State private var tab=0
    @State private var reset=false
    @State private var newPrompt=""
    var body:some View {
        VStack(alignment:.leading,spacing:20){
            HStack{
                Text("Customize").font(display(34))
                Spacer()
                Button("Reset layout & preferences"){reset=true}.buttonStyle(.link)
            }
            Picker("Section",selection:$tab){
                Text("Appearance").tag(0);Text("Today").tag(1);Text("Sidebar").tag(2);Text("Writing").tag(3);Text("Memories").tag(4)
            }.pickerStyle(.segmented).labelsHidden()
            Group {
                switch tab {
                case 0:appearance
                case 1:today
                case 2:side
                case 3:writing
                default:memories
                }
            }.toggleStyle(.switch)
        }.alert("Restore defaults?",isPresented:$reset){
            Button("Reset"){let saved=opts.saved;opts=Options();opts.saved=saved;s.sidebar=true};Button("Cancel",role:.cancel){}
        }message:{Text("Your pages and vault key will stay the same. Custom prompts and navigation will reset. Saved themes and boards are kept.")}
    }
    var appearance:some View {
        VStack(alignment:.leading,spacing:19){
            ThemeGallery(opts:$opts)
            Divider()
            Stepper("Page width · \(opts.pageWidth) pt",value:$opts.pageWidth,in:540...1200,step:40)
            Picker("Page order",selection:$opts.order){
                Text("Recently edited").tag(0);Text("Recently created").tag(1);Text("Title").tag(2);Text("Oldest edits first").tag(3)
            }
            Toggle("Compact page lists",isOn:$opts.compact)
            Toggle("Hide page previews",isOn:$opts.hidePreviews)
        }
    }
    var side:some View {
        VStack(alignment:.leading,spacing:13){
            Stepper("Sidebar width · \(opts.sidebarWidth) pt",value:$opts.sidebarWidth,in:180...280,step:10)
            Toggle("Show sidebar on unlock",isOn:$opts.sidebar)
            HStack(spacing:18){
                Toggle("Pins",isOn:$opts.showPinned);Toggle("Folders",isOn:$opts.showFolders);Toggle("Tags",isOn:$opts.showTags)
            }
            Text("Navigation").font(.headline)
            NavigationIcons(opts:$opts)
            Text("Press ⌘P to reach any hidden section.").captionStyle()
            Arrange(choices:Destination.allCases,selected:$opts.nav)
        }
    }
    var today:some View {
        VStack(alignment:.leading,spacing:14){
            TextField("Today heading",text:$opts.name).textFieldStyle(.roundedBorder)
            Stepper("Recent pages · \(opts.recentLimit)",value:$opts.recentLimit,in:1...30)
            Button("Design the Today board"){s.go(.today);s.arrange()}.buttonStyle(Primary())
            Text("Sections in list view").font(.headline)
            Arrange(choices:Widget.allCases,selected:$opts.widgets)
            Text("Shortcuts").font(.headline)
            Arrange(choices:Recipe.allCases,selected:$opts.shortcuts)
        }
    }
    var writing:some View {
        VStack(alignment:.leading,spacing:16){
            FontChooser(title:"Writing font",family:$opts.writingFamily)
            Picker("New writing blocks",selection:$opts.writingFont){
                Text(opts.family == .customize ? "System":"Theme default").tag(0);Text("Georgia").tag(1);Text("Monospace").tag(2)
            }
            .onChange(of:opts.writingFont){_,_ in opts.writingFamily=nil}
            Stepper("Type size · \(opts.writingSize) pt",value:$opts.writingSize,in:12...30)
            Toggle("Show word count",isOn:$opts.wordCount)
            Picker("Daily journal template",selection:$opts.journalTemplate){
                Text("Journal").tag(nil as UUID?)
                ForEach(s.library.pages.filter{$0.template && !$0.trashed}){p in Text(p.name).tag(Optional(p.id))}
            }
            Picker("Timetable drag step",selection:$opts.snap){
                ForEach([1,5,10,15,30],id:\.self){i in Text("\(i) minutes").tag(i)}
            }
            Divider()
            Text("Writing prompts").font(.headline)
            ForEach(opts.prompts.indices,id:\.self){i in
                HStack{Text(opts.prompts[i]);Spacer();Glyph("minus.circle","Remove prompt"){opts.prompts.remove(at:i)}}
            }
            HStack{
                TextField("A prompt of your own",text:$newPrompt).textFieldStyle(.roundedBorder)
                Button("Add"){opts.prompts.append(newPrompt);newPrompt=""}.buttonStyle(SecondaryAction()).disabled(newPrompt.isEmpty)
            }
        }
    }
    var memories:some View {
        VStack(alignment:.leading,spacing:16){
            Picker("Resurface pages",selection:$opts.cadence){
                Text("Adaptive").tag(0);Text("Daily").tag(1);Text("Every 3 days").tag(3);Text("Weekly").tag(7);Text("Monthly (30 days)").tag(30);Text("Manual only").tag(-1)
            }.onChange(of:opts.cadence){_,n in if n == -1{s.memory=nil}}
            Toggle("Count visits and active time on this Mac",isOn:$opts.counting)
            Text("Adaptive mode looks at the last seven days. More frequent visits and longer sessions move the next memory closer, up to once a day. Each page rests for at least a week.").foregroundStyle(Color.muted)
            Text("Choose pages using ••• or turn on Memories in a folder.").captionStyle()
            Button("Manage included pages"){s.go(.memories)}.buttonStyle(SecondaryAction())
        }
    }
}
extension Destination {
    var route:Route {
        switch self {
        case .today:return .today
        case .all:return .all
        case .templates:return .templates
        case .calendar:return .calendar
        case .reminders:return .reminders
        case .memories:return .memories
        case .tasks:return .tasks
        case .media:return .media
        case .insights:return .insights
        case .random:return .search
        }
    }
    var symbol:String {
        ["sun.max","square.stack","calendar","bell","sparkles","square.grid.2x2","checklist","photo.on.rectangle","chart.bar","shuffle"][Self.allCases.firstIndex(of:self)!]
    }
}
@MainActor func run(_ d:Destination,_ s:Store){
    if d == .random {if let p=s.library.active.filter({($0.reminder ?? .distantPast)<=Date()}).randomElement(){s.go(.page(p.id))}}
    else{s.go(d.route)}
}
struct CommandsPanel:View {
    var s:Store
    @State private var filter=""
    @FocusState private var focused:Bool
    struct Action:Identifiable {
        var id=UUID()
        var name:String
        var icon:String
        var go:()->Void
        init(_ n:String,_ i:String,_ g:@escaping()->Void){name=n;icon=i;go=g}
    }
    var matches:[Action] {
        var commands=[Action("Customize","slider.horizontal.3"){s.go(.personalize)},Action("Settings","gearshape"){s.go(.settings)},Action("Go home","house"){s.go(s.home)},Action("Lock","lock"){s.lock()}]
        for d in Destination.allCases {commands.append(Action(d.rawValue,s.library.options.navigationIcon(d)){run(d,s)})}
        for r in Recipe.allCases {commands.append(Action("New "+r.rawValue,r.icon){s.add(r.make())})}
        commands.append(Action("Review highlights","highlighter"){s.reviewing=true})
        commands.append(Action("New folder","folder.badge.plus"){s.naming=NameRequest(parent:s.currentFolder)})
        for f in s.library.folders {commands.append(Action(s.library.path(f.id),f.icon ?? "folder"){s.go(.folder(f.id))})}
        for p in s.library.active {commands.append(Action(p.name,p.icon){s.go(.page(p.id))})}
        return commands.filter{filter.isEmpty || $0.name.localizedCaseInsensitiveContains(filter)}
    }
    var body:some View {
        VStack(alignment:.leading){
            HStack{Image(systemName:"magnifyingglass");TextField("Find a page, tool or command",text:$filter).textFieldStyle(.plain).font(.title3).focused($focused).onSubmit{if let a=matches.first{s.command=false;a.go()}};Glyph("xmark","Close"){s.command=false}}
            Divider()
            ScrollView{
                LazyVStack(alignment:.leading){
                    ForEach(matches){a in
                        Button{s.command=false;a.go()}label:{HStack{SymbolView(value:a.icon).frame(width:22);Text(a.name)}.lineLimit(1).padding(8).frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())}.buttonStyle(.plain)
                    }
                }
            }
        }.padding(20).frame(width:500,height:430).background(Color.paper).onAppear{focused=true}
    }
}
