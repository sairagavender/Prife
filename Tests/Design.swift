import Foundation
@main struct Design {
    static func main()throws{
        let key=Data(repeating:71,count:32).base64EncodedString()
        let entries:[Method:String]=[.password:"An ephemeral example only",.pin:"1245627328",.pattern:"ABCGFEIJKL",.words:"several independent temporary words for testing",.symbols:"VXTDAHGPNQSV",.emoji:"TSQXDHVIDOVQ",.colors:"ACEGGBJPIMCN",.paired:"523681:ABCGFEIJKL",.file:key,.combined:key+":secret words for testing"]
        precondition(Theme.presets.allSatisfy{$0.legible})
        var l=Library.sample()
        var p=Page(title:"Private desk",blocks:Kind.allCases.map{Block($0)})
        p.layout=Board(widgets:Widget.allCases,blocks:p.blocks)
        p.icon="character:🍒"
        var example=Page(title:"A test",blocks:[Block(.text,"Don't lose this text!"),Block(.goal,"Private goal")])
        example.layout=Board(blocks:example.blocks)
        let originalIDs=Set(example.blocks.map{$0.id})
        for layout in Blueprint.builtins {
            layout.apply(to:&example)
            precondition(originalIDs.isSubset(of:Set(example.blocks.map{$0.id})))
            precondition(example.blocks[0].text=="Don't lose this text!")
            precondition(Set(example.layout!.tiles.map{$0.id}).count==example.layout!.tiles.count)
            for t in example.layout!.visible{
                precondition(!example.layout!.visible.contains{$0.id != t.id && $0.intersects(t)})
            }
        }
        let linked=Mirror(page:example.id,block:example.blocks[0].id)
        example.layout?.append(Tile(mirror:linked))
        example.layout?.sync(example.blocks)
        precondition(example.layout?.tiles.last?.mirror==linked)
        let captured=Blueprint.capture(name:"Test",page:example,source:[example])
        let json=try JSONEncoder().encode(captured)
        precondition(json.range(of:Data("Don't lose this text!".utf8))==nil && json.range(of:Data(example.blocks[0].id.uuidString.utf8))==nil)
        var fresh=Page(blocks:[])
        captured.apply(to:&fresh)
        precondition(fresh.layout?.visible.count==captured.slots.count && fresh.blocks.allSatisfy{$0.text.isEmpty})
        l.blueprints=[captured]
        print("PASS 8 layout presets, retained hidden blocks, live references, content-free saved layouts")
        p.layout?.wallpaper=Backdrop(base:0xF5F5FA,work:nil,photo:Data("PRIVATE PHOTO DATA".utf8),strength:0.76)
        p.layout?.wallpaper?.blur=9
        p.coverPainting="Water";p.coverBlur=4;p.coverHeight=204;p.coverFocus=0.7
        let artIndex=p.blocks.firstIndex(where:{$0.kind == .banner})!
        p.blocks[artIndex].decorArt="Wood";p.blocks[artIndex].decorBlur=2
        l.dashboard=p
        l.options.custom=Theme("Example",0xF8F9FC,0xF2F3F4,0xFFFFFF,0x3D4586)
        l.options.saved=[l.options.custom!]
        l.options.iconMap=["Today":"leaf"]
        l.options.headingFamily="Georgia"
        precondition(l.options.family == .customize && !l.options.banner.visible)
        let legacy=try JSONDecoder().decode(StudioTheme.self,from:Data("\"Astra\"".utf8))
        precondition(legacy == .customize && legacy.title=="Customize" && legacy.id=="Astra")
        let original=l.options.theme
        for style in StudioTheme.allCases {
            l.options.studio=style
            precondition(l.options.theme.legible)
            precondition(l.options.banner.visible==style.painted)
            l.options.banner.painting=style.rawValue
        }
        precondition(l.options.theme==original)
        l.options.studio = .mono
        precondition(l.options.theme.ink==0 && l.options.theme.paper==0xFFFFFF)
        l.options.reversed=true
        precondition(l.options.theme.ink==0xFFFFFF && l.options.theme.paper==0)
        l.options.studio = .water
        precondition(l.options.banner.painting==StudioTheme.water.rawValue)
        print("PASS Astra fallback, theme contrast, inverse monochrome and per-theme banner storage")
        for m in Method.allCases {
            let secret=entries[m]!
            precondition(m.valid(secret) && !m.valid("ab"))
            let cipher=try Vault(secret,method:m)
            let bytes=try cipher.seal(l)
            precondition(bytes.range(of:Data("PRIVATE PHOTO DATA".utf8))==nil)
            let readMode=try Vault.method(bytes)
            precondition(readMode==m)
            let result=try Vault(secret,header:bytes).open(bytes)
            precondition(result.dashboard?.layout==p.layout && result.dashboard?.blocks.count==Kind.allCases.count)
            precondition(result.options==l.options)
            precondition(result.dashboard?.coverPainting=="Water" && result.dashboard?.coverBlur==4)
            precondition(result.dashboard?.coverHeight==204 && result.dashboard?.coverFocus==0.7)
            precondition(result.dashboard?.blocks[artIndex].decorArt=="Wood" && result.dashboard?.blocks[artIndex].decorBlur==2)
            let other=try Vault(secret+"!",header:bytes)
            precondition((try? other.open(bytes))==nil)
        }
        print("PASS all \(Method.allCases.count) unlock methods, custom themes, symbols, encrypted layout and wrong keys")
        var layout=Board(widgets:[.clock,.daily,.prompt,.painting,.capture,.habits,.schedule,.recent,.shortcuts])
        let fixed=layout.tiles[0]
        layout.tiles[0].locked=true
        for step in 0..<1600 {
            var t=layout.tiles.randomElement()!
            t.x=Int.random(in:-6...30);t.y=Int.random(in:-3...60)
            t.w=Int.random(in:0...27);t.h=Int.random(in:0...25)
            if step%31==0 {layout.pack(Int.random(in:0...3))}else{layout.place(t)}
            for tile in layout.tiles {
                precondition(tile.x>=0 && tile.y>=0 && tile.right<=24 && tile.w>=5 && tile.h>=4)
                precondition(!layout.tiles.contains{$0.id != tile.id && tile.intersects($0)})
            }
            precondition(layout.tiles[0].id==fixed.id && layout.tiles[0].x==fixed.x && layout.tiles[0].y==fixed.y)
        }
        var moved=layout.tiles[1];moved.x=0;moved.y=0
        layout.overlap=true;layout.place(moved)
        precondition(layout.tiles[1].intersects(fixed))
        layout.tiles[1].hidden=true
        layout.unhide(moved.id)
        precondition(layout.visible.count==9)
        print("PASS 1,600 randomized placement / resize / packing operations, locked positions, layering and hiding")
    }
}
