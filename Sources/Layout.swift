import Foundation

/// Horizontal units are proportional to the window. Vertical units stay readable as it narrows.
struct Tile:Codable,Identifiable,Equatable {
    static let columns=24
    var id=UUID()
    var widget:Widget?
    var mirror:Mirror?
    var icon:String?
    var x=0,y=0,w=12,h=8
    var tint=0
    var label=""
    var locked=false
    var hidden=false
    var plain=false
    var bottom:Int {y+h}
    var right:Int {x+w}
    func intersects(_ b:Tile)->Bool {
        !hidden && !b.hidden && x<b.right && right>b.x && y<b.bottom && bottom>b.y
    }
    mutating func clamp(){
        w=min(24,max(5,w));h=min(55,max(4,h))
        x=min(24-w,max(0,x));y=max(0,y)
    }
    static func widgetTile(_ w:Widget)->Tile {
        let size:(Int,Int)
        switch w {
        case .capture,.schedule:size=(14,5)
        case .shortcuts:size=(10,5)
        case .goals,.prompt,.habits,.events:size=(10,7)
        case .clock:size=(8,5)
        case .painting:size=(8,10)
        case .activity:size=(14,14)
        case .calendar:size=(10,10)
        case .daily:size=(8,5)
        default:size=(14,11)
        }
        return Tile(widget:w,w:size.0,h:size.1)
    }
    static func blockTile(_ b:Block)->Tile {
        let size:(Int,Int)
        switch b.kind {
        case .sticky:size=(9,7)
        case .print:size=(9,13)
        case .banner:size=(15,6)
        case .sticker:size=(7,7)
        case .board,.schedule,.decision:size=(24,16)
        case .grid,.canvas,.ledger,.metric,.timeline:size=(16,13)
        case .line,.heading,.quote,.link,.counter,.timer,.file,.bookmark:size=(12,5)
        case .mood,.goal,.habit,.rating,.countdown:size=(14,8)
        default:size=(12,9)
        }
        return Tile(id:b.id,w:size.0,h:size.1)
    }
}
struct Board:Codable,Equatable {
    var wallpaper:Backdrop?
    var active=true
    var tiles=[Tile]()
    var paper=1
    var gap=12
    var overlap=false
    var step=1
    var bottom:Int {tiles.filter{!$0.hidden}.map{$0.bottom}.max() ?? 0}
    var visible:[Tile]{tiles.filter{!$0.hidden}}
    init(widgets:[Widget]=[],blocks:[Block]=[]){
        for w in widgets {append(.widgetTile(w))}
        sync(blocks)
    }
    mutating func sync(_ blocks:[Block]) {
        let ids=Set(blocks.map{$0.id})
        tiles.removeAll{$0.widget==nil && $0.mirror==nil && !ids.contains($0.id)}
        for b in blocks where !tiles.contains(where:{$0.id==b.id}) {append(.blockTile(b))}
    }
    mutating func append(_ input:Tile){
        var t=input
        t.clamp()
        let ys=Set(visible.map{$0.bottom}+[0]).sorted()
        for row in ys {
            t.y=row
            for col in 0...(24-t.w) {
                t.x=col
                if !tiles.contains(where:{t.intersects($0)}) {tiles.append(t);return}
            }
        }
    }
    /// Settle other tiles below the edited one. A locked tile is always an obstacle.
    mutating func place(_ input:Tile) {
        guard let i=tiles.firstIndex(where:{$0.id==input.id}),!tiles[i].locked else{return}
        var t=input;t.clamp()
        if overlap {tiles[i]=t;return}
        if tiles.contains(where:{$0.id != t.id && $0.locked && $0.intersects(t)}) {return}
        tiles[i]=t
        var fixed=tiles.filter{$0.locked || $0.id==t.id}
        let others=tiles.indices.filter{!tiles[$0].locked && $0 != i && !tiles[$0].hidden}.sorted{tiles[$0].y<tiles[$1].y}
        for j in others {
            var item=tiles[j]
            while let stop=fixed.filter({$0.intersects(item)}).map({$0.bottom}).max(){item.y=stop}
            tiles[j]=item;fixed.append(item)
        }
    }
    mutating func pack(_ columns:Int=0){
        let old=tiles
        tiles=old.filter{$0.locked || $0.hidden}
        for var item in old where !item.locked && !item.hidden {
            if columns>0 {item.w=24/columns}
            append(item)
        }
    }
    mutating func unhide(_ id:UUID){
        guard let i=tiles.firstIndex(where:{$0.id==id}) else{return}
        var item=tiles.remove(at:i);item.hidden=false;append(item)
    }
}

struct Mirror:Codable,Equatable {
    var page:UUID
    var block:UUID
}

