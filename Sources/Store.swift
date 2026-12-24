import SwiftUI
import UserNotifications
import UniformTypeIdentifiers

/// Share only a per-session identifier with drop targets inside this process.
/// Treating a drag as plain text would let editors insert its token into notes.
struct PrifeDrag:Codable,Transferable {
    var token:String
    static var transferRepresentation:some TransferRepresentation {
        CodableRepresentation(contentType:UTType(exportedAs:"life.prife.mac.drag"))
            .visibility(.ownProcess)
    }
}

enum Route:Hashable {
    case tasks,media,insights,personalize,today,all,memories,reminders,trash,calendar,search,settings,templates
    case page(UUID),folder(UUID),tag(String)
}
@MainActor @Observable final class Store {
    static let shared=Store()
    private let url:URL
    private var retryBytes:Data?
    @ObservationIgnored private var usageOnly=false
    private var vault:Vault?
    var method:Method = .password
    var exists=false
    var unlocked=false
    var prompting=false
    var revealing=false
    func requestKey(){
        guard !unlocked,exists else{return}
        input()
        prompting=true
    }
    func concealPrompt(){
        guard prompting else{return}
        prompting=false
        if retryBytes==nil {error=""}
    }
    var demo=false
    var error=""
    var status=""
    var library=Library() { didSet { queueSave() } }
    var designing=false
    var route=Route.today {didSet{if route != oldValue{designing=false}}}
    var history=[Route]()
    var forwardPath=[Route]()
    var folderSearch=[UUID:FolderSearch]()
    var query=""
    var making=false
    var naming:NameRequest?
    var removingFolder:Folder?
    var jumpTo:UUID?
    var jumpRange:NSRange?
    var reviewing=false
    var lastTrash:[UUID]=[]
    var importReport=""
    var changing=false
    var sidebar=true
    var command=false
    var memory:UUID?
    var selectedDay=Date()
    var now=Date()
    var generation=UUID()
    var pendingNotification:UUID?
    @ObservationIgnored private var lastInput=Date()
    @ObservationIgnored private var lastTick=Date()
    @ObservationIgnored private var saving:DispatchWorkItem?
    @ObservationIgnored private var dirty=false
    @ObservationIgnored private var failures=0
    @ObservationIgnored private var retry=Date.distantPast
    init(url:URL=URL.applicationSupportDirectory.appending(path:"Prife/Library.prife")) {self.url=url;checkFile()}
    func checkFile(){
        if retryBytes != nil {exists=true;return}
        exists=FileManager.default.fileExists(atPath:url.path)
        if exists {
            do {
                let f=try FileHandle(forReadingFrom:url)
                defer{try? f.close()}
                method=try Vault.method(try f.read(upToCount:Vault.headerLength) ?? Data())
            } catch {self.error="Couldn’t read your vault. The file was left untouched."}
        }
    }
    func verify(_ secret:String)->Bool {
        guard unlocked,!demo,Date()>=retry,let vault else {error="Wait a few seconds before trying again.";return false}
        do {
            let cipher=try Vault(secret,header:vault.header)
            guard cipher.key==vault.key else {throw VaultError.invalid}
            failures=0;error="";return true
        }catch{
            failures+=1
            if failures>=4 {retry=Date().addingTimeInterval(min(30,Double(failures)*2))}
            self.error="Check your current key and try again.";return false
        }
    }
    func enter(_ secret:String,using mode:Method,old:String?=nil) {
        guard Date()>=retry else {error="Please wait a few seconds and try again.";return}
        do {
            if exists && old==nil {
                let bytes=try retryBytes ?? Data(contentsOf:url)
                let cipher=try Vault(secret,header:bytes)
                let book=try cipher.open(bytes)
                vault=cipher;library=book
            } else {
                if let old {
                    let bytes=try Data(contentsOf:url)
                    _=try Vault(old,header:bytes).open(bytes)
                } else {
                    guard !FileManager.default.fileExists(atPath:url.path) else {checkFile();return}
                }
                let cipher=try Vault(secret,method:mode)
                var initial=old == nil ? Library() : library
                if old==nil {initial.options.studio = .water}
                try cipher.write(initial,to:url)
                vault=cipher;exists=true;method=mode
                failures=0;error=""
                if old != nil {changing=false;return}
                library=initial
            }
            failures=0
            start()
            if retryBytes != nil {dirty=true;save()}
        } catch {
            failures+=1
            if failures>=4 { retry=Date().addingTimeInterval(min(30,Double(failures)*2)) }
            self.error=exists ? "Couldn’t open the vault. Check your current key and try again." : "Couldn’t create the vault. Check free space and permissions."
        }
    }
    func explore(){
        guard !exists else{return}
        demo=true;library = .sample();library.options.studio = .water;start()
    }
    func start(){
        error="";status="";now=Date();lastTick=now;lastInput=now
        revealing=prompting && !demo
        prompting=false
        unlocked=true;sidebar=library.options.sidebar
        route=home
        opened()
        if let id=pendingNotification {showReminder(id)}
        else if library.active.contains(where:{($0.reminder ?? .distantFuture)<=now}){go(.reminders)}
    }
    func opened(){
        guard unlocked else{return}
        if library.options.counting {library.usage[keyDay(Date()),default:Usage()].opens+=1}
        if memory==nil, let id=library.pick(Date(),automatic:true) { showMemory(id) }
    }
    func showMemory(_ id:UUID){
        guard let i=index(id) else{return}
        memory=id;library.lastMemory=Date();library.pages[i].lastShown=Date()
    }
    func showReminder(_ id:UUID){
        if !unlocked {pendingNotification=id;return}
        pendingNotification=nil
        if library.active.contains(where:{$0.id==id}) {go(.page(id))}
    }
    func dragToken(_ page:UUID,_ block:UUID?=nil)->String{
        generation.uuidString + page.uuidString + (block?.uuidString ?? "")
    }
    func filePage(_ item:PrifeDrag,at destination:Route)->Bool {
        guard unlocked,let i=library.pages.firstIndex(where:{
            !$0.trashed && !$0.template && dragToken($0.id)==item.token
        }) else{return false}
        switch destination {
        case .folder(let id):
            guard library.folders.contains(where:{$0.id==id}) else{return false}
            library.pages[i].folder=id
        case .tag(let tag):
            guard !tag.isEmpty,library.active.contains(where:{$0.labels.contains(tag)}) else{return false}
            if !library.pages[i].labels.contains(tag){
                let current=library.pages[i].tags
                library.pages[i].tags=current.isEmpty ? tag:current+" "+tag
            }
        default:return false
        }
        return true
    }
    func reorder(_ item:PrifeDrag,in page:inout Page,onto target:UUID)->Bool {
        guard unlocked,let from=page.blocks.firstIndex(where:{dragToken(page.id,$0.id)==item.token}),
              let to=page.blocks.firstIndex(where:{$0.id==target}),from != to else{return false}
        let source=page.blocks.remove(at:from)
        page.blocks.insert(source,at:to)
        return true
    }
    // A delayed timer must not let the very next keystroke revive an expired session.
    @discardableResult func input(at instant:Date=Date())->Bool {
        if expired(at:instant) {lock();return false}
        lastInput=instant
        return true
    }
    private func expired(at instant:Date)->Bool {
        let idle=instant.timeIntervalSince(lastInput)
        return unlocked ? idle>=Double(library.idle*60):prompting && idle>=60
    }
    func tick(at instant:Date=Date()){
        if expired(at:instant) {lock();return}
        guard unlocked else{return}
        let idle=instant.timeIntervalSince(lastInput)
        if instant.timeIntervalSince(lastTick)>=5 {
            let elapsed=Int(instant.timeIntervalSince(lastTick))
            if library.options.counting && idle<60 && NSApp?.isActive == true {
                usageOnly=true
                library.usage[keyDay(instant),default:Usage()].seconds+=min(5,elapsed)
                usageOnly=false
            }
            lastTick=instant
            if !Calendar.current.isDate(instant,equalTo:now,toGranularity:.minute) {
                now=instant
                if memory==nil, let id=library.pick(now,automatic:true) {showMemory(id)}
            }
        }
    }
    func queueSave(){
        guard unlocked,!demo else{return}
        dirty=true
        if usageOnly {return}
        saving?.cancel()
        let work=DispatchWorkItem{ [weak self] in self?.save() }
        saving=work
        DispatchQueue.main.asyncAfter(deadline:.now()+0.35,execute:work)
    }
    @discardableResult func save()->Bool{
        saving?.cancel()
        if !unlocked,let retryBytes {
            do {try retryBytes.write(to:url,options:.atomic);self.retryBytes=nil;return true}
            catch {self.error="Unsaved edits in memory. Free disk space, unlock and save before quitting.";return false}
        }
        guard dirty,let vault else{return true}
        do {try vault.write(library,to:url);dirty=false;retryBytes=nil;if status.hasPrefix("Save failed"){status=""};return true}
        catch {status="Save failed. Check disk space and press ⌘S to retry.";return false}
    }
    func lock(){
        concealPrompt()
        revealing=false
        guard unlocked else{return}
        NSApp?.keyWindow?.makeFirstResponder(nil)
        if !save() {
            guard let vault,let sealed=try? vault.seal(library) else{return}
            retryBytes=sealed;dirty=false
        }
        unlocked=false;designing=false;vault=nil;library=Library();route = .today
        demo=false;command=false;query="";history=[];forwardPath=[];folderSearch.removeAll();memory=nil;making=false;naming=nil;removingFolder=nil;lastTrash=[];importReport="";reviewing=false;jumpTo=nil;jumpRange=nil;changing=false
        generation=UUID();selectedDay=Date();status="";error=retryBytes==nil ? "":"Unsaved edits in memory. Free disk space and unlock to retry.";checkFile()
    }
    func backup(){
        guard !demo,save(),let data=try? Data(contentsOf:url) else{return}
        let panel=NSSavePanel();panel.nameFieldStringValue="Prife-"+keyDay(Date())+".prife"
        if panel.runModal() == .OK,let dest=panel.url,dest != url {
            do {try data.write(to:dest,options:.atomic)} catch {status="Couldn’t save this backup."}
        }
    }
    func index(_ id:UUID)->Int? {library.pages.firstIndex{$0.id==id}}
    var home:Route {
        if let id=library.home,library.active.contains(where:{$0.id==id}){return .page(id)}
        if let id=library.home,library.folders.contains(where:{$0.id==id}) {return .folder(id)}
        return .today
    }
    func go(_ r:Route) {
        if r != route {
            history.append(route)
            if history.count>150{history.removeFirst()}
            forwardPath.removeAll()
            route=r
        }
        if case .folder(let id)=r{revealFolder(library.folders.first(where:{$0.id==id})?.parent)}
        if r == .search {query=""}
    }
    func back(){
        if let previous=history.popLast() {forwardPath.append(route);route=previous}
        else if route != home {route=home}
    }
    func forward(){
        if let next=forwardPath.popLast(){history.append(route);route=next}
    }
    func up(){
        switch route{
        case .folder(let id):go(library.folders.first(where:{$0.id==id})?.parent.map(Route.folder) ?? .all)
        case .page:go(currentFolder.map(Route.folder) ?? .all)
        default:break
        }
    }
    func add(_ page:Page,inherit:Bool=true){
        var p=page
        if inherit,let id=currentFolder {p.folder=id}
        if inherit,case .tag(let tag)=route,!p.labels.contains(tag) {p.tags=p.tags.isEmpty ? tag:p.tags+" "+tag}
        library.pages.insert(p,at:0);making=false;go(.page(p.id))
        if let date=p.reminder {notify(p.id,date)}
    }
    func daily(_ day:Date) {
        if let p=library.active.first(where:{$0.day==keyDay(day)}) {go(.page(p.id));return}
        var p=Recipe.journal.make()
        if let custom=library.pages.first(where:{$0.template && !$0.trashed && $0.id==library.options.journalTemplate}) {
            p=custom;p.id=UUID();p.template=false;p.edited=Date()
        }
        p.day=keyDay(day);p.title=day.formatted(date:.long,time:.omitted)
        p.created=day;add(p)
    }
    func copy(_ page:Page,template:Bool=false) {
        var p=page
        p.id=UUID();p.pinned=false;p.day=nil;p.reminder=nil;p.lastShown=nil;p.remember=false
        p.created=Date();p.edited=p.created;p.template=template
        if template {library.pages.append(p);go(.templates)}
        else {if !page.template {p.title=page.name+" copy"};add(p,inherit:page.template)}
    }
    func trash(_ id:UUID){
        guard let i=index(id) else{return}
        lastTrash=[id]
        library.pages[i].trashed=true
        if library.home==id {library.home=nil}
        if memory==id {memory=nil}
        notify(id,nil)
        history.removeAll{$0 == .page(id)}
        forwardPath.removeAll{$0 == .page(id)}
        if route == .page(id){route=history.popLast() ?? home}
    }
    func notify(_ id:UUID,_ date:Date?){
        guard !demo,Bundle.main.bundleIdentifier != nil else{return}
        let center=UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers:[id.uuidString])
        center.removeDeliveredNotifications(withIdentifiers:[id.uuidString])
        guard let date,date>Date() else{return}
        Task {
            do {
                guard try await center.requestAuthorization(options:[.alert]) else {
                    status="Reminders will appear in Prife. Mac notifications are off.";return
                }
                if unlocked && !library.active.contains(where:{$0.id==id && $0.reminder==date}) {return}
                let content=UNMutableNotificationContent()
                content.title="Prife";content.body="A private reminder is ready."
                let trigger=UNCalendarNotificationTrigger(dateMatching:Calendar.current.dateComponents([.year,.month,.day,.hour,.minute,.second],from:date),repeats:false)
                try await center.add(UNNotificationRequest(identifier:id.uuidString,content:content,trigger:trigger))
            } catch {status="Mac alert unavailable. Your reminder is saved in Prife."}
        }
    }
}
