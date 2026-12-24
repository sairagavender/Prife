import SwiftUI

extension Color {
    var rgbCode:Int {
        guard let c=NSColor(self).usingColorSpace(.sRGB) else{return 0}
        func byte(_ v:CGFloat)->Int {Int((min(1,max(0,v))*255).rounded())}
        return (byte(c.redComponent)<<16)+(byte(c.greenComponent)<<8)+byte(c.blueComponent)
    }
}
struct ThemesPanel:View {
    @Binding var opts:Options
    @State private var draft:Theme?
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            HStack{
                Text("Themes").font(.headline)
                Spacer()
                Button{edit(nil)}label:{Label("Create theme",systemImage:"plus")}.buttonStyle(.link)
            }
            LazyVGrid(columns:[GridItem(.adaptive(minimum:92),spacing:10)],spacing:12){
                ForEach(Theme.presets.indices,id:\.self){i in
                    let t=Theme.presets[i]
                    Button{
                        opts.custom=nil;opts.accent=0;opts.accentOverride=nil;opts.appearance=i
                    }label:{Swatch(theme:t,selected:opts.custom==nil && opts.appearance==i)}.buttonStyle(.plain)
                }
                ForEach(opts.saved ?? []){t in
                    Button{apply(t)}label:{Swatch(theme:t,selected:opts.custom?.id==t.id)}.buttonStyle(.plain)
                        .contextMenu{
                            Button("Edit"){edit(t)}
                            Button("Duplicate"){var copy=t;copy.id=UUID();copy.name+=" copy";draft=copy}
                            Button("Remove theme",role:.destructive){
                                if opts.custom?.id==t.id {opts.custom=nil;opts.accentOverride=nil}
                                opts.saved?.removeAll{$0.id==t.id}
                            }
                        }
                }
            }
            HStack{
                Text(opts.theme.name).lineLimit(1).captionStyle()
                if opts.custom != nil {Button("Edit theme"){edit(opts.custom)}.buttonStyle(.link)}
                Spacer()
                Text("Accent").captionStyle()
                ForEach(0..<8,id:\.self){i in
                    let rgb=opts.swatch(i)
                    Button{opts.accentOverride=rgb}label:{
                        Circle().fill(Color(hex:rgb)).frame(width:23,height:23)
                            .overlay{if opts.theme.accent==rgb{Image(systemName:"checkmark").font(.caption).foregroundStyle(Color.onAccent)}}
                    }.accessibilityLabel(["Pine","Blue","Rust","Plum","Rose","Graphite","Gold","Teal"][i])
                }
            }
            Divider()
            Picker("Heading style",selection:$opts.heading){
                Text("Serif").tag(0);Text("Sans").tag(1);Text("Rounded").tag(2);Text("Mono").tag(3)
            }.pickerStyle(.segmented).onChange(of:opts.heading){_,_ in opts.headingFamily=nil}
            FontChooser(title:"Headings",family:$opts.headingFamily)
            FontChooser(title:"New writing",family:$opts.writingFamily)
            Text("An afternoon in the studio").font(display(25)).lineLimit(1).minimumScaleFactor(0.7)
        }.sheet(item:$draft){theme in
            ThemeEditor(value:theme){t in
                var list=opts.saved ?? []
                if let i=list.firstIndex(where:{$0.id==t.id}) {list[i]=t}else{list.append(t)}
                opts.saved=list;apply(t);draft=nil
            }
        }
    }
    func edit(_ saved:Theme?){
        var t=saved ?? opts.theme
        if saved==nil {t.id=UUID();t.name="My theme"}
        t.accent=opts.theme.accent
        if let saved,saved.id != opts.custom?.id {t=saved}
        else {t.titleFont=opts.headingFamily;t.bodyFont=opts.writingFamily;t.bodySize=opts.writingSize}
        draft=t
    }
    func apply(_ value:Theme){
        opts.custom=value;opts.accent=0;opts.accentOverride=nil
        opts.headingFamily=value.titleFont;opts.writingFamily=value.bodyFont
        if let size=value.bodySize{opts.writingSize=size}
    }
}
struct Swatch:View {
    let theme:Theme
    let selected:Bool
    var body:some View {
        VStack(spacing:5){
            HStack(spacing:0){
                Color(hex:theme.rail).frame(width:21)
                ZStack{
                    Color(hex:theme.paper)
                    Text("Aa").font(.custom("Georgia",size:22)).foregroundStyle(Color(hex:theme.ink))
                    Circle().fill(Color(hex:theme.accent)).frame(width:10,height:10).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottomTrailing).padding(6)
                }
            }.frame(height:49).clipShape(RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).stroke(selected ? Color.pine:Color.rule,lineWidth:selected ? 2:1))
            Text(theme.name).lineLimit(1).captionStyle()
        }.contentShape(Rectangle())
    }
}
struct ThemeEditor:View {
    @Environment(\.dismiss) var dismiss
    @State var value:Theme
    var save:(Theme)->Void
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            HStack{
                TextField("Theme name",text:$value.name).font(display(25)).textFieldStyle(.plain)
                Glyph("xmark","Cancel"){dismiss()}
            }
            HStack(spacing:0){
                VStack(alignment:.leading,spacing:10){
                    Text("Prife").font(display(18))
                    Label("Today",systemImage:"sun.max").foregroundStyle(Color(hex:value.accent))
                    Label("Pages",systemImage:"square.stack")
                }.frame(width:125,height:125).background(Color(hex:value.rail))
                VStack(alignment:.leading,spacing:12){
                    Text("Quiet hours").font(.custom(value.titleFont ?? "Georgia",size:25))
                    Text("A page of my own").font(.custom(value.bodyFont ?? "Helvetica Neue",size:CGFloat(value.bodySize ?? 16))).padding(10).background(Color(hex:value.panel),in:RoundedRectangle(cornerRadius:6))
                }.frame(maxWidth:.infinity).frame(height:125).background(Color(hex:value.paper))
            }.foregroundStyle(Color(hex:value.ink)).clipShape(RoundedRectangle(cornerRadius:12))
            HStack{color("Paper",$value.paper);Spacer();color("Sidebar",$value.rail)}
            HStack{color("Cards",$value.panel);Spacer();color("Accent",$value.accent)}
            FontChooser(title:"Headings",family:$value.titleFont)
            FontChooser(title:"New writing",family:$value.bodyFont)
            Stepper("Size · \(value.bodySize ?? 16) pt",value:Binding(get:{value.bodySize ?? 16},set:{value.bodySize=$0}),in:12...30)
            if !value.legible {Text("Increase contrast between the accent, text and backgrounds. Text switches automatically with the paper color.").foregroundStyle(Color.ember).fixedSize(horizontal:false,vertical:true)}
            HStack{
                Button("Cancel"){dismiss()}.buttonStyle(SecondaryAction())
                Spacer()
                Button("Save and apply"){save(value)}.buttonStyle(Primary()).disabled(!value.legible || value.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
        }.padding(26).frame(width:550).background(Color.paper)
    }
    func color(_ label:String,_ rgb:Binding<Int>)->some View {
        HStack(spacing:6){
            ColorPicker(label,selection:Binding(get:{Color(hex:rgb.wrappedValue)},set:{rgb.wrappedValue=$0.rgbCode}),supportsOpacity:false)
            Spacer()
            HexField(rgb:rgb)
        }.frame(width:225)
    }
}
struct HexField:View {
    @Binding var rgb:Int
    @State private var draft=""
    @FocusState private var active:Bool
    var body:some View {
        TextField("RRGGBB",text:$draft).textFieldStyle(.roundedBorder).font(.system(.body,design:.monospaced)).frame(width:78).focused($active)
            .onChange(of:rgb,initial:true){_,v in if !active{draft=String(format:"%06X",v)}}
            .onChange(of:draft){_,v in
                let clean=v.replacingOccurrences(of:"#",with:"")
                if clean.count==6,clean.allSatisfy({$0.isHexDigit}),let code=Int(clean,radix:16){rgb=code}
            }.onChange(of:active){_,v in if !v{draft=String(format:"%06X",rgb)}}.onSubmit{active=false}
    }
}

struct FontChooser:View {
    var title:String
    @Binding var family:String?
    @State private var open=false
    var body:some View {
        HStack{
            Text(title)
            Spacer()
            Button{open=true}label:{
                Label(family ?? "Use default",systemImage:"textformat").lineLimit(1)
            }.buttonStyle(.link)
            if family != nil {Glyph("arrow.counterclockwise","Reset font"){family=nil}}
        }.popover(isPresented:$open){FontList{n in family=n;open=false}}
    }
}
struct FontList:View {
    @State private var find=""
    @State private var fonts=NSFontManager.shared.availableFontFamilies.sorted()
    var pick:(String)->Void
    var body:some View {
        VStack(alignment:.leading){
            TextField("Search installed fonts",text:$find).textFieldStyle(.roundedBorder)
            ScrollView{
                LazyVStack(alignment:.leading,spacing:3){
                    ForEach(fonts.filter{find.isEmpty || $0.localizedCaseInsensitiveContains(find)},id:\.self){name in
                        Button{pick(name)}label:{
                            HStack{Text("Aa").font(.custom(name,size:20)).frame(width:54);Text(name);Spacer()}.padding(5).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
            }
        }.padding(15).frame(width:320,height:360)
    }
}
