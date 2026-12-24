import SwiftUI

struct Pattern:View {
    @Binding var value:String
    var size:CGFloat=164
    let letters=Array("ABCDEFGHIJKLMNOP")
    var body:some View {
        let step=size/4
        VStack(spacing:4){
            ZStack(alignment:.topLeading) {
                ForEach(0..<16,id:\.self){i in
                    let dot=letters[i]
                    Button {if !value.contains(dot){value.append(dot)}} label:{
                        Circle().fill(value.contains(dot) ? Color.pine : Color.muted.opacity(0.4)).frame(width:12,height:12).frame(width:step,height:step).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("Dot \(i+1)").position(x:(CGFloat(i%4)+0.5)*step,y:(CGFloat(i/4)+0.5)*step)
                }
            }.frame(width:size,height:size).contentShape(Rectangle())
                .simultaneousGesture(DragGesture(minimumDistance:0).onChanged{e in
                    let x=e.location.x/step,y=e.location.y/step
                    guard x>=0,y>=0,x<4,y<4,abs(x.rounded(.down)+0.5-x)<0.38,abs(y.rounded(.down)+0.5-y)<0.38 else{return}
                    let dot=letters[Int(y)*4+Int(x)]
                    if !value.contains(dot){value.append(dot)}
                })
            HStack{Text("\(value.count) dots").captionStyle();Button("Reset"){value=""}.buttonStyle(.link)}
        }
    }
}
struct Gate:View {
    @Bindable var s:Store
    var changing=false
    @State private var choice:Method = .password
    @State private var input=KeyInput()
    @State private var previous:String?
    @State private var first:String?
    @State private var show=false
    @State private var choosing=false
    @State private var busy=false
    @FocusState private var focus:Int?
    var verifying:Bool {changing && previous==nil}
    var create:Bool {changing ? !verifying:!s.exists}
    var mode:Method {create ? choice:s.method}
    var body:some View {
        if changing {
            VStack{ScrollView{form.padding(.horizontal,6)};Button("Cancel"){s.error="";s.changing=false}.buttonStyle(.link)}
                .padding(28).frame(width:490,height:580).background(Color.paper)
        }else{
            GeometryReader{g in
                HStack(spacing:0){
                    ArtPanel(size:CGSize(width:g.size.width*0.448,height:g.size.height))
                    ScrollView{
                        VStack{form}.frame(maxWidth:394).padding(.horizontal,36).padding(.vertical,26)
                            .frame(maxWidth:.infinity,minHeight:g.size.height)
                    }
                }
            }
        }
    }
    var headline:String {
        if verifying {return "Verify current key"}
        if changing {return "Choose a new key"}
        return create ? "Create your vault":"Welcome back"
    }
    var form:some View {
        VStack(alignment:.leading,spacing:0){
            if !changing {
                Image(systemName:create ? "lock.shield":"lock").font(.system(size:25,weight:.medium)).foregroundStyle(Color.pine).padding(.bottom,15)
            }
            Text(headline).font(display(38)).tracking(-1.1)
            Text(create ? "Your pages and files are encrypted on this Mac." : "Enter your current key to continue.")
                .font(.system(size:15)).foregroundStyle(Color.muted).padding(.top,9).padding(.bottom,23)
            if create {picker}
            if mode.staged {
                HStack{
                    Text(first != nil ? "Confirm "+mode.title.lowercased():mode.title).font(.system(size:14,weight:.semibold))
                    Spacer()
                    if first != nil {Button("Start over"){reset()}.buttonStyle(.link)}
                }.padding(.bottom,6)
                if create && first==nil {Text(mode.hint).captionStyle().padding(.bottom,9)}
            }
            fields
            if !s.error.isEmpty {
                Text(s.error).font(.system(size:12)).foregroundStyle(Color.red).fixedSize(horizontal:false,vertical:true).padding(.bottom,8)
            }
            if create {
                HStack(alignment:.top,spacing:8){
                    Image(systemName:"info.circle")
                    Text(warning).fixedSize(horizontal:false,vertical:true)
                }.font(.system(size:12.5)).foregroundStyle(Color.muted).padding(.top,3).padding(.bottom,18)
            }
            Button(action:submit){
                HStack(spacing:9){
                    Text(busy ? "Please wait…" : verifying || (create && mode.staged && first==nil) ? "Continue" : changing ? "Update key" : create ? "Create vault":"Unlock vault")
                    Image(systemName:"arrow.right")
                }
            }.buttonStyle(Primary(full:true)).disabled(busy)
            if create && !changing {
                Button("Explore with sample pages"){s.explore()}.buttonStyle(.plain).foregroundStyle(Color.pine).font(.system(size:13,weight:.medium)).frame(maxWidth:.infinity).padding(.top,19).help("Temporary preview. Changes are discarded when you exit.")
            }
        }.task{
            // Wait for the secure field to join the window after replacing the locked view.
            try? await Task.sleep(for:.milliseconds(65))
            if !Task.isCancelled && focus==nil {focus=1}
        }
    }
    var picker:some View {
        Button{choosing=true}label:{
            HStack(spacing:10){
                Image(systemName:mode.icon).font(.system(size:16)).frame(width:22)
                Text(mode.title).font(.system(size:14,weight:.semibold))
                Spacer()
                Text("Change method").font(.system(size:12))
                Image(systemName:"chevron.up.chevron.down").font(.caption)
            }.padding(.horizontal,14).frame(height:43).background(Color.mist,in:RoundedRectangle(cornerRadius:9))
                .foregroundStyle(Color.pine).contentShape(Rectangle())
        }.buttonStyle(.plain).padding(.bottom,18).help("Choose from 10 ways to unlock")
            .accessibilityLabel("Unlock method · "+mode.title)
            .popover(isPresented:$choosing){
                VStack(alignment:.leading,spacing:10){
                    Text("Unlock method").font(display(21))
                    Text("Choose one key for this vault.").captionStyle()
                    Divider()
                    methodButton(.password);methodButton(.words);methodButton(.pin)
                    Divider()
                    methodButton(.pattern);methodButton(.symbols);methodButton(.emoji);methodButton(.colors)
                    Divider()
                    methodButton(.paired);methodButton(.file);methodButton(.combined)
                }.padding(20).frame(width:310)
            }
    }
    func methodButton(_ m:Method)->some View{
        Button{choice=m;reset();choosing=false}label:{
            HStack(spacing:10){
                Image(systemName:m.icon).frame(width:20)
                Text(m.title)
                Spacer()
                if m==choice {Image(systemName:"checkmark")}
            }.frame(height:22).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(m==choice ? Color.pine:Color.ink)
    }
    var warning:String {
        if mode.usesFile {return mode == .combined ? "Keep the file separate from your vault. Losing the file or password locks you out permanently.":"Anyone with this file can unlock the vault. Keep a separate safe copy. A lost key can’t be recovered."}
        return (mode.visual || mode == .pin ? "A random passphrase is safer. ":"")+"If you forget this key, your vault can’t be recovered."
    }
    @ViewBuilder var fields:some View {
        if mode.usesFile {
            KeyFilePicker(key:$input.file,canGenerate:create && first==nil,message:$s.error).padding(.bottom,12)
        }
        if mode == .pattern || mode == .paired {
            if mode == .paired {entry("PIN","6 or more digits",$input.text,1)}
            Pattern(value:$input.sequence,size:mode == .paired ? 136:164).frame(maxWidth:.infinity).padding(.bottom,14)
        }else if mode.visual {
            SequenceInput(mode:mode,sequence:$input.sequence).padding(.bottom,14)
        }else if mode != .file {
            if create && mode == .words {
                Button{if let phrase=WordBank.generate(){input.text=phrase;input.repeated="";show=true;focus=2}else{s.error="Word list unavailable. Enter your own phrase."}}label:{Label("Suggest six random words",systemImage:"dice")}.buttonStyle(.link).padding(.bottom,10)
            }
            let name=mode == .combined ? "Password":mode.title
            entry(name,create ? (mode == .combined ? Method.password.hint:mode.hint):"Enter your "+name.lowercased(),$input.text,1)
            if create && !mode.staged {entry("Confirm "+(mode == .pin ? "PIN":name.lowercased()),"Enter again",$input.repeated,2)}
        }
    }
    func entry(_ title:String,_ prompt:String,_ val:Binding<String>,_ id:Int)->some View {
        VStack(alignment:.leading,spacing:7){
            Text(title).font(.system(size:13,weight:.medium))
            HStack{
                Group{
                    if show && id==1 {TextField(prompt,text:val,axis:.vertical).lineLimit(1...4)}
                    else {SecureField(prompt,text:val)}
                }.textFieldStyle(.plain).font(.system(size:15)).focused($focus,equals:id).onSubmit{
                    if id==1 && create && !mode.staged {focus=2} else {submit()}
                }
                if id==1 {Glyph(show ? "eye.slash":"eye",show ? "Hide":"Show"){show.toggle();focus=1}.foregroundStyle(Color.muted)}
            }.padding(.horizontal,13).padding(.vertical,7).frame(minHeight:45).background(Color.surface,in:RoundedRectangle(cornerRadius:9))
                .overlay(RoundedRectangle(cornerRadius:9).stroke(focus==id ? Color.pine.opacity(0.8):Color.ink.opacity(0.2)))
        }.padding(.bottom,15)
    }
    func reset(){input=KeyInput();first=nil;s.error="";show=false;focus=1}
    func submit(){
        guard !busy else{return}
        s.error=""
        let secret=input.value(for:mode)
        if mode.usesFile && input.file.isEmpty {s.error="Select your key file.";return}
        if verifying {
            if s.verify(secret){previous=secret;reset()}else{input=KeyInput()}
            return
        }
        if create {
            guard mode.valid(secret) else{s.error=mode.hint+".";return}
            if mode.staged && first==nil {first=secret;input=KeyInput();show=false;focus=1;return}
            guard secret==(first ?? input.repeated) else{
                s.error="The entries don’t match. Try the confirmation again."
                if mode.staged {input=KeyInput()}else{input.repeated="";focus=2}
                return
            }
        }
        busy=true
        s.enter(secret,using:mode,old:previous)
        busy=false
        if !s.error.isEmpty && mode.staged {input=KeyInput()}
    }
}