struct Blueprint:Codable,Identifiable,Equatable {
    struct Slot:Codable,Equatable {
        var tile:Tile
        var kind:Kind?
        init(_ widget:Widget,_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ tint:Int=0){
            tile=Tile(widget:widget,x:x,y:y,w:w,h:h,tint:tint)
        }
        init(block:Kind,_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ tint:Int=0){
            kind=block;tile=Tile(x:x,y:y,w:w,h:h,tint:tint)
        }
        init(_ t:Tile,kind:Kind?){
            self.kind=kind
            tile=t;tile.mirror=nil;tile.id=UUID()
        }
    }
    var id=UUID()
    var name:String
    var slots:[Slot]
    var gap=12
    var paper=1
    var overlap=false
    var step=1
    static let builtins:[Blueprint]=[
        Blueprint(name:"Morning",slots:[Slot(.clock,0,0,8,5,1),Slot(.capture,8,0,16,5),Slot(.tasks,0,5,14,10),Slot(.habits,14,5,10,10,5),Slot(.recent,0,15,24,9)]),
        Blueprint(name:"Writing room",slots:[Slot(block:.text,0,0,16,15),Slot(.prompt,16,0,8,9,6),Slot(.daily,16,9,8,6),Slot(block:.quote,0,15,24,5)],paper:3),
        Blueprint(name:"Art studio",slots:[Slot(block:.canvas,0,0,16,16),Slot(.painting,16,0,8,16),Slot(block:.palette,0,16,12,10),Slot(block:.text,12,16,12,10)],paper:0),
        Blueprint(name:"Deep work",slots:[Slot(block:.timer,0,0,15,5,2),Slot(.clock,15,0,9,5),Slot(block:.list,0,5,10,11),Slot(block:.text,10,5,14,11),Slot(.goals,0,16,24,7)],paper:2),
        Blueprint(name:"Week planner",slots:[Slot(.calendar,0,0,10,11),Slot(.schedule,10,0,14,5),Slot(.events,10,5,14,6),Slot(block:.schedule,0,11,24,24)]),
        Blueprint(name:"Reading nook",slots:[Slot(.painting,0,0,9,17),Slot(block:.quote,9,0,15,6,3),Slot(block:.text,9,6,15,11),Slot(block:.grid,0,17,24,10)],paper:0),
        Blueprint(name:"Reflection",slots:[Slot(block:.mood,0,0,15,5,4),Slot(.daily,15,0,9,5),Slot(block:.reflection,0,5,12,12),Slot(block:.text,12,5,12,12)],paper:3),
        Blueprint(name:"Activity",slots:[Slot(.activity,0,0,15,15),Slot(.habits,15,0,9,9),Slot(.goals,15,9,9,6),Slot(block:.metric,0,15,24,13)],paper:2)
    ]
    static func capture(name:String,page:Page,source:[Page])->Blueprint {
        let board=page.layout ?? Board()
        let slots=board.visible.compactMap{tile->Slot? in
            if tile.widget != nil{return Slot(tile,kind:nil)}
            if let m=tile.mirror {
                guard let kind=source.first(where:{$0.id==m.page})?.blocks.first(where:{$0.id==m.block})?.kind else{return nil}
                return Slot(tile,kind:kind)
            }
            guard let k=page.blocks.first(where:{$0.id==tile.id})?.kind else{return nil}
            return Slot(tile,kind:k)
        }
        return Blueprint(name:name,slots:slots,gap:board.gap,paper:board.paper,overlap:board.overlap,step:board.step)
    }
    /// Preserve all writing. Reuse existing cards of matching kinds and set the rest aside.
    func apply(to page:inout Page){
        var board=page.layout ?? Board(blocks:page.blocks)
        var pool=board.tiles.sorted{!$0.hidden && $1.hidden}
        var result=[Tile]()
        for slot in slots {
            var t=slot.tile
            if let kind=slot.kind {
                if let index=pool.firstIndex(where:{item in page.blocks.contains{$0.id==item.id && $0.kind==kind}}) {
                    t.id=pool.remove(at:index).id
                }else{
                    let fresh=Block(kind);t.id=fresh.id;page.blocks.append(fresh)
                }
            }else if let w=t.widget,let i=pool.firstIndex(where:{$0.widget==w}) {
                t.id=pool.remove(at:i).id
            }else {t.id=UUID()}
            result.append(t)
        }
        board.tiles=result+pool.map{old in var t=old;t.hidden=true;return t}
        board.active=true;board.paper=paper;board.gap=gap;board.overlap=overlap;board.step=step
        page.layout=board
    }
}
struct Backdrop:Codable,Equatable {
    var base:Int?
    var work:String?
    var photo:Data?
    var strength=0.32
    var blur:Double?
}
