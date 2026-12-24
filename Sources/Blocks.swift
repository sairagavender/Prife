import SwiftUI
var palette:[Color] {
    if look.style.family == .mono {return [1.0,0.65,0.88,0.5,0.76,0.58].map{Color.ink.opacity($0)}}
    return [.pine,Color(red:0.28,green:0.46,blue:0.70),.ember,.purple,.teal,.orange]
}
struct TimeEntry:View {
    var value:Int
    var fixed:Bool
    var commit:(Int)->Void
    @State private var draft=""
    @FocusState private var active:Bool
    func finish(){if let t=parseTime(draft),t != value {commit(t)};draft=clockText(value)}
    var body:some View{
        TextField("00:00",text:$draft).textFieldStyle(.plain).multilineTextAlignment(.center)
            .font(.system(size:14,design:.monospaced)).frame(width:56,height:28)
            .background(active ? Color.surface:.clear,in:RoundedRectangle(cornerRadius:5)).disabled(fixed).focused($active)
            .onAppear{draft=clockText(value)}
            .onChange(of:value){_,n in draft=clockText(n)}
            .onChange(of:active){_,on in if !on {finish()}}
            .onSubmit{active=false}.help("24-hour time · HH:MM")
    }
}
struct Timetable:View {
    @Binding var plan:Plan
    @State private var start:Int?
    @State private var dragging:Int?
    var body:some View {
        VStack(alignment:.leading,spacing:12){
            Text("Drag a divider or edit a time. Use + to split a period.").captionStyle()
            GeometryReader{g in
                HStack(spacing:0){
                    ForEach(plan.periods){p in
                        let i=plan.periods.firstIndex{$0.id==p.id}!
                        palette[p.color].opacity(0.75).frame(width:g.size.width*Double(plan.end(i)-p.start)/1440)
                    }
                }.clipShape(Capsule())
            }.frame(height:7)
            VStack(spacing:0){
                ForEach(plan.periods){p in
                    if let i=plan.periods.firstIndex(where:{$0.id==p.id}){
                        if i>0 {boundary(i)}
                        period(p,i)
                    }
                }
            }
        }
    }
    func period(_ p:Period,_ i:Int)->some View{
        let length=plan.end(i)-p.start
        return HStack(spacing:5){
            Button{plan.periods[i].color=(p.color+1)%6}label:{Circle().fill(palette[p.color]).frame(width:12,height:12)}.help("Cycle color")
            TimeEntry(value:p.start,fixed:i==0){plan.adjust(i,to:$0)}
            Text("–")
            TimeEntry(value:plan.end(i),fixed:i==plan.periods.count-1){plan.adjust(i+1,to:$0)}
            TextField("Open time",text:Binding(get:{plan.periods.first{$0.id==p.id}?.name ?? ""},set:{v in if let j=plan.periods.firstIndex(where:{$0.id==p.id}){plan.periods[j].name=v}})).textFieldStyle(.plain).font(.system(size:15,weight:.medium)).padding(.leading,10)
            Text("\(length/60)h \(length%60)m").captionStyle().monospacedDigit()
            Glyph("plus","Split period"){plan.split(i)}.disabled(length<10)
            Glyph("minus","Merge time into neighbor"){plan.merge(i)}.disabled(plan.periods.count==1)
        }.padding(.horizontal,13).frame(height:42+CGFloat(length)*0.17)
            .background(palette[p.color].opacity(0.10),in:RoundedRectangle(cornerRadius:8))
    }
    func boundary(_ i:Int)->some View {
        ZStack{
            Rectangle().fill(Color.rule).frame(height:1)
            Capsule().fill(dragging==i ? Color.pine:Color.muted.opacity(0.55)).frame(width:34,height:3)
        }.frame(height:12).contentShape(Rectangle()).onHover{on in if on {NSCursor.resizeUpDown.push()}else{NSCursor.pop()}}
        .gesture(DragGesture(minimumDistance:1,coordinateSpace:.global).onChanged{g in
            if start==nil {start=plan.periods[i].start;dragging=i}
            plan.adjust(i,to:(start ?? 0)+Int((g.translation.height/4).rounded())*look.style.snap)
        }.onEnded{_ in start=nil;dragging=nil})
        .accessibilityLabel("Move boundary at "+clockText(plan.periods[i].start))
        .accessibilityAdjustableAction{dir in plan.adjust(i,to:plan.periods[i].start+(dir == .increment ? 5 : -5))}
    }
}
struct GridEditor:View {
    @Binding var block:Block
    var total:Int? {get {block.sumColumn} nonmutating set {block.sumColumn=newValue}}
    var width:Int{block.cells.first?.count ?? 0}
    var body:some View {
        VStack(alignment:.leading,spacing:10){
            ScrollView(.horizontal){
                VStack(spacing:1){
                    ForEach(block.cells.indices,id:\.self){r in
                        HStack(spacing:1){
                            ForEach(0..<width,id:\.self){c in
                                HStack(spacing:0){
                                    TextField(r==0 ? "Column":"",text:cell(r,c),axis:.vertical).textFieldStyle(.plain)
                                        .font(.system(size:14,weight:r==0 ? .semibold:.regular))
                                    if r==0 {columnMenu(c)}
                                }.padding(.horizontal,9).padding(.vertical,7).frame(width:173,alignment:.leading).frame(minHeight:37)
                                    .frame(maxHeight:.infinity).background(r==0 ? Color.mist:Color.surface)
                            }
                            if r>0 {Glyph("minus.circle","Delete row"){block.cells.remove(at:r)}.frame(width:32).background(Color.paper)}
                            else {Color.paper.frame(width:32)}
                        }.fixedSize(horizontal:false,vertical:true)
                    }
                }.padding(1).background(Color.rule).clipShape(RoundedRectangle(cornerRadius:7))
            }
            HStack{
                Button{block.cells.append(Array(repeating:"",count:width))}label:{Label("Row",systemImage:"plus")}
                Button{for r in block.cells.indices {block.cells[r].append("")}}label:{Label("Column",systemImage:"plus")}.padding(.leading,10)
                Spacer()
                if let c=total,c<width {
                    let result=block.cells.dropFirst().compactMap{Double($0[c])}.reduce(0,+)
                    Text("Sum · "+block.cells[0][c]+"  "+result.formatted()).fontWeight(.medium)
                    Glyph("xmark","Hide sum"){total=nil}
                }
            }.foregroundStyle(Color.pine)
        }
    }
    func columnMenu(_ c:Int)->some View {
        Menu{
            Button("Sum numeric values"){total=c}
            Button("Sort ascending"){
                let sorted=block.cells.dropFirst().sorted{$0[c].localizedStandardCompare($1[c]) == .orderedAscending}
                block.cells=[block.cells[0]]+sorted
            }
            Button("Delete column",role:.destructive){
                total=nil
                for r in block.cells.indices {block.cells[r].remove(at:c)}
            }.disabled(width<=1)
        }label:{Image(systemName:"chevron.down").font(.caption)}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
    }
    func cell(_ r:Int,_ c:Int)->Binding<String> {
        Binding(get:{block.cells.indices.contains(r) && c<width ? block.cells[r][c]:""},set:{if block.cells.indices.contains(r),c<width {block.cells[r][c]=$0}})
    }
}
struct Tasks:View {
    @Binding var block:Block
    @FocusState var focus:UUID?
    var board:Bool{block.kind == .board}
    var body:some View {
        if board {
            HStack(alignment:.top,spacing:12){
                ForEach(0..<3,id:\.self){n in VStack(alignment:.leading,spacing:9){
                    Text(["To do","In progress","Done"][n]).fontWeight(.medium)
                    column(n)
                }.frame(maxWidth:.infinity,alignment:.leading).box(10)}
            }
        } else {VStack(alignment:.leading,spacing:8){column(0)}}
    }
    func add(_ n:Int){let item=Item(state:n);block.items.append(item);focus=item.id}
    @ViewBuilder func column(_ n:Int)->some View {
        ForEach(block.items.filter{!board || $0.state==n}){item in
            if let i=block.items.firstIndex(where:{$0.id==item.id}){
                HStack(spacing:5){
                    if board {
                        Menu{
                            ForEach(0..<3,id:\.self){j in Button(["To do","In progress","Done"][j]){block.items[i].state=j}}
                        }label:{Image(systemName:"arrow.left.arrow.right")}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    } else {
                        Glyph(item.state==1 ? "checkmark.circle.fill":"circle","Toggle task"){block.items[i].state=item.state==1 ? 0:1}
                    }
                    TextField("Task",text:Binding(get:{block.items.first{$0.id==item.id}?.text ?? ""},set:{t in if let j=block.items.firstIndex(where:{$0.id==item.id}){block.items[j].text=t}}),axis:.vertical)
                        .textFieldStyle(.plain).font(.system(size:15)).focused($focus,equals:item.id).strikethrough(!board && item.state==1)
                        .onSubmit{add(n)}
                    Glyph("xmark","Remove task"){block.items.remove(at:i)}.foregroundStyle(Color.muted)
                }
            }
        }
        Button{add(n)}label:{Label("Add task",systemImage:"plus")}.foregroundStyle(Color.pine).padding(5)
    }
}
struct Tracker:View {
    @Binding var block:Block
    var day:Date
    @State private var offset=0
    @State private var end:Date?
    let faces=["😞","🙁","😐","🙂","😄"]
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            switch block.kind {
            case .goal:
                HStack{
                    Image(systemName:"target")
                    TextField("Goal name",text:$block.text).font(.title3).textFieldStyle(.plain)
                    TextField("Current",value:$block.current,format:.number).frame(width:75)
                    Text("of")
                    TextField("Target",value:$block.target,format:.number).frame(width:75)
                    Glyph("minus","Decrease"){block.current=max(0,block.current-1)}
                    Glyph("plus","Increase"){block.current+=1}
                }
                if block.target>0 {
                    HStack{
                        ProgressView(value:max(0,min(1,block.current/block.target)))
                        Text((block.current/block.target).formatted(.percent.precision(.fractionLength(0)))).monospacedDigit()
                    }
                } else {Text("Enter a positive target.").foregroundStyle(Color.ember)}
            case .habit:
                TextField("Habit name",text:$block.text).font(.title3).textFieldStyle(.plain)
                HStack{
                    Glyph("chevron.left","Earlier week"){offset-=7}
                    ForEach(-6...0,id:\.self){n in
                        let d=days(n+offset,day)
                        let key=keyDay(d)
                        Button{
                            if block.logs[key]==nil {block.logs[key]=1}else{block.logs.removeValue(forKey:key)}
                        }label:{
                            VStack{Text(d.formatted(.dateTime.weekday(.abbreviated))).captionStyle()
                                Text(d.formatted(.dateTime.day())).frame(width:35,height:35).background(block.logs[key]==nil ? Color.mist:Color.pine,in:Circle()).foregroundStyle(block.logs[key]==nil ? Color.ink:Color.onAccent)
                            }.frame(maxWidth:.infinity)
                        }
                    }
                    Glyph("chevron.right","Later week"){offset+=7}.disabled(offset>=0)
                }
                Text("\(block.logs.count) days completed").captionStyle()
            case .mood:
                let date=days(offset,day)
                let key=keyDay(date)
                HStack{
                    Glyph("chevron.left","Previous day"){offset-=1}
                    Text(offset==0 ? "Today":date.formatted(date:.abbreviated,time:.omitted))
                    Glyph("chevron.right","Next day"){offset+=1}.disabled(offset==0)
                    Spacer()
                    ForEach(0..<5,id:\.self){i in
                        Button{block.logs[key]=i}label:{Text(faces[i]).font(.title2).padding(6).background(block.logs[key]==i ? Color.mist:Color.clear,in:Circle())}
                    }
                }
            case .countdown:
                HStack{
                    TextField("Event",text:$block.text).textFieldStyle(.plain).font(.title3)
                    DatePicker("",selection:$block.date,displayedComponents:.date).labelsHidden()
                    let diff=Calendar.current.dateComponents([.day],from:Calendar.current.startOfDay(for:day),to:Calendar.current.startOfDay(for:block.date)).day ?? 0
                    Text(diff==0 ? "Today":"\(abs(diff)) days "+(diff>0 ? "left":"ago")).fontWeight(.medium)
                }
            case .timer:
                HStack{
                    TextField("Focus",text:$block.text).textFieldStyle(.plain)
                    if let end {
                        TimelineView(.periodic(from:.now,by:1)){ctx in
                            let seconds=max(0,Int(ceil(end.timeIntervalSince(ctx.date))))
                            Text(seconds>0 ? String(format:"%02d:%02d",seconds/60,seconds%60):"Finished").font(.title2).monospacedDigit()
                        }
                        Button("Reset"){self.end=nil}.buttonStyle(SecondaryAction())
                    } else {
                        Stepper("\(block.target.formatted()) min",value:$block.target,in:1...180)
                        Button("Start"){end=Date().addingTimeInterval(block.target*60)}.buttonStyle(Primary())
                    }
                }
                Text("Keep this page open during a session.").captionStyle()
            default:EmptyView()
            }
        }.box(17)
    }
}
