import SwiftUI

struct VaultStage:View {
    @Bindable var s:Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body:some View {
        if s.unlocked {
            Workspace(s:s)
                .overlay{
                    if s.revealing && !reduceMotion {
                        CipherSheet(opening:true).allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                .task(id:s.revealing){
                    guard s.revealing else{return}
                    if !reduceMotion {try? await Task.sleep(for:.milliseconds(840))}
                    if !Task.isCancelled {s.revealing=false}
                }
        }else if !s.exists {
            Gate(s:s)
        }else if s.prompting {
            Gate(s:s).overlay(alignment:.topTrailing){
                Glyph("xmark","Hide key entry"){s.concealPrompt()}.keyboardShortcut(.cancelAction).padding(25)
            }
        }else {
            LockedScene(s:s)
        }
    }
}

struct LockedScene:View {
    var s:Store
    @AppStorage("hideUnlockButton") private var hidden=false
    var body:some View {
        ZStack(alignment:.topLeading){
            CipherSheet(opening:false).accessibilityHidden(true)
                .contentShape(Rectangle()).onTapGesture(count:2){s.requestKey()}
            HStack{
                Button{s.requestKey()}label:{
                    HStack(spacing:8){
                        Image(systemName:"leaf.fill").font(.title2)
                        Text("Prife").font(.custom("Georgia",size:26))
                    }.foregroundStyle(Color(hex:0x194A3D)).contentShape(Rectangle())
                }.buttonStyle(.plain).keyboardShortcut(.return,modifiers:[]).accessibilityLabel("Enter vault key")
                Spacer()
                if !hidden {
                    Button{s.requestKey()}label:{Label("Unlock",systemImage:"lock.open")}.buttonStyle(Primary())
                }
            }.padding(.horizontal,25).padding(.top,43)
        }
    }
}

/// This view receives no vault data. It typesets invented lines and shuffles a public print.
/// The closing animation starts after the workspace has been removed.
struct CipherSheet:View {
    let opening:Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var start=Date()
    @State private var finished=false
    @State private var seed=Int.random(in:0...99999)
    static let alphabet=Array("abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ123456789·∆≡/{}=+%&*@?!")
    static let paper=Color(hex:0xF7F7F2)
    static let ink=Color(hex:0x253E38)
    var body:some View {
        TimelineView(.animation(minimumInterval:1/24.0,paused:finished || reduced)){clock in
            let t=reduced || finished ? 1.0:min(1,max(0,clock.date.timeIntervalSince(start)/0.78))
            let phase=Int(t*17)
            Canvas{ctx,size in
                draw(in:&ctx,size:size,phase:phase)
            }.background(Self.paper)
                .mask{
                    if opening {
                        let edge=2.5*t-0.7
                        LinearGradient(colors:[.clear,.white],startPoint:UnitPoint(x:0.5,y:edge-1),endPoint:UnitPoint(x:0.5,y:edge))
                    }else{Color.white}
                }.opacity(opening ? 1-pow(t,3):1)
        }.task{
            guard !reduced else{return}
            try? await Task.sleep(for:.milliseconds(800))
            if !Task.isCancelled {finished=true}
        }
    }
    func draw(in ctx:inout GraphicsContext,size:CGSize,phase:Int){
        let rail=224.0, margin=54.0
        let width=min(826,size.width-rail-2*margin)
        let x=rail+(size.width-rail-width)/2
        func rect(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color,_ radius:Double=0){
            ctx.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:radius),with:.color(color))
        }
        func line(_ x:Double,_ y:Double,_ count:Int,_ font:Double,_ opacity:Double){
            var value=seed+Int(y*159)+phase*337
            var str=""
            var word=0
            for _ in 0..<max(0,count) {
                value=(value*48271)%2147483647
                if word>2 && (word>8 || value%5==0){str.append(" ");word=0}
                else{str.append(Self.alphabet[value%Self.alphabet.count]);word+=1}
            }
            let text=Text(verbatim:str).font(.system(size:font,design:.monospaced)).foregroundColor(Self.ink.opacity(opacity))
            let settling=opening ? 1.0:min(1.0,Double(phase)/10)
            if settling<1 {
                let w=Double(count)*font*0.58
                rect(x,y-font*0.36,w,font*0.72,Self.ink.opacity(0.12*(1-settling)),4)
            }
            ctx.draw(text,at:CGPoint(x:x,y:y),anchor:.leading)
        }
        rect(0,0,rail,size.height,Color(hex:0xE8ECE5))
        for n in 0..<max(0,Int((size.height-130)/37)){
            let y=124.0+Double(n)*37
            if n==1 {rect(14,y-16,196,33,Self.ink.opacity(0.08),8)}
            rect(25,y-6,12,12,Self.ink.opacity(0.2),3)
            line(50,y,5+(n*17+seed)%12,13,0.6)
        }
        line(x,117,12,37,0.85)
        line(x+width-136,122,16,12,0.58)
        let mosaic=CGRect(x:x,y:163,width:width,height:152)
        let art=ctx.resolve(Image(nsImage:Painting.water.thumbnail))
        ctx.drawLayer{layer in
            layer.clip(to:Path(roundedRect:mosaic,cornerRadius:14))
            layer.opacity=0.74
            let cell=width/26
            for j in 0..<7 {
                for i in 0..<26 {
                    let index=(seed+phase*97+j*131+i*47+i*j*37)%443
                    let a=x+Double(i)*cell,b=163.0+Double(j)*22
                    var tile=layer
                    tile.clip(to:Path(CGRect(x:a,y:b,width:cell+0.6,height:22.6)))
                    // The paint scatters on lock and assembles as the authenticated page appears.
                    let step=opening ? 17-phase:phase
                    if step*10>(i*9+j*31+seed)%148 {
                        tile.draw(art,in:CGRect(x:a-Double(index%19)*16,y:b-Double(index/19)*13,width:352,height:342))
                    }else{
                        tile.draw(art,in:CGRect(x:x,y:b-Double(j)*22-width*0.38,width:width,height:width))
                    }
                }
            }
        }
        let length=Int(width/10)
        for n in 0..<max(0,Int((size.height-300)/30)){
            let y=361.0+Double(n)*30
            if n%6==5 {continue}
            let count=n%6==4 ? length/2:length-(n*11+seed)%9
            line(x,y,count,15,0.52)
        }
    }
}
