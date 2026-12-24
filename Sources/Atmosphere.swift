import SwiftUI

extension Options {
    var artwork:Painting {
        banner.painting.flatMap(Painting.init(rawValue:)) ?? (family == .forest ? .wood:family == .customize ? .letter:.water)
    }
}

struct Atmosphere:View {
    var opts:Options
    var rail=false
    var body:some View {
        let water=opts.family == .water
        ZStack{
            rail ? Color.mist:Color.paper
            if opts.family == .customize,let wallpaper=opts.wallpaper {
                PrivateArt(photo:wallpaper.photo,blur:wallpaper.blur,limit:rail ? 1400:3200)
                    .opacity(wallpaper.strength*(rail ? 0.78:1))
            }
            if opts.family.painted && opts.banner.wash>0 {
                let strength=opts.banner.wash
                let work:Painting=water ? .water:.wood
                ArtCrop(image:work.thumbnail,blur:rail ? 2:16)
                    .opacity(strength*(rail ? 0.49:0.12))
                    .mask(LinearGradient(colors:rail ? [.clear,.clear,.white.opacity(0.3),.white]:[.white,.clear,.clear,.white.opacity(0.35)],startPoint:.top,endPoint:.bottom))
                if water {
                    LinearGradient(colors:[Color(hex:0xEBC5D7),.clear,Color(hex:0xB2DAD8)],startPoint:.topLeading,endPoint:.bottomTrailing).opacity(0.34*strength)
                }else{
                    RadialGradient(colors:[Color(hex:0xA9AA65).opacity(strength*0.14),.clear],center:.topTrailing,startRadius:0,endRadius:490)
                }
            }
        }.clipped().allowsHitTesting(false)
    }
}

struct ThemeTile:View {
    var family:StudioTheme
    var selected:Bool
    var customPalette:Theme
    var body:some View {
        VStack(alignment:.leading,spacing:8){
            ZStack{
                switch family {
                case .water,.forest:
                    ArtCrop(image:(family == .water ? Painting.water:Painting.wood).thumbnail)
                    if family == .water {Color(hex:0xFFF4FA).opacity(0.23)}
                case .mono:
                    Color.white
                    HStack(spacing:0){Color.clear;Color.black}
                    HStack(spacing:8){
                        Text("A").foregroundStyle(.black)
                        Text("a").foregroundStyle(.white)
                    }.font(.system(size:34,weight:.semibold))
                case .customize:
                    Color(hex:customPalette.paper)
                    HStack(spacing:-9){
                        ForEach([customPalette.rail,customPalette.panel,customPalette.accent].indices,id:\.self){i in
                            Circle().fill(Color(hex:[customPalette.rail,customPalette.panel,customPalette.accent][i])).frame(width:32,height:32)
                                .overlay(Circle().stroke(.secondary.opacity(0.2)))
                        }
                    }
                }
            }.frame(height:84).clipShape(RoundedRectangle(cornerRadius:9))
                .overlay(RoundedRectangle(cornerRadius:9).stroke(Color.rule))
                .overlay(RoundedRectangle(cornerRadius:12).inset(by:-3).stroke(selected ? Color.pine:.clear,lineWidth:2))
            HStack(spacing:3){
                Text(family.title).font(family.type(13,selected ? .semibold:.regular)).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength:0)
                if selected {Image(systemName:"checkmark").font(.caption.bold()).foregroundStyle(Color.pine)}
            }
        }.contentShape(Rectangle())
    }
}

struct BannerControls:View {
    @Binding var opts:Options
    @State private var picking=false
    var custom:Bool{opts.family == .customize}
    var width:Int{Store.shared.library.dashboard?.layout?.active == true ? 4800:opts.pageWidth*2}
    var body:some View {
        VStack(alignment:.leading,spacing:12){
            HStack{
                Toggle("Today banner",isOn:$opts.banner.visible).toggleStyle(.switch)
                Spacer()
                if opts.banner.visible {
                    Button{picking=true}label:{Label("Art collection",systemImage:"square.grid.2x2")}.buttonStyle(SecondaryAction())
                }
            }
            if custom {
                PhotoImport(photo:opts.banner.photo,width:width,height:Int(opts.banner.height*2)){photo in
                    var banner=opts.banner
                    banner.photo=photo
                    if photo != nil {banner.visible=true}
                    opts.banner=banner
                }
            }
            if opts.banner.visible {
                BannerImage(opts:opts)
                    .frame(height:opts.banner.height).clipShape(RoundedRectangle(cornerRadius:10))
                    .overlay(alignment:.bottomLeading){
                        Text(custom && opts.banner.photo != nil ? "My image":opts.artwork.title+"  ·  "+opts.artwork.artist).font(.caption).foregroundStyle(.white)
                            .lineLimit(1).padding(.horizontal,10).padding(.vertical,6).background(.black.opacity(0.65),in:Capsule()).padding(10)
                    }.contentShape(Rectangle()).onTapGesture{picking=true}.help("Choose from the art collection")
                AdjustArt(blur:$opts.banner.blur,height:$opts.banner.height,focus:$opts.banner.focus)
            }
            if opts.family.painted {
                HStack{Text("Background wash").font(.callout);Slider(value:$opts.banner.wash,in:0...1).accessibilityLabel("Background wash")}
            }
            Button("Restore artwork defaults"){opts.banners?[opts.family.id]=nil}.buttonStyle(.link)
        }.sheet(isPresented:$picking){MuseumPicker(selected:opts.banner.photo == nil ? opts.artwork:nil){art in
            var banner=opts.banner
            banner.photo=nil;banner.painting=art.rawValue
            opts.banner=banner
        }}
    }
}

