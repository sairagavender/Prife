import SwiftUI
import Charts

struct MoreTools:View {
    @Binding var block:Block
    @State private var input=""
    @State private var editing=true
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            switch block.kind {
            case .metric,.ledger,.timeline:LogBook(block:$block)
            case .decision:Decision(block:$block)
            case .routine:Routine(block:$block)
            case .counter:
                name
                HStack{
                    Glyph("minus.circle","Subtract"){block.current-=block.target}
                    Text(block.current.formatted()).font(display(30)).monospacedDigit()
                    Glyph("plus.circle","Add"){block.current+=block.target}
                    Spacer()
                    Stepper("Step \(block.target.formatted())",value:$block.target,in:1...1000)
                    Button("Reset"){block.current=0}.buttonStyle(SecondaryAction())
                }
            case .rating:
                name
                HStack(spacing:1){
                    ForEach(1...Int(max(1,min(block.target,10))),id:\.self){n in
                        Glyph(Double(n)<=block.current ? "star.fill":"star","Rate \(n)"){block.current=Double(n)==block.current ? 0:Double(n)}.foregroundStyle(Color.ember)
                    }
                    Spacer()
                    Stepper("Out of \(Int(block.target))",value:$block.target,in:2...10).onChange(of:block.target){_,t in block.current=min(t,block.current)}
                }
            case .pick:
                name
                itemList
                HStack{
                    Button("Pick one"){
                        let list=block.items.map{$0.text}.filter{!$0.isEmpty}
                        block.detail=list.filter{$0 != block.detail}.randomElement() ?? list.first ?? ""
                    }.buttonStyle(Primary())
                    Text(block.detail).font(display(20))
                }
            case .bookmark:
                TextField("Bookmark name",text:$block.text).textFieldStyle(.plain).font(.headline)
                HStack{
                    TextField("https://",text:$block.detail).textFieldStyle(.roundedBorder)
                    if let url=URL(string:block.detail),["https","http"].contains(url.scheme?.lowercased() ?? ""),url.host != nil {
                        Link("Open in browser ↗",destination:url)
                    }
                }
            case .palette:
                name
                itemList
            case .reflection:
                HStack{
                    Text(block.text.isEmpty ? "Choose a prompt":block.text).font(display(19))
                    Spacer()
                    Glyph("shuffle","Choose prompt"){
                        let list=look.style.prompts
                        block.text=list.filter{$0 != block.text}.randomElement() ?? list.first ?? "Write your own question"
                    }
                }
                TextField("Your response",text:$block.detail,axis:.vertical).lineLimit(3...).textFieldStyle(.plain)
            case .markdown:
                HStack{Text("Markdown").font(.headline);Spacer();Button(editing ? "Preview":"Edit"){editing.toggle()}.buttonStyle(.link)}
                if editing {TextField("Write Markdown",text:$block.text,axis:.vertical).font(.system(.body,design:.monospaced)).textFieldStyle(.plain).lineLimit(4...)}
                else {
                    let lines=block.text.components(separatedBy:"\n")
                    ForEach(lines.indices,id:\.self){i in
                        let line=lines[i]
                        let heading=line.hasPrefix("# ")
                        let inline=heading ? String(line.dropFirst(2)) : line.hasPrefix("- ") ? "• "+line.dropFirst(2):line
                        Text((try? AttributedString(markdown:inline)) ?? AttributedString(inline)).font(heading ? display(24):.body).textSelection(.enabled)
                    }
                }
            default:EmptyView()
            }
        }.box(16)
    }
    var name:some View {TextField(block.kind.rawValue,text:$block.text).font(.headline).textFieldStyle(.plain)}
    @ViewBuilder var itemList:some View {
        ForEach($block.items){$item in
            HStack{
                if block.kind == .palette {
                    let value=item.text.replacingOccurrences(of:"#",with:"")
                    if value.count==6,let hex=Int(value,radix:16){RoundedRectangle(cornerRadius:6).fill(Color(hex:hex)).frame(width:132,height:32)}
                    else {Text("6-digit hex").captionStyle()}
                }
                TextField(block.kind == .palette ? "Hex color":"Option",text:$item.text).textFieldStyle(.plain)
                Glyph("xmark","Remove"){block.items.removeAll{$0.id==item.id}}
            }
        }
        Button{block.items.append(Item())}label:{Label("Add",systemImage:"plus")}.buttonStyle(.link)
    }
}
struct Routine:View {
    @Binding var block:Block
    @State private var offset=0
    @State private var adding=""
    var key:String{keyDay(days(offset))}
    var body:some View{
        let done=block.daily?[key] ?? []
        let n=block.items.filter{done.contains($0.id)}.count
        HStack{
            TextField("Routine",text:$block.text).font(.headline).textFieldStyle(.plain)
            Glyph("chevron.left","Previous day"){offset-=1}
            Text(offset==0 ? "Today":days(offset).formatted(date:.abbreviated,time:.omitted))
            Glyph("chevron.right","Later day"){offset+=1}.disabled(offset==0)
        }
        ProgressView(value:Double(n)/Double(max(1,block.items.count)))
        ForEach($block.items){$item in
            HStack{
                Glyph(done.contains(item.id) ? "checkmark.circle.fill":"circle","Toggle"){
                    var history=block.daily ?? [:]
                    if done.contains(item.id){history[key]=done.filter{$0 != item.id}}else{history[key]=done+[item.id]}
                    block.daily=history
                }
                TextField("Step",text:$item.text).textFieldStyle(.plain)
                Glyph("xmark","Remove step"){block.items.removeAll{$0.id==item.id}}
            }
        }
        Button("Add step"){block.items.append(Item())}.buttonStyle(.link)
    }
}
struct Decision:View {
    @Binding var block:Block
    var body:some View{
        TextField("What are you deciding?",text:$block.text).textFieldStyle(.plain).font(.headline)
        Text("Score each option. The first number adds value. The next two subtract from it. Rename columns to suit your decision.").captionStyle()
        let results=block.cells.dropFirst().map{(Double($0[1]) ?? 0)-(Double($0[2]) ?? 0)-(Double($0[3]) ?? 0)}
        ForEach(block.cells.indices,id:\.self){r in
            HStack{
                ForEach(0...3,id:\.self){c in
                    TextField(c==0 ? "Option":"0",text:Binding(get:{block.cells.indices.contains(r) ? block.cells[r][c]:""},set:{if block.cells.indices.contains(r){block.cells[r][c]=$0}}))
                        .textFieldStyle(.roundedBorder).fontWeight(r==0 ? .medium:.regular)
                }
                if r==0 {Text("Total").frame(width:76)}
                else {
                    Text(results[r-1].formatted()).fontWeight(.medium).foregroundStyle(results[r-1]==results.max() ? Color.pine:Color.muted).frame(width:40)
                    Glyph("minus","Remove option"){block.cells.remove(at:r)}
                }
            }
        }
        Button("Add option"){block.cells.append(["","0","0","0"])}.buttonStyle(.link)
    }
}
struct LogBook:View {
    @Binding var block:Block
    @State private var time=Date()
    @State private var note=""
    @State private var number=""
    @State private var filter=""
    @State private var expand=false
    var timeline:Bool{block.kind == .timeline}
    var money:Bool{block.kind == .ledger}
    var entries:[Record] {(block.entries ?? []).filter{filter.isEmpty || $0.note.localizedCaseInsensitiveContains(filter)}.sorted{$0.date>$1.date}}
    var body:some View{
        HStack{
            TextField(block.kind.rawValue,text:$block.text).textFieldStyle(.plain).font(.headline)
            if !timeline {TextField(money ? "Currency":"Units",text:$block.detail).textFieldStyle(.roundedBorder).frame(width:96)}
        }
        if money {
            let total=entries.reduce(0){$0+$1.value}
            Text("Balance   "+total.formatted()+" "+block.detail).font(display(23))
            Text("Use negative amounts for spending and positive amounts for income.").captionStyle()
        } else if !timeline && !entries.isEmpty {
            Chart(entries){record in
                LineMark(x:.value("Time",record.date),y:.value("Value",record.value)).foregroundStyle(Color.pine)
                PointMark(x:.value("Time",record.date),y:.value("Value",record.value)).foregroundStyle(Color.pine)
            }.frame(height:135)
            let average:Double=entries.map{$0.value}.reduce(0,+)/Double(entries.count)
            Text("Average   "+String(format:"%.2f",average)+" "+block.detail).captionStyle()
        }
        HStack{
            DatePicker("",selection:$time,displayedComponents:.date).labelsHidden()
            TextField(timeline ? "Event":"Description",text:$note).textFieldStyle(.roundedBorder)
            if !timeline {TextField("Value",text:$number).textFieldStyle(.roundedBorder).frame(width:88)}
            Button("Log"){
                var items=block.entries ?? []
                items.append(Record(date:time,value:Double(number) ?? 0,note:note))
                block.entries=items;note="";number="";time=Date();filter=""
            }.buttonStyle(Primary()).disabled(timeline ? note.isEmpty:Double(number)?.isFinite != true)
        }
        if (block.entries ?? []).count>4 || !filter.isEmpty {TextField("Filter entries",text:$filter).textFieldStyle(.roundedBorder)}
        ForEach(Array(entries.prefix(expand ? Int.max:6))){e in
            HStack{
                Text(e.date.formatted(date:.abbreviated,time:.omitted)).captionStyle()
                Text(e.note)
                Spacer()
                if !timeline {Text(e.value.formatted()+" "+block.detail).monospacedDigit()}
                Glyph("xmark","Remove entry"){block.entries?.removeAll{$0.id==e.id}}
            }
        }
        if entries.count>6 {Button(expand ? "Show fewer":"Show all"){expand.toggle()}.buttonStyle(.link)}
    }
}
