import SwiftUI

extension AppChecks {
    @MainActor static func checkFolders(_ base:URL)throws {
        let file=base.appendingPathComponent(UUID().uuidString+".prife")
        let text=base.appendingPathComponent(UUID().uuidString+".md")
        defer{try? FileManager.default.removeItem(at:file);try? FileManager.default.removeItem(at:text)}
        let old=base.appendingPathComponent("before04/seed.prife")
        if FileManager.default.fileExists(atPath:old.path){
            let bytes=try Data(contentsOf:old)
            let book=try Vault("Test for older vaults only",header:bytes).open(bytes)
            precondition(book.folders.count==3 && book.orderedFolders.count==3 && book.active.count==5)
            print("PASS 0.3.1 vault reads with 3 original folders and 5 sample pages")
        }
        let s=Store(url:file),secret="Local test data for model checks"
        s.enter(secret,using:.password)
        precondition(s.name(NameRequest(),"  Library  ",icon:"book"))
        let root=s.library.folders[0].id
        precondition(!s.name(NameRequest(),"library",icon:"folder"))
        s.revise(root){$0.collapsed=true;$0.remember=true}
        precondition(s.name(NameRequest(parent:root),"Shelf",icon:"folder"))
        let shelf=s.library.folders[1].id
        precondition(s.library.tree(visibleOnly:true).count==2)
        s.newPage(.note,in:root)
        let note=s.library.pages[0].id
        precondition(s.library.eligible(s.library.pages[0]))
        precondition(s.name(NameRequest(parent:shelf,filing:[note]),"Quotes",icon:"folder"))
        let quotes=s.library.folders[2].id
        precondition(!s.library.eligible(s.library.pages[0]) && s.library.pages[0].folder==quotes)
        precondition(s.library.path(quotes)=="Library  ›  Shelf  ›  Quotes")
        precondition(!s.moveFolder(root,to:quotes) && !s.moveFolder(shelf,to:shelf))
        precondition(s.moveFolder(quotes,to:nil))
        let token=PrifeDrag(token:s.folderToken(quotes))
        precondition(s.drop(token,on:.folder(shelf)))
        s.revise(quotes){$0.order=2;$0.defaultPage = .journal;$0.favorite=true}
        for kind in FileKind.allCases {
            precondition(s.name(NameRequest(parent:quotes,file:kind),"New document",icon:""))
            let p=s.library.pages.first!
            precondition(p.folder==quotes && p.title.hasSuffix("."+kind.rawValue) && p.blocks.first?.kind==kind.block)
        }
        var csv=Block(.grid);csv.cells=[["a,b","he \"said\"","a\nb"]]
        precondition(String(data:FileKind.table.bytes(csv)!,encoding:.utf8)=="\"a,b\",\"he \"\"said\"\"\",\"a\nb\"")
        let source="Sample private import 🌲"
        try Data(source.utf8).write(to:text)
        precondition(s.importFiles([text],in:shelf))
        precondition(s.library.pages.first?.blocks.first?.data==Data(source.utf8))
        precondition(s.importFiles([text],in:shelf,editable:true))
        precondition(s.library.pages.first?.blocks.first?.text==source && s.library.pages.first?.blocks.first?.kind == .markdown)
        precondition(!s.importFiles([base,URL(string:"https://example.invalid")!],in:shelf))
        s.importReport=""
        s.library.home=quotes
        s.lock()
        let raw=try Data(contentsOf:file)
        precondition(raw.range(of:Data(source.utf8))==nil && raw.range(of:Data("Shelf".utf8))==nil)
        s.enter(secret,using:.password)
        precondition(s.route == .folder(quotes) && s.library.folders.last?.defaultPage == .journal)
        precondition(!s.drop(token,on:.folder(root)))
        s.removeFolder(s.library.folders[1])
        precondition(s.library.folders.last?.parent==root && s.library.pages.first?.folder==nil && s.library.active.count==7)
        s.trash(note);s.restorePage(note);precondition(s.library.active.count==7 && s.lastTrash.isEmpty)
        s.go(.page(note))
        s.add(Recipe.note.make())
        let sibling=s.library.pages.first!
        precondition(sibling.folder==quotes)
        s.up();precondition(s.route == .folder(quotes))
        s.back();precondition(s.route == .page(sibling.id))
        s.forward();precondition(s.route == .folder(quotes))
        s.tagPages([sibling.id,note],"Sky, sky, paintings")
        precondition(s.library.pages[s.index(note)!].labels==["sky","paintings"])
        s.folderSearch[quotes]=FolderSearch(query:"private",filter:1,nested:true)
        print("PASS folder inheritance, history navigation and multi-page tags")
        print("PASS nested folder creation, filing, cycle prevention, folder home, drag, removal, undo, 4 file kinds, CSV escaping, both import modes, encrypted persistence")
        try checkWriting(s,note,secret)
    }
    @MainActor static func checkWriting(_ s:Store,_ note:UUID,_ secret:String)throws {
        _=NSApplication.shared
        let v=PrivateText(frame:NSRect(x:0,y:0,width:600,height:200))
        v.isRichText=true;v.allowsUndo=true
        var b=Block(.text,"🌱 a b c d e f\nSecond line")
        v.load(b)
        for (i,mark) in Marker.allCases.enumerated(){
            v.setSelectedRange(NSRange(location:3+i*2,length:1));v.highlight(mark)
        }
        v.setSelectedRange(NSRange(location:3,length:3))
        v.trait(.boldFontMask);v.lineStyle(.strikethroughStyle)
        b.data=v.rtf(from:NSRange(location:0,length:v.string.utf16.count))
        s.library.pages[s.index(note)!].blocks=[b]
        s.extractNote(v.selected!,from:note)
        let copy=s.library.pages[0]
        precondition(copy.blocks.first?.text=="a b" && copy.blocks.last?.reference==note)
        s.lock();s.enter(secret,using:.password)
        precondition(s.folderSearch.isEmpty && s.forwardPath.isEmpty)
        let page=s.library.pages[s.index(note)!]
        let clips=Excerpt.collect([page])
        print("Recovered highlight colors",clips.map{$0.marker.name})
        precondition(clips.map{$0.marker}==Marker.allCases)
        v.load(page.blocks[0]);v.setSelectedRange(NSRange(location:3,length:1))
        precondition(v.current[.strikethroughStyle] != nil)
        v.highlight(nil);precondition(v.current[.backgroundColor]==nil)
        v.string="Apple\nOrange"
        v.setSelectedRange(NSRange(location:0,length:v.string.utf16.count))
        v.list("1.");precondition(v.string=="1. Apple\n2. Orange")
        v.setSelectedRange(NSRange(location:v.string.utf16.count,length:0))
        v.insertNewline(nil);precondition(v.string.hasSuffix("3. "))
        v.insertNewline(nil);precondition(v.string.hasSuffix("\n"))
        s.lock()
        print("PASS all six RTF highlight colors across vault lock, Unicode selection, rich formatting, linked extraction and list continuation")
    }
}
