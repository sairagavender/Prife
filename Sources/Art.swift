import SwiftUI
import ImageIO

enum Painting:String,CaseIterable,Identifiable {
    case water="Water",wood="Wood",wheat="436535",iris="436528",roses="436534",harvest="435809"
    case wave="45434",oaks="11227",storm="11130",calm="436005",letter="Vermeer",reader="Fragonard"
    var id:String{rawValue}
    private var metadata:(String,String,String) {
        switch self {
        case .water:return ("Water Lilies","Claude Monet","Art Institute of Chicago")
        case .wood:return ("Morning in a Pine Forest","Ivan Shishkin & Konstantin Savitsky","Tretyakov Gallery")
        case .wheat:return ("Wheat Field with Cypresses","Vincent van Gogh","The Met")
        case .iris:return ("Irises","Vincent van Gogh","The Met")
        case .roses:return ("Roses","Vincent van Gogh","The Met")
        case .harvest:return ("The Harvesters","Pieter Bruegel the Elder","The Met")
        case .wave:return ("Under the Wave off Kanagawa","Katsushika Hokusai","The Met")
        case .oaks:return ("Autumn Oaks","George Inness","The Met")
        case .storm:return ("Northeaster","Winslow Homer","The Met")
        case .calm:return ("The Calm Sea","Gustave Courbet","The Met")
        case .letter:return ("Woman Reading a Letter","Johannes Vermeer","Rijksmuseum")
        case .reader:return ("Young Girl Reading","Jean Honoré Fragonard","National Gallery of Art")
        }
    }
    var title:String{metadata.0}
    var artist:String{metadata.1}
    var credit:String{artist+"  ·  "+metadata.2}
    private static let cache:NSCache<NSString,NSImage> = {
        let c=NSCache<NSString,NSImage>()
        c.totalCostLimit=88*1024*1024
        return c
    }()
    // Only public museum artwork enters this cache. Bound decode size even for large originals.
    func render(_ pixels:Int)->NSImage {
        let name="\(rawValue)-\(pixels)" as NSString
        if let cached=Self.cache.object(forKey:name){return cached}
        let url=Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/"+rawValue+".jpg")
        let options:[CFString:Any]=[kCGImageSourceCreateThumbnailFromImageAlways:true,
                                    kCGImageSourceThumbnailMaxPixelSize:pixels,
                                    kCGImageSourceCreateThumbnailWithTransform:true]
        guard let source=CGImageSourceCreateWithURL(url as CFURL,nil),
              let cg=CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary) else{return NSImage()}
        let result=NSImage(cgImage:cg,size:.zero)
        Self.cache.setObject(result,forKey:name,cost:cg.bytesPerRow*cg.height)
        return result
    }
    var image:NSImage{render(2130)}
    var thumbnail:NSImage{render(480)}
    var next:Painting{Self.allCases[((Self.allCases.firstIndex(of:self) ?? 0)+1)%Self.allCases.count]}
}

struct ArtCrop:View {
    var image:NSImage
    var blur=0.0
    var focus=0.5
    var body:some View {
        GeometryReader{g in
            let bleed=blur*2
            let w=g.size.width+2*bleed,h=g.size.height+2*bleed
            let ratio=max(1,image.size.width)/max(1,image.size.height)
            let height=max(h,w/ratio)
            Image(nsImage:image).resizable().frame(width:height*ratio,height:height)
                .offset(x:(w-height*ratio)/2-bleed,y:(h-height)*focus-bleed)
                .frame(width:g.size.width,height:g.size.height,alignment:.topLeading)
                .blur(radius:blur).clipped()
        }.accessibilityHidden(true).allowsHitTesting(false)
    }
}

struct MuseumPicker:View {
    var selected:Painting?
    var choose:(Painting)->Void
    @Environment(\.dismiss) private var dismiss
    @State private var search=""
    var results:[Painting]{
        Painting.allCases.filter{search.isEmpty || ($0.title+" "+$0.credit).localizedCaseInsensitiveContains(search)}
    }
    var body:some View {
        VStack(spacing:16){
            HStack{
                Text("Art collection").font(display(27))
                Spacer()
                TextField("Title, artist or museum",text:$search).textFieldStyle(.roundedBorder).frame(width:216)
                Glyph("xmark","Close collection"){dismiss()}.keyboardShortcut(.cancelAction)
            }
            ScrollView{
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:17),count:3),spacing:20){
                    ForEach(results){art in
                        Button{
                            choose(art);dismiss()
                        }label:{
                            VStack(alignment:.leading,spacing:4){
                                ArtCrop(image:art.thumbnail).frame(height:119)
                                    .clipShape(RoundedRectangle(cornerRadius:7))
                                    .overlay(alignment:.topTrailing){
                                        if art==selected {Image(systemName:"checkmark.circle.fill").symbolRenderingMode(.palette).foregroundStyle(.black,.white).font(.title2).padding(7)}
                                    }.padding(.bottom,4)
                                Text(art.title).font(.system(size:13,weight:.medium)).lineLimit(1)
                                Text(art.artist).captionStyle().lineLimit(1)
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain).help(art.title+" · "+art.credit)
                    }
                }.padding(.trailing,8)
                if results.isEmpty {Text("No matching works").foregroundStyle(Color.muted).padding(36)}
            }
        }.padding(24).frame(width:752,height:544).foregroundStyle(Color.ink).background(Color.paper)
    }
}

struct GalleryCard:View {
    @State private var art:Painting = .letter
    @State private var choosing=false
    var body:some View{
        VStack(alignment:.leading,spacing:8){
            Image(nsImage:art.image).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius:7))
            HStack{
                VStack(alignment:.leading){Text(art.title).font(display(16));Text(art.credit).captionStyle()}
                Spacer()
                Glyph("square.grid.2x2","Art collection"){choosing=true}
                Glyph("arrow.right","Next painting"){art=art.next}
            }
        }.sheet(isPresented:$choosing){MuseumPicker(selected:art){art=$0}}
    }
}
struct ArtPanel:View {
    @AppStorage("publicGallerySelection") private var art:Painting = .water
    @State private var choosing=false
    var size:CGSize
    var body:some View{
        ZStack(alignment:.bottomLeading){
            Image(nsImage:art.image).resizable().scaledToFill().frame(width:size.width,height:size.height).clipped()
            LinearGradient(colors:[.clear,.black.opacity(0.76)],startPoint:.top,endPoint:.bottom).frame(height:225)
            VStack(alignment:.leading,spacing:14){
                HStack(spacing:11){
                    Image(systemName:"leaf.fill").font(.system(size:32))
                    Text("Prife").font(display(50)).tracking(-2)
                }
                HStack{
                    VStack(alignment:.leading,spacing:4){
                        Text(art.title).font(.system(size:14,weight:.medium))
                        Text(art.credit).font(.system(size:12)).foregroundStyle(.white.opacity(0.8)).lineLimit(2)
                    }
                    Spacer()
                    Button{choosing=true}label:{
                        Image(systemName:"square.grid.2x2").font(.system(size:14,weight:.medium)).frame(width:34,height:34).background(.white.opacity(0.16),in:Circle())
                    }.buttonStyle(.plain).help("Change artwork").accessibilityLabel("Change artwork")
                }
            }.foregroundStyle(.white).padding(.horizontal,34).padding(.bottom,33)
        }.frame(width:size.width,height:size.height).clipped().sheet(isPresented:$choosing){MuseumPicker(selected:art){art=$0}}
    }
}
