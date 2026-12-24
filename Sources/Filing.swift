import SwiftUI

struct FolderSearch {
    var query=""
    var filter=0
    var nested=false
}
struct NameRequest:Identifiable {
    let id=UUID()
    var parent:UUID?
    var filing:Set<UUID>=[]
    var folder:Folder?
    var page:Page?
    var file:FileKind?
    var title:String {
        if let file {return "New "+file.title.lowercased()+" file"}
        if folder != nil {return "Edit folder"}
        if page != nil {return "Rename page"}
        return parent == nil ? "New folder":"New subfolder"
    }
}

extension Library {
    func ancestry(_ id:UUID?)->[Folder] {
        var result=[Folder](),cursor=id,seen=Set<UUID>()
        while let next=cursor,seen.insert(next).inserted,let f=folders.first(where:{$0.id==next}) {
            result.append(f);cursor=f.parent
        }
        return result.reversed()
    }
    func path(_ id:UUID?)->String { ancestry(id).map{$0.name}.joined(separator:"  ›  ") }
    func children(_ id:UUID?)->[Folder] {
        folders.filter{$0.parent==id}.sorted{
            if ($0.favorite==true) != ($1.favorite==true) {return $0.favorite==true}
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }
    func tree(_ root:UUID?=nil,visibleOnly:Bool=false)->[Folder] {
        var stack=Array(children(root).reversed()),seen=Set<UUID>(),result=[Folder]()
        while let f=stack.popLast() {
            guard seen.insert(f.id).inserted else{continue}
            result.append(f)
            if !visibleOnly || f.collapsed != true {stack.append(contentsOf:children(f.id).reversed())}
        }
        return result
    }
    var orderedFolders:[Folder]{tree()}
    func validName(_ name:String,parent:UUID?,except:UUID?=nil)->Bool {
        let trimmed=name.trimmingCharacters(in:.whitespacesAndNewlines)
        return !trimmed.isEmpty && !folders.contains{$0.parent==parent && $0.id != except && $0.name.localizedCaseInsensitiveCompare(trimmed) == .orderedSame}
    }
}

extension Store {
    var currentFolder:UUID? {
        switch route {
        case .folder(let id):return id
        case .page(let id):return library.pages.first(where:{$0.id==id})?.folder
        default:return nil
        }
    }
    func revise(_ folder:UUID,_ edit:(inout Folder)->Void){
        if let i=library.folders.firstIndex(where:{$0.id==folder}){edit(&library.folders[i])}
    }
    func revealFolder(_ id:UUID?){
        for a in library.ancestry(id) where a.collapsed==true {revise(a.id){$0.collapsed=false}}
    }
    func move(_ ids:Set<UUID>,to parent:UUID?){
        guard unlocked,parent==nil || library.folders.contains(where:{$0.id==parent}) else{return}
        for i in library.pages.indices where ids.contains(library.pages[i].id){library.pages[i].folder=parent}
        revealFolder(parent)
    }
    func canMove(_ f:Folder,to parent:UUID?)->Bool {
        f.parent != parent && (parent==nil || library.folders.contains{$0.id==parent}) &&
        !library.ancestry(parent).contains{$0.id==f.id} && library.validName(f.name,parent:parent,except:f.id)
    }
    @discardableResult func moveFolder(_ id:UUID,to parent:UUID?)->Bool {
        guard unlocked,let f=library.folders.first(where:{$0.id==id}),canMove(f,to:parent) else{return false}
        revise(id){$0.parent=parent};revealFolder(parent);return true
    }
    func tagPages(_ ids:Set<UUID>,_ input:String){
        let tokens=Page(tags:input).labels
        for i in library.pages.indices where ids.contains(library.pages[i].id) {
            var p=library.pages[i]
            for token in tokens where !p.labels.contains(token) {
                p.tags += (p.tags.isEmpty ? "":" ")+token
            }
            library.pages[i]=p
        }
    }
    func removeFolder(_ f:Folder){
        guard unlocked,library.folders.contains(where:{$0.id==f.id}) else{return}
        // Keep the parent folder's memory opt-in from changing who can resurface.
        for i in library.pages.indices where library.pages[i].folder==f.id {library.pages[i].folder=nil}
        for child in library.children(f.id){
            var name=child.name,number=2
            while !library.validName(name,parent:f.parent,except:child.id){
                name=child.name+" "+String(number);number+=1
            }
            revise(child.id){$0.parent=f.parent;$0.name=name}
        }
        library.folders.removeAll{$0.id==f.id}
        if library.home==f.id {library.home=nil}
        history.removeAll{$0 == .folder(f.id)}
        forwardPath.removeAll{$0 == .folder(f.id)}
        folderSearch.removeValue(forKey:f.id)
        if route == .folder(f.id) {route=f.parent.map(Route.folder) ?? .all}
    }
    @discardableResult func name(_ request:NameRequest,_ input:String,icon:String)->Bool {
        let title=input.trimmingCharacters(in:.whitespacesAndNewlines)
        guard unlocked,!title.isEmpty else{return false}
        if let file=request.file,let parent=request.parent,library.folders.contains(where:{$0.id==parent}){
            go(.folder(parent));add(file.make(title));return true
        }
        guard request.file==nil else{return false}
        if let page=request.page,let i=index(page.id) {
            library.pages[i].title=title;library.pages[i].edited=Date()
            return true
        }
        guard request.page==nil,library.validName(title,parent:request.parent,except:request.folder?.id),
              request.parent==nil || library.folders.contains(where:{$0.id==request.parent}) else{return false}
        if let f=request.folder {revise(f.id){$0.name=title;$0.icon=icon};return true}
        let folder=Folder(name:title,icon:icon,parent:request.parent)
        library.folders.append(folder);revealFolder(request.parent)
        if request.filing.isEmpty {go(.folder(folder.id))}else{move(request.filing,to:folder.id)}
        return true
    }
    func folderToken(_ id:UUID)->String {generation.uuidString+"-folder-"+id.uuidString}
    func drop(_ item:PrifeDrag,on route:Route)->Bool {
        if case .folder(let id)=route,let f=library.folders.first(where:{folderToken($0.id)==item.token}){
            return moveFolder(f.id,to:id)
        }
        return filePage(item,at:route)
    }
    func newPage(_ recipe:Recipe,in folder:UUID) {
        guard unlocked,library.folders.contains(where:{$0.id==folder}) else{return}
        go(.folder(folder));add(recipe.make())
    }
    func restorePage(_ id:UUID){
        guard let i=index(id),library.pages[i].trashed else{return}
        library.pages[i].trashed=false;lastTrash.removeAll{$0==id}
        if !library.pages[i].template{notify(id,library.pages[i].reminder)}
    }
    func chooseFiles(in folder:UUID?,editable:Bool=false) {
        let picker=NSOpenPanel()
        picker.allowsMultipleSelection=true;picker.canChooseDirectories=false
        picker.prompt=editable ? "Import as notes":"Import"
        picker.message=editable ? "Choose UTF-8 .txt or .md files to edit as notes.":"Keep a copy of each file in this vault. Originals stay in place. Up to 25 MB each."
        let session=generation
        if picker.runModal() == .OK,session==generation { _=importFiles(picker.urls,in:folder,editable:editable) }
    }
    @discardableResult func importFiles(_ urls:[URL],in folder:UUID?,editable:Bool=false)->Bool {
        guard unlocked,folder==nil || library.folders.contains(where:{$0.id==folder}) else{return false}
        var added=[Page](),remaining=100_000_000
        for url in urls.prefix(50) where url.isFileURL {
            let scoped=url.startAccessingSecurityScopedResource()
            defer{if scoped{url.stopAccessingSecurityScopedResource()}}
            guard let info=try? url.resourceValues(forKeys:[.isRegularFileKey,.fileSizeKey,.isSymbolicLinkKey]),
                  info.isRegularFile==true,info.isSymbolicLink != true,let size=info.fileSize,
                  size<=min(25_000_000,remaining),let bytes=try? Data(contentsOf:url),bytes.count==size else{continue}
            var p=Page(title:url.lastPathComponent,icon:"paperclip",folder:folder,blocks:[])
            if editable {
                let ext=url.pathExtension.lowercased()
                guard ["txt","md","markdown"].contains(ext),size<=1_000_000,let text=String(data:bytes,encoding:.utf8) else{continue}
                p.blocks=[Block(ext=="txt" ? .text:.markdown,text)]
                p.fileKind=ext
                p.title=url.deletingPathExtension().lastPathComponent;p.icon="doc.text"
            }else{
                var b=Block(.file,url.lastPathComponent);b.data=bytes
                p.blocks=[b,Block(.text)]
            }
            remaining-=size;added.append(p)
        }
        if !added.isEmpty {
            library.pages.insert(contentsOf:added,at:0)
            if let folder {revealFolder(folder);go(.folder(folder))}else{go(.all)}
            if added.count==1 {go(.page(added[0].id))}
        }
        if added.count != urls.count {
            importReport="Imported \(added.count) of \(urls.count). Choose up to 50 local files per batch, 25 MB each and 100 MB total."+(editable ? " Editable notes need UTF-8 text or Markdown up to 1 MB.":"")
        }
        return !added.isEmpty
    }
}
