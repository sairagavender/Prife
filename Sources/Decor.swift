import SwiftUI
import UniformTypeIdentifiers
import ImageIO

enum LocalPhoto {
    static func load(_ url:URL)->Data? {
        guard url.isFileURL,let info=try? url.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey]),info.isRegularFile==true,
              let size=info.fileSize,size<=25_000_000,
              let bytes=try? Data(contentsOf:url),bytes.count<=25_000_000,
              let source=CGImageSourceCreateWithData(bytes as CFData,nil),CGImageSourceGetCount(source)>0,
              NSImage(data:bytes) != nil else{return nil}
        return bytes
    }
    static func choose()->URL? {
        let panel=NSOpenPanel()
        panel.allowedContentTypes=[.image]
        return panel.runModal() == .OK ? panel.url:nil
    }
    static func printBlock(_ data:Data)->Block {
        var b=Block(.print)
        b.photos=[Photo(data:data)]
        return b
    }
}
struct Decor:View {
    @Binding var block:Block
    @State private var hovering=false
    @State private var error=false
    @State private var targeted=false
    @State private var browsing=false
    var painting:Painting? {block.decorArt.flatMap(Painting.init(rawValue:))}
    @ViewBuilder var artActions:some View {
        Button("Art collection…"){browsing=true}
        if painting != nil {
            Menu("Blur"){
                ForEach([0,2,5,9,15],id:\.self){amount in
                    Button(amount==0 ? "Clear":"\(amount) pt"){block.decorBlur=Double(amount)}
                }
            }
            Button("Remove artwork"){block.decorArt=nil;block.decorBlur=nil}
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:6){
            switch block.kind {
            case .sticky:
                VStack(alignment:.leading,spacing:8){
                    HStack{
                        TextField("Title",text:$block.detail).textFieldStyle(.plain).font(.system(size:16,weight:.semibold))
                        Menu{tints}label:{Image(systemName:"paintpalette")}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    }
                    TextField("Leave a note…",text:$block.text,axis:.vertical).textFieldStyle(.plain).font(.system(size:16)).lineLimit(3...)
                }.padding(16).background(tone.opacity(0.16),in:RoundedRectangle(cornerRadius:7))
            case .sticker:
                VStack(spacing:6){
                    IconChooser(value:$block.detail,size:CGFloat(block.target))
                    TextField("Caption",text:$block.text).textFieldStyle(.plain).multilineTextAlignment(.center)
                    if hovering {Slider(value:$block.target,in:24...150,step:2).frame(maxWidth:160).help("Icon size")}
                }.frame(maxWidth:.infinity)
            case .banner:
                let illustrated=painting != nil
                VStack(alignment:.leading,spacing:6){
                    TextField("Your words",text:$block.text,axis:.vertical)
                        .font(display(CGFloat(block.target))).textFieldStyle(.plain)
                        .foregroundStyle(illustrated ? Color.white:tone)
                        .padding(illustrated ? 16:0)
                        .frame(maxWidth:.infinity,minHeight:illustrated ? 96:0,alignment:.bottomLeading)
                        .background{
                            if let painting {
                                ArtCrop(image:painting.image,blur:block.decorBlur ?? 0)
                                    .overlay(LinearGradient(colors:[.black.opacity(0.72),.black.opacity(0.3)],startPoint:.leading,endPoint:.trailing))
                                    .clipShape(RoundedRectangle(cornerRadius:8))
                            }
                        }
                    if hovering || block.text.isEmpty {
                        HStack{
                            Slider(value:$block.target,in:16...84,step:2).frame(maxWidth:165).accessibilityLabel("Type size")
                            if !illustrated {Menu("Color"){tints}.fixedSize()}
                            Menu("Art"){artActions}.fixedSize()
                        }
                    }
                }.contextMenu{artActions}
            case .print:
                if let image=painting?.image ?? block.photos.first.flatMap({NSImage(data:$0.data)}) {
                    Image(nsImage:image).resizable().scaledToFit().blur(radius:block.decorBlur ?? 0).clipShape(RoundedRectangle(cornerRadius:6))
                        .overlay(alignment:.topTrailing){
                            if hovering {Glyph("photo","Replace photo"){choose()}.background(Color.paper,in:Circle()).padding(8)}
                        }.contextMenu{artActions;Button("Choose photo…"){choose()}}
                    if let painting {Text(painting.title+" · "+painting.artist).captionStyle()}
                    TextField("Add a caption",text:$block.text,axis:.vertical).textFieldStyle(.plain)
                }else{
                    VStack(spacing:10){
                        Button{choose()}label:{Label("Choose or drop a photo",systemImage:"photo.badge.plus")}
                        Button("Art collection…"){browsing=true}.buttonStyle(.link)
                    }.frame(maxWidth:.infinity,minHeight:130).background(Color.mist,in:RoundedRectangle(cornerRadius:10))
                }
                if error {Text("Choose a readable image under 25 MB.").foregroundStyle(Color.ember)}
            default:EmptyView()
            }
        }.onHover{hovering=$0}
        .sheet(isPresented:$browsing){
            MuseumPicker(selected:painting){art in
                block.decorArt=art.rawValue
                if block.kind == .print {block.photos=[]}
                error=false
            }
        }
        .overlay(RoundedRectangle(cornerRadius:8).stroke(targeted ? Color.pine:.clear,lineWidth:2))
        .dropDestination(for:URL.self){urls,_ in
            guard block.kind == .print,let u=urls.first else{return false}
            return replace(u)
        }isTargeted:{targeted=$0 && block.kind == .print}
    }
    func choose(){if let u=LocalPhoto.choose(){_ = replace(u)}}
    func replace(_ u:URL)->Bool {
        guard let data=LocalPhoto.load(u) else{error=true;return false}
        block.photos=[Photo(data:data)];block.decorArt=nil;block.decorBlur=nil;error=false;return true
    }
    var tone:Color {
        let n=Int(block.current)
        return n==0 ? Color.pine:palette[n-1]
    }
    @ViewBuilder var tints:some View {
        ForEach(0...6,id:\.self){i in Button(["Accent","Forest","Ocean","Rust","Iris","Lagoon","Orange"][i]){block.current=Double(i)}}
    }
}
struct WallpaperSheet:View {
    @State var value:Backdrop
    @State private var museum=false
    var save:(Backdrop)->Void
    @State private var error=""
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        VStack(alignment:.leading,spacing:15){
            HStack{Text("Board background").font(display(24));Spacer();Glyph("xmark","Cancel"){dismiss()}}
            ZStack{
                Wallpaper(value:value)
                Text("Your board").font(.headline).padding(18).background(Color.surface,in:RoundedRectangle(cornerRadius:10))
            }.frame(height:158).clipShape(RoundedRectangle(cornerRadius:9))
            HStack{
                Button("Plain"){value=Backdrop()}.buttonStyle(SecondaryAction())
                Button("Art collection…"){museum=true}.buttonStyle(SecondaryAction())
                Button("My photo…"){
                    guard let url=LocalPhoto.choose() else{return}
                    if let data=LocalPhoto.load(url){value.photo=data;value.work=nil;error=""}
                    else{error="Choose a readable image under 25 MB."}
                }.buttonStyle(SecondaryAction())
            }
            if let name=value.work,let art=Painting(rawValue:name){Text(art.title+" · "+art.credit).captionStyle()}
            if !error.isEmpty {Text(error).foregroundStyle(Color.ember)}
            ColorPicker("Base color",selection:Binding(get:{value.base.map{Color(hex:$0)} ?? Color.paper},set:{value.base=$0.rgbCode}),supportsOpacity:false)
            HStack{Text("Image strength");Slider(value:$value.strength,in:0.05...1);Text(value.strength.formatted(.percent.precision(.fractionLength(0)))).monospacedDigit()}
            if value.photo != nil || value.work != nil {
                HStack{Text("Blur");Slider(value:Binding(get:{value.blur ?? 0},set:{value.blur=$0}),in:0...18,step:1).accessibilityLabel("Blur");Text("\(Int(value.blur ?? 0)) pt")}
            }
            HStack{Spacer();Button("Apply"){save(value);dismiss()}.buttonStyle(Primary())}
        }.padding(24).frame(width:465).background(Color.paper)
            .sheet(isPresented:$museum){
                MuseumPicker(selected:value.work.flatMap(Painting.init(rawValue:))){art in
                    value.photo=nil;value.work=art.rawValue;error=""
                }
            }
    }
}
struct Wallpaper:View {
    var value:Backdrop
    @State private var photo:NSImage?
    var body:some View {
        GeometryReader{g in
            let art=value.work.flatMap{Painting(rawValue:$0)}?.image
            ZStack{
                value.base.map{Color(hex:$0)} ?? Color.paper
                if let image=art ?? photo {
                    ArtCrop(image:image,blur:value.blur ?? 0).opacity(value.strength)
                }
            }.frame(width:g.size.width,height:g.size.height).clipped()
        }.onChange(of:value.photo,initial:true){_,bytes in photo=bytes.flatMap{NSImage(data:$0)}}
    }
}