struct AdjustArt:View {
    @Binding var blur:Double
    @Binding var height:Double
    @Binding var focus:Double
    var body:some View {
        Grid(alignment:.leading,horizontalSpacing:14,verticalSpacing:6){
            GridRow{Text("Blur");Slider(value:$blur,in:0...18,step:1).accessibilityLabel("Blur");Text("\(Int(blur)) pt")}
            GridRow{Text("Height");Slider(value:$height,in:110...300,step:2).accessibilityLabel("Height");Text("\(Int(height)) pt")}
            GridRow{Text("Crop");Slider(value:$focus,in:0...1).accessibilityLabel("Vertical position");Text("\(Int(focus*100))%")}
        }.font(.callout).monospacedDigit()
    }
}

struct ThemeGallery:View {
    @Binding var opts:Options
    var customPalette:Theme {var o=opts;o.studio = .customize;return o.theme}
    var body:some View {
        VStack(alignment:.leading,spacing:19){
            HStack(spacing:17){
                ForEach(StudioTheme.allCases){family in
                    Button{opts.studio=family}label:{ThemeTile(family:family,selected:family==opts.family,customPalette:customPalette)}
                        .buttonStyle(.plain).accessibilityAddTraits(family==opts.family ? .isSelected:[])
                }
            }.padding(.horizontal,4)
            if opts.family == .mono {
                Toggle("White on black",isOn:Binding(get:{opts.reversed==true},set:{opts.reversed=$0}))
            }
            Divider()
            BannerControls(opts:$opts)
            if opts.family == .customize {
                Divider()
                WallpaperControls(opts:$opts)
                Divider()
                ThemesPanel(opts:$opts)
            }
        }
    }
}

struct TodayHeader:View {
    @Bindable var s:Store
    @State private var editing=false
    var opts:Options{s.library.options}
    var title:String{opts.name.isEmpty ? "Today":opts.name}
    var date:String{s.now.formatted(.dateTime.weekday(.wide).month(.wide).day())}
    var body:some View {
        Group{
            if opts.banner.visible {
                let water=opts.family == .water
                let ink=water ? Color(hex:0x182E44):.white
                let veil=water ? Color(hex:0xF5F2FB):Color(hex:0x08130F)
                ZStack(alignment:.bottomLeading){
                    BannerImage(opts:opts)
                    if water {Color(hex:0xF7EAF6).opacity(0.22)}
                    LinearGradient(stops:[.init(color:veil.opacity(0.95),location:0),.init(color:veil.opacity(0.8),location:0.3),.init(color:.clear,location:0.86)],startPoint:.leading,endPoint:.trailing)
                    VStack(alignment:.leading,spacing:6){
                        Text(date.uppercased()).font(.system(size:11,weight:.semibold)).tracking(1.35)
                        Text(title).font(display(46)).tracking(-1).lineLimit(1).minimumScaleFactor(0.6)
                    }.foregroundStyle(ink).padding(.horizontal,26).padding(.bottom,20)
                }.frame(height:opts.banner.height)
                    .clipShape(RoundedRectangle(cornerRadius:opts.family == .mono ? 0:16))
                    .overlay(alignment:.topTrailing){
                        Glyph("photo","Edit Today banner"){editing=true}.padding(3).background(.regularMaterial,in:Circle()).padding(12)
                    }.help(opts.banner.photo != nil ? "My image":opts.artwork.title+" · "+opts.artwork.credit)
            }else{
                HStack{
                    Text(title).font(display(40)).tracking(-1)
                    Spacer()
                    Text(date).foregroundStyle(Color.muted)
                }
                if opts.family == .mono {Color.ink.frame(height:1)}
            }
        }.contentShape(Rectangle()).contextMenu{Button("Edit Today banner…"){editing=true}}
            .sheet(isPresented:$editing){
                VStack{
                    HStack{Text("Today banner").font(display(22));Spacer();Button("Done"){editing=false}.keyboardShortcut(.defaultAction)}
                    ScrollView{
                        BannerControls(opts:$s.library.options).padding(5)
                    }.frame(maxHeight:462)
                }.padding(24).frame(width:540).background(Color.paper)
            }
    }
}
