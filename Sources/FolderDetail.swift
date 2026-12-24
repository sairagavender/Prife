import SwiftUI

struct FolderDetail:View {
    var s:Store
    var folder:Folder
    @State private var query=""
    @State private var filter=0
    @State private var nested=false
    @State private var selecting=false
    @State private var selection=Set<UUID>()
    @State private var confirm=false
    @State private var targeted=false
    @State private var showHighlights=false
    @State private var tagging=false
    @State private var tags=""
    @FocusState private var finding:Bool
    init(s:Store,folder:Folder){
        self.s=s;self.folder=folder
        let last=s.folderSearch[folder.id] ?? FolderSearch()
        _query=State(initialValue:last.query)
        _filter=State(initialValue:last.filter)
        _nested=State(initialValue:last.nested)
    }
    func rememberSearch(){
        guard s.unlocked,s.library.folders.contains(where:{$0.id==id}) else{return}
        s.folderSearch[id]=FolderSearch(query:query,filter:filter,nested:nested)
    }
    var id:UUID {folder.id}
    var order:Int {folder.order ?? s.library.options.order}
    let sorts=["Last edited","Newest","Title","Oldest edit"]
    let filters=["All","Pinned","Files","Photos","Reminders","Tasks"]
    var children:[Folder] {s.library.children(id)}
    var results:[Page] {
        var ids:Set<UUID>=[id]
        if nested {ids.formUnion(s.library.tree(id).map{$0.id})}
        let list=s.library.active.filter{p in
            guard let folder=p.folder,ids.contains(folder),p.matches(query) else{return false}
            switch filter{
            case 1:return p.pinned
            case 2:return p.fileKind != nil || p.blocks.contains{$0.kind == .file && $0.data != nil}
            case 3:return p.cover != nil || p.blocks.contains{!$0.photos.isEmpty}
            case 4:return p.reminder != nil
            case 5:return p.blocks.contains{$0.kind == .list || $0.kind == .board}
            default:return true
            }
        }
        switch order {
        case 1:return list.sorted{$0.created>$1.created}
        case 2:return list.sorted{$0.name.localizedStandardCompare($1.name) == .orderedAscending}
        case 3:return list.reversed()
        default:return list
        }
    }
    var body:some View {
        let list=results
        VStack(alignment:.leading,spacing:18){
            heading
            if let caption=folder.caption,!caption.isEmpty {Text(caption).foregroundStyle(Color.muted).textSelection(.enabled)}
            if !children.isEmpty {
                LazyVGrid(columns:[GridItem(.adaptive(minimum:165),spacing:10)],spacing:8){
                    ForEach(children){child in
                        Button{s.go(.folder(child.id))}label:{
                            HStack{SymbolView(value:child.icon ?? "folder").foregroundStyle(child.accent);Text(child.name).lineLimit(1);Spacer();Image(systemName:"chevron.right").font(.caption2)}
                                .foregroundStyle(Color.pine).padding(12).background(Color.mist,in:RoundedRectangle(cornerRadius:8)).contentShape(Rectangle())
                        }.contextMenu{FolderMenu(s:s,f:child)}
                        .dropDestination(for:PrifeDrag.self){items,_ in guard let first=items.first else{return false};return s.drop(first,on:.folder(child.id))}
                    }
                }
            }
            controls
            if selecting {batch(Set(list.map{$0.id}))}
            if list.isEmpty {
                if filter != 0 || !query.isEmpty {
                    HStack{Text("No matching pages").foregroundStyle(Color.muted);Button("Clear filters"){filter=0;query=""}.buttonStyle(.link)}.padding(.vertical,18)
                }else{empty}
            }else{
                LazyVStack(alignment:.leading,spacing:0){
                    ForEach(list){p in
                        HStack{
                            if selecting {
                                Button{toggle(p.id)}label:{Image(systemName:selection.contains(p.id) ? "checkmark.circle.fill":"circle").foregroundStyle(Color.pine)}
                                    .accessibilityLabel("Select "+p.name)
                            }
                            VStack(alignment:.leading,spacing:0){
                                PageRow(s:s,page:p).allowsHitTesting(!selecting)
                                    .overlay{if selecting {Color.clear.contentShape(Rectangle()).onTapGesture{toggle(p.id)}}}
                                if nested,p.folder != id {Text(s.library.path(p.folder)).lineLimit(1).captionStyle().padding(.leading,37).padding(.bottom,7)}
                            }
                            if !selecting {
                                if p.pinned {Image(systemName:"pin.fill").font(.caption).foregroundStyle(Color.muted)}
                                Menu{PageMenu(s:s,page:p)}label:{Image(systemName:"ellipsis").frame(width:25,height:26)}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Page actions")
                            }
                        }
                        Divider()
                    }
                }
            }
            Spacer(minLength:60)
        }.frame(maxWidth:.infinity,minHeight:540,alignment:.topLeading)
        .background(Color.paper.contentShape(Rectangle()).contextMenu{FolderMenu(s:s,f:folder)})
        .overlay(RoundedRectangle(cornerRadius:12).stroke(targeted ? Color.pine:.clear,lineWidth:2).allowsHitTesting(false))
        .dropDestination(for:URL.self){urls,_ in s.importFiles(urls,in:id)}isTargeted:{targeted=$0}
        .onChange(of:list.map{$0.id}){_,ids in selection.formIntersection(ids)}
        .onChange(of:query){_,_ in rememberSearch()}
        .onChange(of:filter){_,_ in rememberSearch()}
        .onChange(of:nested){_,_ in rememberSearch()}
        .background{Button("Find in folder"){finding=true}.keyboardShortcut("f").frame(width:0,height:0).opacity(0)}
        .alert("Add tags to selected pages",isPresented:$tagging){
            TextField("Tags separated by spaces",text:$tags)
            Button("Cancel",role:.cancel){tags=""}
            Button("Add tags"){s.tagPages(selection.intersection(list.map{$0.id}),tags);tags="";finish()}
        }
        .sheet(isPresented:$showHighlights){HighlightReview(s:s,scope:Set(list.map{$0.id}))}
        .alert("Move \(selection.count) pages to Trash?",isPresented:$confirm){
            Button("Move to Trash",role:.destructive){
                let ids=Array(selection.intersection(list.map{$0.id}))
                for item in ids {s.trash(item)}
                s.lastTrash=ids;finish()
            }
            Button("Cancel",role:.cancel){}
        }
    }
    @ViewBuilder var heading:some View{
        if folder.parent != nil {
            ScrollView(.horizontal,showsIndicators:false){
                HStack{ForEach(s.library.ancestry(folder.parent)){a in
                    Button(a.name){s.go(.folder(a.id))};Image(systemName:"chevron.right").font(.caption2)
                }}.captionStyle()
            }
        }
        HStack(spacing:10){
            IconChooser(value:Binding(get:{folder.icon ?? "folder"},set:{v in s.revise(id){$0.icon=v}}),size:27)
            Text(folder.name).font(display(34)).lineLimit(2).onTapGesture(count:2){s.naming=NameRequest(parent:folder.parent,folder:folder)}
            if folder.remember {Image(systemName:"sparkles").foregroundStyle(Color.pine).help("This folder is included in Memories")}
            Spacer()
            Glyph("folder.badge.plus","New subfolder"){s.naming=NameRequest(parent:id)}
            Glyph("paperclip","Import files"){s.chooseFiles(in:id)}
            Menu{FolderMenu(s:s,f:folder)}label:{Image(systemName:"ellipsis.circle").font(.title3).frame(width:27,height:28)}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Folder actions")
        }.contentShape(Rectangle()).contextMenu{FolderMenu(s:s,f:folder)}
    }
    var controls:some View {
        HStack(spacing:12){
            HStack(spacing:8){
                Image(systemName:"magnifyingglass")
                TextField("Search this folder",text:$query).textFieldStyle(.plain).focused($finding)
                if !query.isEmpty {Glyph("xmark.circle.fill","Clear search"){query=""}}
            }.padding(.horizontal,10).frame(height:32).background(Color.mist,in:RoundedRectangle(cornerRadius:8))
            Menu{
                ForEach(filters.indices,id:\.self){i in Button(filters[i]+(filter==i ? " ✓":"")){filter=i}}
                if !children.isEmpty {Divider();Toggle("Include subfolders",isOn:$nested)}
            }label:{Label(filters[filter]+(nested ? " + subfolders":""),systemImage:"line.3.horizontal.decrease.circle")}.menuStyle(.borderlessButton).fixedSize()
            Menu{
                ForEach(sorts.indices,id:\.self){i in Button(sorts[i]+(order==i ? " ✓":"")){s.revise(id){$0.order=i}}}
                Divider()
                Button("Use global order"){s.revise(id){$0.order=nil}}
            }label:{Image(systemName:"arrow.up.arrow.down")}.menuStyle(.borderlessButton).fixedSize().help("Sort this folder")
            Glyph("highlighter","Review highlights in results"){showHighlights=true}
            Button(selecting ? "Done":"Select"){if selecting{finish()}else{selecting=true}}.foregroundStyle(Color.pine)
        }
    }
    var empty:some View {
        VStack(spacing:16){
            Text("Add your first page").font(display(23))
            HStack(spacing:18){
                Button("New page"){s.newPage(.note,in:id)}.buttonStyle(Primary())
                Button("From template…"){s.making=true}
                Button("Import files…"){s.chooseFiles(in:id)}
            }.foregroundStyle(Color.pine)
            Text("Drop files here or right-click for more options.").captionStyle()
        }.padding(.vertical,45).frame(maxWidth:.infinity).contentShape(Rectangle()).contextMenu{FolderMenu(s:s,f:folder)}
    }
    func toggle(_ id:UUID){if selection.contains(id){selection.remove(id)}else{selection.insert(id)}}
    func finish(){selection=[];selecting=false}
    func batch(_ ids:Set<UUID>)->some View{
        HStack{
            Button(selection==ids ? "Clear":"Select all"){selection=selection==ids ? []:ids}
            Text("\(selection.count) selected").captionStyle()
            Spacer()
            Group{
                FilingMenu(s:s,ids:selection,finished:finish).menuStyle(.borderlessButton).fixedSize()
                Glyph("number","Add tags"){tagging=true}
                let pin=s.library.pages.contains{selection.contains($0.id) && !$0.pinned}
                Button(pin ? "Pin":"Unpin"){
                    for i in s.library.pages.indices where selection.contains(s.library.pages[i].id){s.library.pages[i].pinned=pin}
                    finish()
                }
                Glyph("trash","Move selected to Trash"){confirm=true}
            }.disabled(selection.isEmpty)
        }.foregroundStyle(Color.pine)
    }
}
