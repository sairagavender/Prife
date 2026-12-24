import SwiftUI

struct NameSheet:View {
    var s:Store
    var request:NameRequest
    @State private var input=""
    @State private var icon="folder"
    @State private var caption=""
    @State private var tint=0
    @FocusState private var focused:Bool
    var valid:Bool {
        if request.page != nil || request.file != nil {return !input.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty}
        return s.library.validName(input,parent:request.parent,except:request.folder?.id)
    }
    var body:some View{
        VStack(alignment:.leading,spacing:18){
            Text(request.title).font(display(26))
            if let parent=request.parent {Label(s.library.path(parent),systemImage:"folder").captionStyle().lineLimit(2)}
            HStack{
                if let file=request.file {Text("."+file.rawValue).captionStyle()}else if request.page==nil {IconChooser(value:$icon,size:25)}
                TextField("Name",text:$input).textFieldStyle(.roundedBorder).focused($focused).onSubmit{submit()}
            }
            if request.page==nil && request.file==nil {
                TextField("Description (optional)",text:$caption).textFieldStyle(.roundedBorder)
                HStack{
                    Text("Folder color").captionStyle()
                    ForEach(palette.indices,id:\.self){i in
                        Button{tint=i}label:{Circle().fill(i==0 ? Color.pine:palette[i]).frame(width:18,height:18).padding(2).overlay(Circle().stroke(tint==i ? Color.ink:.clear,lineWidth:1.5))}
                            .buttonStyle(.plain).accessibilityLabel(["Theme","Blue","Rust","Purple","Teal","Orange"][i])
                    }
                }
            }
            if !valid && !input.isEmpty {Text("Choose a different name for this location.").captionStyle()}
            HStack{
                if !request.filing.isEmpty {Text("Move \(request.filing.count) here").captionStyle()}
                Spacer()
                Button("Cancel"){s.naming=nil}.keyboardShortcut(.cancelAction)
                Button(request.page != nil || request.folder != nil ? "Save":"Create"){submit()}.buttonStyle(Primary()).disabled(!valid).keyboardShortcut(.defaultAction)
            }
        }.padding(26).frame(width:425).background(Color.paper)
            .onAppear{input=request.page?.title ?? request.folder?.name ?? "";icon=request.folder?.icon ?? "folder";caption=request.folder?.caption ?? "";tint=request.folder?.tint ?? 0;focused=true}
    }
    func submit(){
        guard valid,s.naming?.id==request.id,s.name(request,input,icon:icon) else{return}
        if request.page==nil,request.file==nil,let id=request.folder?.id ?? s.library.folders.last?.id {
            s.revise(id){$0.tint=tint;$0.caption=caption}
        }
        s.naming=nil
    }
}

struct CreationMenu:View {
    var s:Store
    var folder:Folder
    var body:some View{
        Button{ s.newPage(.note,in:folder.id) }label:{Label("New page",systemImage:"square.and.pencil")}
        Button{ s.go(.folder(folder.id));s.newBoard() }label:{Label("New freeform page",systemImage:"rectangle.3.group")}
        Menu("New from template"){
            ForEach([Recipe.journal,.tasks,.schedule,.sketch,.table,.project,.goal,.photos]){r in
                Button(r.rawValue){s.newPage(r,in:folder.id)}
            }
            let saved=s.library.pages.filter{$0.template && !$0.trashed}
            if !saved.isEmpty {
                Divider()
                ForEach(saved){p in Button(p.name){s.go(.folder(folder.id));s.copy(p)}}
            }
            Divider()
            Button("All templates…"){s.go(.folder(folder.id));s.making=true}
        }
        Menu("New file"){
            ForEach(FileKind.allCases){file in Button(file.label+"…"){s.naming=NameRequest(parent:folder.id,file:file)}}
        }
        Button{s.naming=NameRequest(parent:folder.id)}label:{Label("New subfolder…",systemImage:"folder.badge.plus")}
        Divider()
        Button{s.chooseFiles(in:folder.id)}label:{Label("Import files…",systemImage:"paperclip")}
        Button("Import text as notes…"){s.chooseFiles(in:folder.id,editable:true)}
    }
}

struct FolderMenu:View {
    var s:Store
    var f:Folder
    var body:some View{
        CreationMenu(s:s,folder:f)
        Divider()
        Button("Rename or change icon…"){s.naming=NameRequest(parent:f.parent,folder:f)}
        Button(f.favorite==true ? "Unpin folder":"Pin folder"){s.revise(f.id){$0.favorite=f.favorite != true}}
        Button(s.library.home==f.id ? "Use Today as home":"Set as home"){s.library.home=s.library.home==f.id ? nil:f.id}
        Button(f.remember ? "Remove from Memories":"Include in Memories"){s.revise(f.id){$0.remember.toggle()}}
        Menu("Move folder to"){
            Button("Top level"){s.moveFolder(f.id,to:nil)}.disabled(!s.canMove(f,to:nil))
            ForEach(s.library.orderedFolders.filter{s.canMove(f,to:$0.id)}){dest in
                Button(s.library.path(dest.id)){s.moveFolder(f.id,to:dest.id)}
            }
        }
        Menu("Quick create"){
            ForEach(Recipe.allCases){r in
                Button(r.rawValue+((f.defaultPage ?? .note)==r ? " ✓":"")){s.revise(f.id){$0.defaultPage=r}}
            }
        }
        Divider()
        Button("Remove folder…",role:.destructive){s.removingFolder=f}
    }
}

