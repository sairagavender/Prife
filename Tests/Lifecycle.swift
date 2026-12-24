import SwiftUI
@main struct Lifecycle {
    @MainActor static func main()throws{
        let url=URL(fileURLWithPath:".build/lifecycle-"+UUID().uuidString+".prife")
        defer{try? FileManager.default.removeItem(at:url)}
        let s=Store(url:url)
        let first="Temporary test passphrase 14"
        let second="280442182869"
        precondition(!s.exists && !s.unlocked)
        s.enter(first,using:.password)
        precondition(s.exists && s.unlocked)
        precondition(s.library.options.family == .water && s.library.idle==5)
        s.library.options.appearance=4
        s.library.options.studio = .forest
        s.library.options.banner.blur=8
        s.library.options.banner.painting="436535"
        s.library.options.nav=[.tasks,.media]
        s.add(Recipe.design.make())
        let home=s.library.pages[0].id
        s.library.home=home
        let began=s.now
        s.tick(at:began.addingTimeInterval(299.999))
        precondition(s.unlocked)
        s.tick(at:began.addingTimeInterval(300))
        precondition(!s.unlocked && !s.revealing && !s.prompting)
        s.requestKey()
        precondition(s.prompting)
        s.tick(at:Date().addingTimeInterval(61))
        precondition(!s.prompting && !s.unlocked)
        s.requestKey()
        s.lock()
        precondition(!s.prompting)
        s.requestKey()
        precondition(!s.unlocked && s.library.pages.isEmpty && s.library.options.appearance==0)
        s.enter("Incorrect credential",using:.password)
        precondition(!s.unlocked && s.prompting && !s.revealing)
        s.enter(first,using:.password)
        precondition(s.unlocked && s.route == .page(home) && s.library.options.appearance==4)
        precondition(s.revealing && !s.prompting && s.library.options.family == .forest)
        precondition(s.library.options.banner.blur==8 && s.library.options.banner.painting=="436535")
        s.enter(second,using:.pin,old:first)
        s.lock()
        let reopened=Store(url:url)
        precondition(reopened.method == .pin)
        reopened.enter(first,using:.password)
        precondition(!reopened.unlocked)
        reopened.enter(second,using:.pin)
        precondition(reopened.unlocked && reopened.library.pages.count==1)
        reopened.trash(home)
        precondition(reopened.library.active.isEmpty && reopened.library.home==nil)
        let visit=reopened.now
        precondition(reopened.input(at:visit.addingTimeInterval(170)))
        reopened.tick(at:visit.addingTimeInterval(301))
        precondition(reopened.unlocked)
        precondition(!reopened.input(at:visit.addingTimeInterval(470)))
        precondition(!reopened.unlocked && !reopened.revealing && reopened.library.pages.isEmpty)
        print("PASS input restarts idle period and late keystroke cannot revive a stale session")
        reopened.lock()
        print("PASS lock at 300 seconds, hidden key form, failed and successful reveal, encrypted banner")
        print("PASS creation, unlock, lock clearing, preferences, launch page, changing key, restart, Trash")
    }
}
