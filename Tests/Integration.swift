import SwiftUI

/// Integration checks use the app's models and input handlers with disposable data only.
@main struct AppChecks {
    @MainActor static func main()throws{
        let base=URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
        let root=base.appendingPathComponent(".build")
        try checkFolders(root)
        let url=root.appendingPathComponent("trial-"+UUID().uuidString+".prife")
        defer{try? FileManager.default.removeItem(at:url)}
        precondition(Painting.allCases.count==12)
        for art in Painting.allCases {
            precondition(art.thumbnail.size.width>100 && art.image.size.height>400)
            precondition(art.next != art)
        }
        print("PASS all 12 offline gallery thumbnails and full artwork")
        for family in StudioTheme.allCases {
            var options=Options()
            options.studio=family
            let icons=[family.mark]+Destination.allCases.map(family.symbol)+Recipe.allCases.map(family.shortcut)
            for icon in icons {
                precondition(NSImage(systemSymbolName:icon,accessibilityDescription:nil) != nil,"Unknown symbol "+icon)
            }
            options.iconMap=[Destination.today.id:"character:☕️"]
            precondition(options.navigationIcon(.today)=="character:☕️")
            let font=options.newTextFont(size:16)
            if family == .forest {precondition(font.familyName=="Baskerville")}
            options.writingFamily="Georgia"
            precondition(options.newTextFont(size:16).familyName=="Georgia")
        }
        precondition(NSFont(name:"Optima-Regular",size:14) != nil && NSFont(name:"Optima-Bold",size:14) != nil)
        print("PASS theme icons, fonts and personal overrides")
        let state=Store(url:url)
        guard let generated=WordBank.generate() else {fatalError("Missing passphrase dictionary")}
        precondition(Method.words.valid(generated) && generated.split(separator:" ").count==6)
        precondition(WordBank.words.count==7776 && Set(WordBank.words).count==7776)
        let combined=KeyInput(text:"Testing one two three",file:Data(repeating:170,count:32).base64EncodedString())
        precondition(Method.combined.valid(combined.value(for:.combined)))
        let pair=KeyInput(text:"425385",sequence:"FOKBGLIMJE")
        precondition(Method.paired.valid(pair.value(for:.paired)))
        state.enter(generated,using:.words)
        precondition(state.unlocked)
        state.arrange()
        precondition(state.boardActive && state.designing)
        state.arrange()
        precondition(state.boardActive && !state.designing)
        state.newBoard()
        precondition(state.boardActive && state.designing && state.library.pages[0].layout?.visible.count==0)
        let id=state.library.pages[0].id
        let token=state.dragToken(id)
        let folder=Folder(name:"Sample studio")
        state.library.folders.append(folder)
        let title="Scratch pad for document checks"
        let first=Block(.text,"This text stays inside the vault.")
        let secondBlock=Block(.sticky,"Second")
        let document=Page(title:title,blocks:[first,secondBlock])
        state.go(.folder(folder.id))
        state.add(document)
        let docIndex=state.index(document.id)!
        precondition(state.library.pages[docIndex].folder==folder.id)
        let pageToken=state.dragToken(document.id)
        let blockToken=state.dragToken(document.id,first.id)
        let pageDrag=PrifeDrag(token:pageToken),blockDrag=PrifeDrag(token:blockToken)
        let other=Folder(name:"Other studio")
        state.library.folders.append(other)
        state.library.pages[state.index(id)!].tags="design"
        precondition(!state.filePage(blockDrag,at:.folder(other.id)))
        precondition(!state.filePage(pageDrag,at:.folder(UUID())))
        precondition(state.filePage(pageDrag,at:.folder(other.id)))
        precondition(state.filePage(pageDrag,at:.tag("design")))
        precondition(state.filePage(pageDrag,at:.tag("design")))
        precondition(state.library.pages[docIndex].folder==other.id && state.library.pages[docIndex].labels==["design"])
        precondition(state.filePage(pageDrag,at:.folder(folder.id)))
        precondition(pageToken != token && blockToken != pageToken)
        precondition(!pageToken.contains(title) && !blockToken.contains(first.text))
        precondition(state.library.active.filter{state.dragToken($0.id)==pageToken}.map(\.id)==[document.id])
        precondition(!state.library.active.contains{state.dragToken($0.id)==blockToken})
        precondition(document.blocks.filter{state.dragToken(document.id,$0.id)==blockToken}.map(\.id)==[first.id])
        precondition(state.dragToken(id,first.id) != blockToken)
        let documentBinding=Binding<Page>(get:{state.library.pages[docIndex]},set:{state.library.pages[docIndex]=$0})
        let editor=Editor(s:state,page:documentBinding)
        var reordered=documentBinding.wrappedValue
        precondition(!state.reorder(pageDrag,in:&reordered,onto:secondBlock.id))
        precondition(!state.reorder(blockDrag,in:&reordered,onto:first.id))
        precondition(state.reorder(blockDrag,in:&reordered,onto:secondBlock.id))
        documentBinding.wrappedValue=reordered
        precondition(documentBinding.wrappedValue.blocks.map(\.id)==[secondBlock.id,first.id])
        editor.edit(first,-1)
        precondition(documentBinding.wrappedValue.blocks.map(\.id)==[first.id,secondBlock.id])
        editor.edit(first,1)
        state.go(.page(id))
        let boardIndex=state.index(id)!
        let assets=base.appendingPathComponent("Prife.app/Contents/Resources")
        guard let data=LocalPhoto.load(assets.appendingPathComponent("Vermeer.jpg")) else {fatalError("Photo import failed")}
        guard let second=LocalPhoto.load(assets.appendingPathComponent("Fragonard.jpg")) else {fatalError("Photo import failed")}
        precondition(LocalPhoto.load(assets.appendingPathComponent("Credits.rtf"))==nil)
        precondition(LocalPhoto.load(URL(string:"https://example.invalid/photo.jpg")!)==nil)
        guard let personalBanner=ThemePhoto.read(assets.appendingPathComponent("Water.jpg")),
              let wallpaper=ThemePhoto.read(assets.appendingPathComponent("Vermeer.jpg")) else{fatalError("Could not read a local theme photo")}
        precondition(personalBanner.covers(1640,328) && !personalBanner.covers(2880,1800))
        precondition(personalBanner.decode(limit:200)?.size.width==200)
        precondition(ThemePhoto.read(assets.appendingPathComponent("Credits.rtf"))==nil)
        precondition(ThemePhoto.read(URL(string:"https://example.invalid/photo.jpg")!)==nil)
        state.library.options.studio = .customize
        state.library.options.banner.photo=personalBanner
        state.library.options.banner.visible=true
        state.library.options.wallpaper=ThemeWallpaper(photo:wallpaper, strength:0.18, blur:8)
        state.library.options.studio = .forest
        precondition(state.library.options.banner.photo == nil)
        state.library.options.studio = .customize
        var page=state.library.pages[boardIndex]
        let block=LocalPhoto.printBlock(data)
        var tile=Tile.blockTile(block)
        tile.x=16;tile.y=6;tile.clamp()
        page.blocks.append(block);page.layout!.append(tile);page.layout!.place(tile)
        page.layout?.wallpaper=Backdrop(photo:second)
        state.library.pages[boardIndex]=page
        let boardBinding=Binding<Page>(get:{state.library.pages[boardIndex]},set:{state.library.pages[boardIndex]=$0})
        let view=BoardView(s:state,page:boardBinding,home:false)
        let moved=view.compute(tile,-5,2,false)
        let resized=view.compute(moved,3,4,true)
        precondition(moved.x==tile.x-5 && moved.y==tile.y+2)
        precondition(resized.w==tile.w+3 && resized.h==tile.h+4)
        precondition(view.compute(resized,100,0,true).right==24)
        state.library.pages[boardIndex].layout?.place(resized)
        state.library.home=id
        let link=Mirror(page:id,block:block.id)
        state.library.dashboard?.layout?.append(Tile(mirror:link))
        state.modify(id,block.id){$0.text="A private caption"}
        state.lock()
        precondition(!state.unlocked && state.library.dashboard==nil && state.library.pages.isEmpty)
        precondition(state.library.options.wallpaper==nil && state.library.options.banner.photo==nil)
        let raw=try Data(contentsOf:url)
        precondition(raw.range(of:personalBanner.data.prefix(512))==nil)
        precondition(raw.range(of:data.prefix(128))==nil && raw.range(of:second.prefix(128))==nil && raw.range(of:Data("A private caption".utf8))==nil)
        state.enter(generated,using:.words)
        precondition(state.library.options.banner.photo==personalBanner)
        precondition(state.library.options.wallpaper?.photo==wallpaper && state.library.options.wallpaper?.blur==8)
        print("PASS image dimensions, import validation, encrypted banner and background after lock")
        precondition(state.dragToken(id) != token)
        precondition(state.boardActive && !state.designing && state.route == .page(id))
        let restored=state.library.pages[state.index(id)!]
        precondition(restored.blocks.first?.photos.first?.data==data)
        precondition(restored.blocks.first?.text=="A private caption")
        precondition(restored.layout?.wallpaper?.photo==second && restored.layout?.visible.first==resized)
        let restoredDocument=state.library.pages[state.index(document.id)!]
        precondition(restoredDocument.blocks.map(\.id)==[secondBlock.id,first.id] && restoredDocument.folder==folder.id)
        precondition(state.dragToken(document.id) != pageToken && state.dragToken(document.id,first.id) != blockToken)
        precondition(!state.filePage(pageDrag,at:.folder(other.id)))
        precondition(!state.reorder(blockDrag,in:&reordered,onto:secondBlock.id))
        precondition(restoredDocument.labels==["design"])
        print("PASS folder and tag drops, document reorder, drag token isolation, resized card after unlocking")
        precondition(state.library.dashboard?.layout?.tiles.last?.mirror==link)
        precondition(state.verify(generated))
        state.enter(combined.value(for:.combined),using:.combined,old:generated)
        state.lock()
        let reopened=Store(url:url)
        reopened.enter(generated,using:.words)
        precondition(!reopened.unlocked)
        reopened.enter(combined.value(for:.combined),using:.combined)
        precondition(reopened.unlocked && reopened.library.pages[reopened.index(id)!].blocks.first?.photos.first?.data==data)
        reopened.lock()
        print("PASS word generation, combined inputs, both paintings, rejected non-images and remote URLs, board, drag sessions, live refs, encrypted image round trip and key rotation")
    }
}
