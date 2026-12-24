import SwiftUI
import UserNotifications

extension Color {
    static var pine:Color {look.tint}
    static var ink:Color {Color(hex:look.style.theme.ink)}
    static var paper:Color {look.background}
    static var mist:Color {look.side}
    static var muted:Color {ink.opacity(0.72)}
    static var rule:Color {Color.ink.opacity(look.dark ? 0.22:0.12)}
    static var ember:Color {look.style.family == .mono ? .ink:look.dark ? Color(hex:0xFFA276):Color(hex:0xC54F21)}
    static var surface:Color {Color(hex:look.style.theme.panel)}
    static var onAccent:Color {Theme.light(look.style.theme.accent)<0.18 ? .white:.black}
    init(hex:Int){self.init(red:Double((hex>>16)&255)/255,green:Double((hex>>8)&255)/255,blue:Double(hex&255)/255)}
}
func display(_ size:CGFloat)->Font {
    switch look.style.family {
    case .water:return .system(size:size,weight:.medium,design:.serif)
    case .forest:return .custom("Baskerville",size:size+1)
    case .mono:return .system(size:size,weight:.semibold)
    case .customize:break
    }
    if let name=look.style.headingFamily {return .custom(name,size:size)}
    switch look.style.heading {
    case 1:return .system(size:size,weight:.semibold)
    case 2:return .system(size:size,weight:.medium,design:.rounded)
    case 3:return .system(size:size,weight:.medium,design:.monospaced)
    default:return .custom("Georgia",size:size)
    }
}
struct Glyph:View {
    var name:String
    var tip:String
    var action:()->Void
    @State private var hover=false
    init(_ name:String,_ tip:String,_ action:@escaping ()->Void){self.name=name;self.tip=tip;self.action=action}
    var body:some View {
        let theme=look.style.family
        Button(action:action){ Image(systemName:name).symbolRenderingMode(theme.symbolMode)
            .font(.system(size:14,weight:theme == .mono ? .regular:.medium,design:theme == .water ? .rounded:.default)).frame(width:28,height:28).contentShape(Rectangle()) }
            .buttonStyle(.plain).background(hover ? Color.rule : .clear,in:theme.shape(9)).onHover{hover=$0}.help(tip).accessibilityLabel(tip)
    }
}
extension View {
    func box(_ inset:CGFloat=14)->some View {
        let family=look.style.family
        let shape=family.shape(family == .forest ? 15:10,pill:false)
        return self.padding(inset).background(Color.surface.opacity(0.82),in:shape)
            .overlay(shape.strokeBorder(Color.rule).allowsHitTesting(false))
    }
    func captionStyle()->some View {self.font(look.style.family.type(12,.medium)).foregroundStyle(Color.muted)}
}
@MainActor final class Delegate:NSObject,NSApplicationDelegate,UNUserNotificationCenterDelegate {
    var monitors=[Any]()
    var timer:Timer?
    func applicationDidFinishLaunching(_ notification:Notification) {
        UNUserNotificationCenter.current().delegate=self
        if let token=NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.leftMouseDown,.rightMouseDown,.scrollWheel,.leftMouseDragged],handler:{ e in Store.shared.input() ? e:nil }) {monitors.append(token)}
        for name in [NSWorkspace.willSleepNotification,NSWorkspace.screensDidSleepNotification,NSWorkspace.sessionDidResignActiveNotification] {
            monitors.append(NSWorkspace.shared.notificationCenter.addObserver(forName:name,object:nil,queue:.main){ _ in MainActor.assumeIsolated{Store.shared.lock()} })
        }
        timer=Timer.scheduledTimer(withTimeInterval:1,repeats:true){_ in MainActor.assumeIsolated{Store.shared.tick()} }
        if let timer {RunLoop.main.add(timer,forMode:.common)}
        NSApp.activate(ignoringOtherApps:true)
    }
    func applicationDidResignActive(_ notification:Notification) {
        let s=Store.shared
        if !s.unlocked || s.library.lockAway {s.lock()} else {s.save()}
    }
    func applicationDidBecomeActive(_ notification:Notification) {Store.shared.opened()}
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply {
        Store.shared.save() ? .terminateNow : .terminateCancel
    }
    func applicationSupportsSecureRestorableState(_ app:NSApplication)->Bool {false}
    nonisolated func userNotificationCenter(_ center:UNUserNotificationCenter,didReceive response:UNNotificationResponse,withCompletionHandler done:@escaping ()->Void){
        let value=response.notification.request.identifier
        DispatchQueue.main.async {if let id=UUID(uuidString:value){ Store.shared.showReminder(id); NSApp.activate(ignoringOtherApps:true) };done()}
    }
    nonisolated func userNotificationCenter(_ center:UNUserNotificationCenter,willPresent notification:UNNotification,withCompletionHandler done:@escaping (UNNotificationPresentationOptions)->Void){done([.banner])}
}
struct WindowSetup:NSViewRepresentable {
    func makeNSView(context:Context)->NSView {
        let v=NSView()
        DispatchQueue.main.async {
            guard let w=v.window else{return}
            w.isRestorable=false;w.titleVisibility = .hidden;w.titlebarAppearsTransparent=true
            w.backgroundColor=NSColor(Color.paper)
            NotificationCenter.default.addObserver(forName:NSWindow.willCloseNotification,object:w,queue:.main) { _ in MainActor.assumeIsolated{Store.shared.lock()} }
        }
        return v
    }
    func updateNSView(_ v:NSView,context:Context){}
}
@main struct Prife:App {
    @NSApplicationDelegateAdaptor(Delegate.self) var delegate
    @State var s=Store.shared
    var body:some Scene {
        Window("Prife",id:"main"){
            VaultStage(s:s).id(s.generation).background(WindowSetup()).frame(minWidth:920,minHeight:640)
            .foregroundStyle(Color.ink).background(Color.paper).tint(Color.pine)
            .preferredColorScheme(look.dark ? .dark:.light)
            .onChange(of:s.library.options,initial:true){_,v in look.style=v}
            .onChange(of:s.unlocked){_,on in if !on {look.style=Options()}}.ignoresSafeArea()
        }.windowStyle(.hiddenTitleBar).defaultSize(width:1120,height:754)
        .commands{
            CommandGroup(replacing:.newItem){
                Button("Commands…"){s.command=true}.keyboardShortcut("p").disabled(!s.unlocked)
                Button("Customize…"){s.go(.personalize)}.keyboardShortcut(",",modifiers:[.command,.shift]).disabled(!s.unlocked)
                Button("Arrange Layout"){s.arrange()}.keyboardShortcut("e").disabled(!s.unlocked || !s.canDesign)
                Button("New Freeform Page"){s.newBoard()}.keyboardShortcut("n",modifiers:[.command,.option]).disabled(!s.unlocked)
                Button("Toggle Sidebar"){s.sidebar.toggle()}.keyboardShortcut("s",modifiers:[.command,.option]).disabled(!s.unlocked)
                Button("Back"){s.back()}.keyboardShortcut("[").disabled(!s.unlocked || s.history.isEmpty)
                Button("Forward"){s.forward()}.keyboardShortcut("]").disabled(!s.unlocked || s.forwardPath.isEmpty)
                Button("Enclosing Folder"){s.up()}.keyboardShortcut(.upArrow).disabled(!s.unlocked || s.currentFolder==nil)
                Button("New Folder…"){s.naming=NameRequest(parent:s.currentFolder)}.keyboardShortcut("n",modifiers:[.command,.shift,.option]).disabled(!s.unlocked)
                Button("Import Files…"){s.chooseFiles(in:s.currentFolder)}.keyboardShortcut("o").disabled(!s.unlocked)
                Button("Review Highlights…"){s.reviewing=true}.keyboardShortcut("h",modifiers:[.command,.option,.shift]).disabled(!s.unlocked)
                Button("New Page"){s.making=true}.keyboardShortcut("n").disabled(!s.unlocked)
                Button("Quick Note"){s.add(Recipe.note.make())}.keyboardShortcut("n",modifiers:[.command,.shift]).disabled(!s.unlocked)
                Button("Today’s Journal"){s.daily(Date())}.keyboardShortcut("j").disabled(!s.unlocked)
                Button("Search Pages"){s.go(.search)}.keyboardShortcut("k").disabled(!s.unlocked)
                Button("Save"){s.save()}.keyboardShortcut("s").disabled(!s.unlocked)
                Button(s.unlocked ? "Lock Prife":s.prompting ? "Hide key entry":"Enter key…"){
                    if s.unlocked || s.prompting {s.lock()}else{s.requestKey()}
                }.keyboardShortcut("l").disabled(!s.unlocked && !s.exists)
            }
            CommandGroup(replacing:.appSettings){
                Button("Settings…"){s.go(.settings)}.keyboardShortcut(",").disabled(!s.unlocked)
            }
            CommandGroup(replacing:.undoRedo){
                Button("Undo"){NSApp.sendAction(Selector(("undo:")),to:nil,from:nil)}.keyboardShortcut("z")
                Button("Redo"){NSApp.sendAction(Selector(("redo:")),to:nil,from:nil)}.keyboardShortcut("z",modifiers:[.shift,.command])
            }
        }
    }
}
