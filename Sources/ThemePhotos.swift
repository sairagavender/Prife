import SwiftUI
import UniformTypeIdentifiers
import ImageIO

extension ThemePhoto {
    static let allowed:[UTType]=[.jpeg,.png,.heic]
    static func read(_ url:URL)->ThemePhoto? {
        guard let data=LocalPhoto.load(url),
              let source=CGImageSourceCreateWithData(data as CFData,nil),
              let sourceType=CGImageSourceGetType(source),
              allowed.contains(where:{$0.identifier == sourceType as String}),
              let fields=CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [CFString:Any],
              let width=fields[kCGImagePropertyPixelWidth] as? Int,width>0,
              let height=fields[kCGImagePropertyPixelHeight] as? Int,height>0 else{return nil}
        let swap=(5...8).contains(fields[kCGImagePropertyOrientation] as? Int ?? 1)
        let photo=ThemePhoto(id:UUID(),data:data,width:swap ? height:width,height:swap ? width:height)
        guard photo.decode(limit:128) != nil else{return nil}
        return photo
    }

    func decode(limit:Int)->NSImage? {
        // The view owns its decoded copy. Never add private photos to the museum artwork cache.
        guard let source=CGImageSourceCreateWithData(data as CFData,nil) else{return nil}
        let options:[CFString:Any]=[kCGImageSourceCreateThumbnailFromImageAlways:true,
                                    kCGImageSourceThumbnailMaxPixelSize:limit,
                                    kCGImageSourceCreateThumbnailWithTransform:true]
        guard let frame=CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary) else{return nil}
        return NSImage(cgImage:frame,size:.zero)
    }
}

struct PrivateArt:View {
    let photo:ThemePhoto
    var blur:Double
    var focus=0.5
    var limit=3200
    @State private var image:NSImage?
    var body:some View {
        Group{
            if let image {ArtCrop(image:image,blur:blur,focus:focus)}
            else {Color.mist}
        }.onChange(of:photo.id,initial:true){_,_ in image=photo.decode(limit:limit)}
    }
}

struct PhotoImport:View {
    let photo:ThemePhoto?
    let width:Int
    let height:Int
    var use:(ThemePhoto?)->Void
    @State private var problem=false
    var body:some View {
        VStack(alignment:.leading,spacing:6){
            HStack(spacing:10){
                Button(action:choose){
                    Label(photo == nil ? "Choose image…":"Replace image…",systemImage:"photo")
                }.buttonStyle(SecondaryAction())
                if let photo {
                    Text(photo.dimensions).captionStyle()
                    Button("Remove"){problem=false;use(nil)}.buttonStyle(.link)
                }
            }
            Text("For Retina sharpness, use at least \(width) × \(height) px. JPEG, PNG or HEIC up to 25 MB.")
                .captionStyle().fixedSize(horizontal:false,vertical:true)
            if let photo,!photo.covers(width,height){
                Text("This image may look soft at full size.").font(.caption).foregroundStyle(Color.ember)
            }
            if problem {
                Text("Couldn’t load the image. Choose a supported file up to 25 MB.").font(.caption).foregroundStyle(Color.ember)
            }
        }
    }
    func choose(){
        let s=Store.shared
        let session=s.generation
        let picker=NSOpenPanel()
        picker.allowedContentTypes=ThemePhoto.allowed
        picker.message="Use at least \(width) × \(height) px for Retina sharpness. Maximum 25 MB."
        guard picker.runModal() == .OK,let url=picker.url,s.unlocked,s.generation==session else{return}
        guard let photo=ThemePhoto.read(url) else{problem=true;return}
        problem=false
        use(photo)
    }
}

struct WallpaperControls:View {
    @Binding var opts:Options
    var body:some View {
        VStack(alignment:.leading,spacing:12){
            Text("Workspace background").font(.headline)
            PhotoImport(photo:opts.wallpaper?.photo,width:2880,height:1800){image in
                if let image {
                    if opts.wallpaper==nil {opts.wallpaper=ThemeWallpaper(photo:image)}
                    else{opts.wallpaper?.photo=image}
                }else{opts.wallpaper=nil}
            }
            if let current=opts.wallpaper {
                PrivateArt(photo:current.photo,blur:current.blur,limit:960)
                    .frame(height:120).clipShape(RoundedRectangle(cornerRadius:9))
                Grid(alignment:.leading,horizontalSpacing:12){
                    GridRow{
                        Text("Strength")
                        Slider(value:Binding(get:{opts.wallpaper?.strength ?? 0.16},set:{opts.wallpaper?.strength=$0}),in:0.03...0.32).accessibilityLabel("Background strength")
                        Text("\(Int((current.strength*100).rounded()))%")
                    }
                    GridRow{
                        Text("Blur")
                        Slider(value:Binding(get:{opts.wallpaper?.blur ?? 6},set:{opts.wallpaper?.blur=$0}),in:0...24,step:1).accessibilityLabel("Background blur")
                        Text("\(Int(current.blur)) pt")
                    }
                }.monospacedDigit()
            }
            Text("Your images stay in the vault. The sign-in screen only uses public artwork.")
                .captionStyle().fixedSize(horizontal:false,vertical:true)
        }
    }
}

struct BannerImage:View {
    var opts:Options
    var photo:ThemePhoto? {opts.family == .customize ? opts.banner.photo:nil}
    var body:some View {
        if let photo {
            PrivateArt(photo:photo,blur:opts.banner.blur,focus:opts.banner.focus,limit:4800)
        }else{
            ArtCrop(image:opts.artwork.image,blur:opts.banner.blur,focus:opts.banner.focus)
        }
    }
}
