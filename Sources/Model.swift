import Foundation
import CoreGraphics

func keyDay(_ date: Date) -> String {
    let d = Calendar.current.dateComponents([.year,.month,.day], from: date)
    return String(format:"%04d-%02d-%02d",d.year!,d.month!,d.day!)
}
func days(_ n: Int, _ from: Date = Date()) -> Date {
    Calendar.current.date(byAdding:.day,value:n,to:from) ?? from
}
func clockText(_ t: Int) -> String { String(format:"%02d:%02d", t / 60, t % 60) }
func parseTime(_ s: String) -> Int? {
    let p=s.split(separator:":",omittingEmptySubsequences:false)
    guard p.count==2, let h=Int(p[0]), let m=Int(p[1]), (0..<60).contains(m), (0...24).contains(h), h*60+m<=1440 else {return nil}
    return h*60+m
}

struct Period: Codable, Identifiable {
    var id=UUID()
    var start:Int
    var name:String
    var color:Int
}
struct Plan: Codable {
    var periods=[Period(start:0,name:"",color:0)]
    func end(_ i:Int)->Int { i+1 < periods.count ? periods[i+1].start : 1440 }
    mutating func split(_ i:Int, at t:Int?=nil) {
        guard periods.indices.contains(i), end(i)-periods[i].start>=10 else { return }
        let lo=periods[i].start
        let middle=t ?? ((lo+end(i))/10*5)
        periods.insert(Period(start:max(lo+5,min(end(i)-5,middle)),name:"",color:(periods[i].color+1)%6),at:i+1)
    }
    mutating func adjust(_ i:Int, to value:Int) {
        guard i>0, periods.indices.contains(i) else {return}
        periods[i].start=min(end(i)-5,max(periods[i-1].start+5,value))
    }
    mutating func merge(_ i:Int) {
        guard periods.count>1,periods.indices.contains(i) else{return}
        periods.remove(at:i)
        periods[0].start=0
    }
}
struct Item: Codable,Identifiable {
    var id=UUID()
    var text=""
    var state=0
}
struct Mark:Codable,Identifiable {
    var id=UUID()
    var points:[CGPoint]
    var color:Int
    var width:Double
}
struct Photo:Codable,Identifiable {
    var id=UUID()
    var data:Data
    var x=0.5, y=0.5, size=0.45
}
enum Kind:String,Codable,CaseIterable,Identifiable {
    case metric="Measurement",ledger="Ledger",decision="Decision matrix",counter="Counter",pick="Choice jar",rating="Rating",bookmark="Bookmark",palette="Color swatches",timeline="Timeline",reflection="Writing prompts",markdown="Markdown",routine="Daily routine"
    case sticky="Sticky note",banner="Display text",sticker="Sticker",print="Photo print"
    case text="Writing", heading="Heading",quote="Quote",list="Checklist",schedule="Timetable",grid="Table",canvas="Sketch & photos",goal="Progress",habit="Habit",mood="Mood",board="Kanban",countdown="Countdown",timer="Focus timer",card="Flashcard",code="Code",link="Page link",file="File",line="Divider"
    var id:String { rawValue }
    var icon:String {
        switch self {
        case .sticky:return "note"
        case .banner:return "textformat.size"
        case .sticker:return "face.smiling"
        case .print:return "photo"
        case .metric:return "chart.xyaxis.line"
        case .ledger:return "banknote"
        case .decision:return "scale.3d"
        case .counter:return "plusminus"
        case .pick:return "dice"
        case .rating:return "star"
        case .bookmark:return "bookmark"
        case .palette:return "paintpalette"
        case .timeline:return "list.bullet.below.rectangle"
        case .reflection:return "lightbulb"
        case .markdown:return "textformat"
        case .routine:return "sunrise"
        case .text:return "text.alignleft"
        case .heading:return "textformat.size.larger"
        case .quote:return "text.quote"
        case .list:return "checklist"
        case .schedule:return "clock"
        case .grid:return "tablecells"
        case .canvas:return "scribble.variable"
        case .goal:return "target"
        case .habit:return "repeat"
        case .mood:return "face.smiling"
        case .board:return "rectangle.split.3x1"
        case .countdown:return "calendar"
        case .timer:return "timer"
        case .card:return "rectangle.on.rectangle"
        case .code:return "chevron.left.forwardslash.chevron.right"
        case .link:return "link"
        case .file:return "paperclip"
        case .line:return "minus"
        }
    }
}
struct Block:Codable,Identifiable {
    var id=UUID()
    var kind:Kind
    var decorArt:String?
    var decorBlur:Double?
    var text="",detail=""
    var data:Data?
    var items=[Item]()
    var plan=Plan()
    var cells=[[String]]()
    var current=0.0, target=100.0
    var marks=[Mark]()
    var photos=[Photo]()
    var logs=[String:Int]()
    var date=Date()
    var reference:UUID?
    var entries:[Record]?
    var daily:[String:[UUID]]?
    var sumColumn:Int?
    init(_ kind:Kind,_ value:String="") {
        self.kind=kind
        text=value
        switch kind {
        case .sticker:detail="heart.fill";target=60
        case .banner:target=36
        case .sticky:current=6
        case .routine,.list,.board: items=[Item()]
        case .decision: cells=[["Option","Benefit","Effort","Cost"],["","0","0","0"],["","0","0","0"]]
        case .pick:items=[Item(),Item()]
        case .palette:items=[Item(text:"204C40"),Item(text:"F0DDC2"),Item(text:"DD643A")]
        case .rating:target=5
        case .counter:target=1
        case .grid:cells=[["Name","Details","Amount"],["","",""],["","",""]]
        case .schedule:
            plan.periods=[0,420,540,720,780,1020,1320].enumerated().map { Period(start:$1,name:"",color:$0%6) }
        case .timer:target=25
        default:break
        }
    }
    var strings:[String] {
        let content=[text,detail]+items.map{$0.text}+cells.flatMap{$0}
        return content+plan.periods.map{$0.name}+(entries ?? []).map{$0.note}
    }
}
struct Folder:Codable,Identifiable {
    var id=UUID()
    var name:String
    var icon:String?
    var remember=false
    var parent:UUID?
    var collapsed:Bool?
    var favorite:Bool?
    var order:Int?
    var defaultPage:Recipe?
    var tint:Int?
    var caption:String?
}
struct Page:Codable,Identifiable {
    var id=UUID()
    var title=""
    var icon="doc.text"
    var folder:UUID?
    var tags=""
    var blocks=[Block(.text)]
    var created=Date(),edited=Date()
    var reminder:Date?
    var remember=false,pinned=false,trashed=false,template=false
    var lastShown:Date?
    var layout:Board?
    var coverPainting:String?
    var coverBlur:Double?
    var coverHeight:Double?
    var coverFocus:Double?
    var cover:Data?
    var coverShade:Int?
    var wide:Bool?
    var day:String?
    var fileKind:String?
    var name:String { title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? "Untitled" : title }
    var labels:[String] { tags.split(whereSeparator:{$0==" " || $0=="," || $0=="#"}).map{String($0).lowercased()} }
    var snippet:String { String((blocks.flatMap{$0.strings}.first{!$0.isEmpty} ?? "").prefix(120)) }
    func matches(_ q:String)->Bool {
        q.isEmpty || ([name,tags]+blocks.flatMap{$0.strings}).contains{$0.localizedCaseInsensitiveContains(q)}
    }
}
struct Usage:Codable {
    var opens=0, seconds=0
}
struct Library:Codable {
    var blueprints:[Blueprint]?
    var dashboard:Page?
    var personal:Options?
    var pages=[Page]()
    var folders=[Folder]()
    var home:UUID?
    var idle=5
    var lockAway=false
    var usage=[String:Usage]()
    var lastMemory:Date?
    var active:[Page] { pages.filter{!$0.trashed && !$0.template}.sorted{$0.edited>$1.edited} }
    func eligible(_ p:Page)->Bool { p.remember || folders.contains{$0.id==p.folder && $0.remember} }
    func week(_ now:Date)->Usage {
        (0..<7).compactMap{usage[keyDay(days(-$0,now))]}.reduce(Usage()) { Usage(opens:$0.opens+$1.opens,seconds:$0.seconds+$1.seconds) }
    }
    func interval(_ now:Date)->TimeInterval {
        if options.cadence>0 {return Double(options.cadence)*86400}
        let w=week(now)
        let activity=Double(w.opens)/7 + Double(w.seconds)/4200
        return 86400 * max(1, min(5, 5 / (1+activity)))
    }
    func pick(_ now:Date, automatic:Bool, random:Double=Double.random(in:0..<1))->UUID? {
        if automatic && options.cadence == -1 {return nil}
        if automatic, let lastMemory, now.timeIntervalSince(lastMemory)<interval(now) {return nil}
        var weights=[(UUID,Double)]()
        for p in active where eligible(p) {
            if let due=p.reminder,due>now {continue}
            let age=now.timeIntervalSince(p.edited)/86400
            let rest=now.timeIntervalSince(p.lastShown ?? p.created)/86400
            if automatic && (age<1 || rest<7 && p.lastShown != nil) {continue}
            let weight=(1+log1p(max(0,age)))*min(1,max(0.01,rest/30))
            weights.append((p.id,weight))
        }
        var ticket=weights.reduce(0){$0+$1.1}*random
        for (id,weight) in weights { ticket-=weight; if ticket<=0 {return id} }
        return weights.last?.0
    }
}
enum Recipe:String,CaseIterable,Identifiable {
    case note="Blank page",journal="Journal",schedule="Timetable",sketch="Sketchbook",tasks="To-do list",goal="Goal",habit="Habit tracker",photos="Photo diary",table="Table",project="Project",letter="Future letter",food="Recipe",budget="Budget",study="Study session",trip="Trip planner",week="Weekly review",books="Reading log",dream="Dream log",metrics="Measurements",money="Cash flow",choice="Make a decision",ideas="Idea jar",routine="Morning routine",design="Design board",life="Life timeline",review="Review"
    var id:String{rawValue}
    var icon:String {
        ["doc.text","book.closed","clock","pencil.tip","checklist","target","repeat","camera","tablecells","rectangle.split.3x1","envelope","fork.knife","wallet.bifold","graduationcap","airplane","calendar","books.vertical","moon.stars","chart.xyaxis.line","banknote","scale.3d","dice","sunrise","paintpalette","list.bullet.below.rectangle","star"][Self.allCases.firstIndex(of:self)!]
    }
    func make()->Page {
        var p=Page(title:self == .note ? "" : rawValue,icon:icon)
        func grid(_ names:[String])->Block {
            var b=Block(.grid)
            b.cells=[names]+Array(repeating:Array(repeating:"",count:names.count),count:3)
            return b
        }
        switch self {
        case .metrics:p.blocks=[Block(.metric),Block(.text)]
        case .money:p.blocks=[Block(.ledger),Block(.goal,"Savings")]
        case .choice:p.blocks=[Block(.decision),Block(.heading,"What matters most?"),Block(.text)]
        case .ideas:p.blocks=[Block(.pick),Block(.text)]
        case .routine:p.blocks=[Block(.routine),Block(.reflection)]
        case .design:p.blocks=[Block(.palette),Block(.canvas),Block(.bookmark)]
        case .life:p.blocks=[Block(.timeline)]
        case .review:p.blocks=[Block(.rating),Block(.text),Block(.bookmark)]
        case .note:break
        case .journal:p.title=Date().formatted(date:.long,time:.omitted);p.blocks=[Block(.mood),Block(.text)]
        case .schedule:p.blocks=[Block(.schedule)]
        case .sketch:p.blocks=[Block(.canvas)]
        case .tasks:p.blocks=[Block(.list)]
        case .goal:p.blocks=[Block(.goal),Block(.heading,"Milestones"),Block(.list),Block(.text)]
        case .habit:p.blocks=[Block(.habit)]
        case .photos:p.blocks=[Block(.canvas),Block(.text)]
        case .table:p.blocks=[Block(.grid)]
        case .project:p.blocks=[Block(.text),Block(.board),Block(.goal),Block(.file)]
        case .letter:p.reminder=Calendar.current.date(byAdding:.year,value:5,to:Date());p.blocks=[Block(.text,"Dear future me,\n\n")]
        case .food:p.blocks=[Block(.heading,"Ingredients"),Block(.list),Block(.heading,"Method"),Block(.text),Block(.canvas)]
        case .budget:p.blocks=[grid(["Item","Category","Cost"]),Block(.goal,"Savings")]
        case .study:p.blocks=[Block(.timer),Block(.text),Block(.card)]
        case .trip:p.blocks=[Block(.countdown,"Departure"),grid(["Day","Place","Plans"]),Block(.heading,"Packing"),Block(.list)]
        case .week:p.blocks=["What worked?","What felt difficult?","One change for next week"].flatMap{[Block(.heading,$0),Block(.text)]}
        case .books:p.blocks=[grid(["Title","Author","Rating"]),Block(.quote)]
        case .dream:p.blocks=[Block(.text),Block(.canvas),Block(.mood)]
        }
        return p
    }
}
extension Library {
    static func sample()->Library {
        let a=Folder(name:"Journal",remember:true), b=Folder(name:"Projects"), c=Folder(name:"Everyday")
        var plan=Recipe.schedule.make()
        plan.title="My weekday";plan.folder=c.id;plan.pinned=true
        for (i,s) in ["Sleep","Breakfast & a walk","Deep work","Lunch","Studio time","Dinner & reading","Wind down"].enumerated() {
            plan.blocks[0].plan.periods[i].name=s
        }
        var journal=Recipe.journal.make()
        journal.title="A morning by the lake";journal.tags="weekend outdoors";journal.folder=a.id
        journal.blocks[1].text="I brought a book and never opened it. I spent the whole morning watching the little orange boat drift across the water."
        journal.created=days(-12);journal.edited=journal.created
        journal.blocks[0].logs[keyDay(Date())]=4
        var goal=Recipe.goal.make()
        goal.title="A year in sketches";goal.folder=b.id;goal.pinned=true
        goal.blocks[0].text="Sketches";goal.blocks[0].current=36
        goal.blocks[2].items=[Item(text:"Pick a sketchbook",state:1),Item(text:"Draw the view from the train"),Item(text:"Try charcoal")]
        var book=Recipe.books.make()
        book.folder=c.id;book.blocks[0].cells[1]=["The Waves","Virginia Woolf","4/5"]
        var habit=Recipe.habit.make()
        habit.title="Daily rituals";habit.folder=c.id;habit.blocks[0].text="Read for twenty minutes"
        for n in [1,2,4,5,6,9] {habit.blocks[0].logs[keyDay(days(-n))]=1}
        return Library(pages:[habit,book,goal,journal,plan],folders:[a,b,c])
    }
}