struct FilingMenu:View {
    var s:Store
    var ids:Set<UUID>
    var finished:()->Void={}
    var body:some View{
        Menu("Move to folder"){
            Button("Unfiled"){s.move(ids,to:nil);finished()}
            Button("New folder…"){s.naming=NameRequest(filing:ids);finished()}
            Divider()
            ForEach(s.library.orderedFolders){folder in
                Button(s.library.path(folder.id)){s.move(ids,to:folder.id);finished()}
            }
        }
    }
}

struct PageMenu:View {
    var s:Store
    var page:Page
    func modify(_ edit:(inout Page)->Void){if let i=s.index(page.id){edit(&s.library.pages[i])}}
    var body:some View {
        if !page.template && !page.trashed {
            Button("Open"){s.go(.page(page.id))}
            if let f=page.folder,s.route != .folder(f){Button("Show in folder"){s.revealFolder(f);s.go(.folder(f))}}
            Button("Rename…"){s.naming=NameRequest(page:page)}
            FilingMenu(s:s,ids:[page.id])
            Button("Duplicate"){s.copy(page)}
            Button("Save as template"){s.copy(page,template:true)}
            Divider()
            Button(page.pinned ? "Unpin":"Pin in sidebar"){modify{$0.pinned.toggle()}}
            Button(s.library.home==page.id ? "Use Today as home":"Set as home"){s.library.home=s.library.home==page.id ? nil:page.id}
            if !s.library.folders.contains(where:{$0.id==page.folder && $0.remember}){
                Button(page.remember ? "Remove from Memories":"Include in Memories"){modify{$0.remember.toggle()}}
            }
            Menu("Remind me"){
                Button("In one hour"){remind(Date().addingTimeInterval(3600))}
                Button("Tomorrow"){remind(days(1))}
                Button("In a week"){remind(days(7))}
                if page.reminder != nil {Button("Clear reminder"){remind(nil)}}
            }
            Divider()
            Button("Move to Trash",role:.destructive){s.trash(page.id)}
        }else if page.template && !page.trashed {
            Button("Use template"){s.copy(page)}
            Button("Rename…"){s.naming=NameRequest(page:page)}
            Button("Move to Trash",role:.destructive){s.trash(page.id)}
        }
    }
    func remind(_ time:Date?){modify{$0.reminder=time};s.notify(page.id,time)}
}

extension Folder {
    var accent:Color {
        if let tint,tint>0,palette.indices.contains(tint){return palette[tint]}
        return Color.pine
    }
}
struct FolderSidebar:View {
    var s:Store
    var folder:Folder
    @State private var target=false
    @State private var droppingFiles=false
    var body:some View{
        let id=folder.id
        let depth=s.library.ancestry(id).count-1
        let count=s.library.pages.filter{!$0.template && !$0.trashed && $0.folder==id}.count
        let hasChildren=s.library.folders.contains{$0.parent==id}
        HStack(spacing:2){
            if hasChildren {
                Button{s.revise(id){$0.collapsed=folder.collapsed != true}}label:{
                    Image(systemName:folder.collapsed==true ? "chevron.right":"chevron.down").font(.system(size:10,weight:.semibold)).frame(width:16,height:30).contentShape(Rectangle())
                }.accessibilityLabel(folder.collapsed==true ? "Expand "+folder.name:"Collapse "+folder.name)
            }else{Color.clear.frame(width:16,height:12)}
            SymbolView(value:folder.icon ?? "folder").foregroundStyle(folder.accent).frame(width:20,height:30).contentShape(Rectangle())
                .draggable(PrifeDrag(token:s.folderToken(id))){Image(systemName:"folder").padding(8).background(Color.mist)}
                .onTapGesture{s.go(.folder(id))}
            Button{s.go(.folder(id))}label:{
                HStack(spacing:5){
                    Text(folder.name).font(look.style.family.type(14,s.route == .folder(id) ? .semibold:.regular)).lineLimit(1)
                    Spacer(minLength:0)
                    if s.library.home==id {Image(systemName:"house.fill").font(.caption)}
                    if folder.favorite==true {Image(systemName:"pin.fill").font(.caption2)}
                    Text(String(count)).captionStyle().monospacedDigit()
                }.padding(.leading,6).frame(height:34).contentShape(Rectangle())
            }
        }.padding(.leading,CGFloat(min(max(depth,0),4))*11+2).padding(.trailing,10)
        .background{NavigationSelection(selected:s.route == .folder(id))}
        .contentShape(Rectangle()).help(s.library.path(id))
        .contextMenu{FolderMenu(s:s,f:folder)}
        .overlay(RoundedRectangle(cornerRadius:8).stroke(target || droppingFiles ? Color.pine:.clear,lineWidth:2).allowsHitTesting(false))
        .dropDestination(for:PrifeDrag.self){items,_ in
            guard let item=items.first else{return false}
            return s.drop(item,on:.folder(id))
        }isTargeted:{target=$0}
        .dropDestination(for:URL.self){urls,_ in s.importFiles(urls,in:id)}isTargeted:{droppingFiles=$0}
    }
}
