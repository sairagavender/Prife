import Foundation
@main struct Tests {
    static func main() throws {
        let now=Date()
        var live=Library.sample()
        for recipe in Recipe.allCases {live.pages.append(recipe.make())}
        let privateName="PrivateTest1224_NAME_321"
        let secret="This is a disposable test 567"
        let blob=Data("This is private image data 4562391".utf8)
        var b=Block(.canvas)
        b.photos=[Photo(data:blob)]
        b.marks=[Mark(points:[CGPoint(x:0.4,y:0.7)],color:1,width:5)]
        live.pages[0].title=privateName
        live.pages[0].blocks.append(b)
        live.pages[0].reminder=Calendar.current.date(byAdding:.year,value:5,to:now)
        live.options.appearance=4
        live.options.widgets=[.habits,.activity,.recent,.prompt]
        live.options.nav=[.templates,.random]
        live.options.prompts=["Private prompt " + privateName]
        live.pages[0].blocks[0].entries=[Record(date:now,value:76.2,note:"Milestone")]
        live.pages[0].cover=blob
        let v=try Vault(secret,method:.password)
        let data=try v.seal(live)
        let data2=try v.seal(live)
        precondition(data != data2)
        for needle in [blob,Data(secret.utf8),Data(privateName.utf8),Data("A morning by the lake".utf8)] {precondition(data.range(of:needle)==nil)}
        let bad=try Vault("incorrect key",header:data)
        precondition((try? bad.open(data))==nil)
        var tampered=data
        tampered[tampered.count/2] ^= 1
        precondition((try? v.open(tampered))==nil)
        precondition((try? v.open(data.dropLast()))==nil)
        let location=URL(fileURLWithPath:".build/test-"+UUID().uuidString+".prife")
        try v.write(live,to:location)
        defer{try? FileManager.default.removeItem(at:location)}
        let disk=try Data(contentsOf:location)
        let book=try Vault(secret,header:disk).open(disk)
        precondition(book.options==live.options && book.pages[0].cover==blob)
        precondition(book.pages[0].blocks[0].entries?.first?.value==76.2)
        print("PASS all \(Recipe.allCases.count) templates, preferences, reordered widgets, records, cover data")
        precondition(book.pages.count==live.pages.count && book.pages[0].title==privateName)
        precondition(book.pages[0].blocks.last?.photos.first?.data==blob && book.pages[0].reminder==live.pages[0].reminder)
        for (m,s) in [(Method.pin,"1248375930"),(.pattern,"AGPHKJLBOM")] {
            let d=try Vault(s,method:m).seal(live)
            let decoded=try Vault(s,header:d).open(d)
            precondition(decoded.pages[0].title==privateName)
        }
        print("PASS vault round trips, credentials, images, future date, fresh nonces, wrong key, corrupted and truncated data")
        var plan=Plan()
        plan.split(0,at:670);plan.adjust(1,to:720)
        precondition(plan.end(0)==720 && plan.periods[1].start==720)
        for _ in 0..<3000 {
            let i=Int.random(in:plan.periods.indices)
            switch Int.random(in:0...2) {
            case 0:plan.split(i)
            case 1:plan.merge(i)
            default:plan.adjust(i,to:Int.random(in:-100...1600))
            }
            precondition(plan.periods.first?.start==0 && plan.end(plan.periods.count-1)==1440)
            for j in plan.periods.indices {precondition(plan.end(j)-plan.periods[j].start>=5)}
        }
        precondition(parseTime("09:45")==585 && parseTime("23:60")==nil && parseTime("24:01")==nil)
        print("PASS 3,000 randomized schedule edits kept one continuous 24-hour day")
        var l=Library.sample()
        let id=l.pick(now,automatic:true)!
        let i=l.pages.firstIndex{$0.id==id}!
        l.pages[i].reminder=days(365)
        precondition(l.pick(now,automatic:false)==nil)
        l.pages[i].reminder=nil;l.pages[i].lastShown=now
        precondition(l.pick(now,automatic:true)==nil)
        let slow=l.interval(now)
        l.usage[keyDay(now)]=Usage(opens:15,seconds:10000)
        precondition(l.interval(now)<slow && l.interval(now)>=86400)
        l.pages[i].lastShown=nil;l.lastMemory=now
        precondition(l.pick(now,automatic:true)==nil)
        l.options.cadence = -1
        precondition(l.pick(days(365),automatic:true)==nil)
        print("PASS opt-in, cooldown, future exclusion and activity-based frequency")
    }
}
