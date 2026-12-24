import Foundation
enum Widget:String,Codable,CaseIterable,Identifiable {
    case capture="Quick capture", shortcuts="Shortcuts", schedule="Current period", goals="Pinned goals",recent="Recent pages",tasks="Open tasks",habits="Habits",events="Countdowns",prompt="Writing prompt",pinned="Pinned pages",activity="Activity",clock="Clock",calendar="Calendar",painting="Gallery",daily="Daily journal"
    var id:String{rawValue}
}
enum Destination:String,CaseIterable,Codable,Identifiable {
    case today="Today", all="All pages", calendar="Calendar",reminders="Reminders",memories="Memories",templates="My templates",tasks="Tasks",media="Photo library",insights="Insights",random="Random page"
    var id:String{rawValue}
}
enum StudioTheme:String,CaseIterable,Codable,Identifiable {
    case water="Watercolor",mono="Black & White",forest="Forest",customize="Astra"
    var id:String{rawValue}
    // Keep the original encoded value and banner dictionary key when loading older vaults.
    var title:String {self == .customize ? "Customize":rawValue}
    var painted:Bool{self == .forest || self == .water}
    static let waterColors=Theme("Watercolor",0xF6F9FC,0xE2ECF4,0xFFFFFF,0x36597A)
    static let evergreens=Theme("Forest",0x101E19,0x172C23,0x20362C,0xD3DDA6)
    static let white=Theme("White",0xFFFFFF,0xFFFFFF,0xFFFFFF,0)
    static let black=Theme("Black",0,0,0,0xFFFFFF)
}

struct ThemePhoto:Codable,Equatable,Identifiable {
    let id:UUID
    let data:Data
    let width:Int
    let height:Int
    var dimensions:String {"\(width) × \(height) px"}
    func covers(_ w:Int,_ h:Int)->Bool {width>=w && height>=h}
}

struct ThemeWallpaper:Codable,Equatable {
    var photo:ThemePhoto
    var strength=0.16
    var blur=6.0
}

struct BannerStyle:Codable,Equatable {
    var photo:ThemePhoto?
    var painting:String?
    var visible=true
    var blur=0.0
    var height=164.0
    var focus=0.5
    var wash=0.75
}

struct Options:Codable,Equatable {
    var studio:StudioTheme?
    var wallpaper:ThemeWallpaper?
    var reversed:Bool?
    var banners:[String:BannerStyle]?
    var family:StudioTheme {studio ?? .customize}
    var banner:BannerStyle {
        get{banners?[family.id] ?? BannerStyle(visible:family.painted)}
        set{var all=banners ?? [:];all[family.id]=newValue;banners=all}
    }
    var custom:Theme?
    var saved:[Theme]?
    var accentOverride:Int?
    var iconMap:[String:String]?
    var headingFamily:String?
    var writingFamily:String?
    var theme:Theme {
        switch family {
        case .water:return StudioTheme.waterColors
        case .forest:return StudioTheme.evergreens
        case .mono:return reversed == true ? StudioTheme.black:StudioTheme.white
        case .customize:break
        }
        var t=custom ?? Theme.presets[appearance]
        if let override=accentOverride {t.accent=override}
        else if custom==nil && accent != 0 {t.accent=swatch(accent)}
        return t
    }
    func swatch(_ i:Int)->Int{
        let dark=custom?.dark ?? Theme.presets[appearance].dark
        let all=dark ? [0x88CFB0,0x9FBDF8,0xF6A582,0xD0ABF1,0xF3A9C0,0xDBDCD9,0xFFE080,0xA2D7E0]:[0x194A3D,0x2C558B,0xA0431E,0x6D4691,0x9A365A,0x393939,0x856013,0x176B78]
        return all[i]
    }
    var appearance=0,accent=0,heading=0
    var writingSize=16,writingFont=0
    var sidebarWidth=224,pageWidth=820
    var compact=false,sidebar=true,showTags=true,showFolders=true,showPinned=true
    var widgets:[Widget]=[.capture,.shortcuts,.schedule,.goals,.recent]
    var nav:[Destination]=[.today,.all,.calendar,.reminders,.memories,.tasks,.media,.templates]
    var shortcuts:[Recipe]=[.journal,.tasks,.schedule,.sketch]
    var name="Today"
    var recentLimit=8
    var counting=true
    var cadence=0
    var snap=5
    var hidePreviews=false
    var order=0
    var journalTemplate:UUID?
    var wordCount=true
    var prompts=["Which detail from today would you like to keep?","What are you curious about right now?","Who made a difference this week?","What do you want to make time for tomorrow?","What did you change your mind about?"]
}
extension Library {
    var options:Options {
        get{personal ?? Options()}
        set{personal=newValue}
    }
    func sortedPages(_ input:[Page])->[Page] {
        switch options.order {
        case 1:return input.sorted{$0.created>$1.created}
        case 2:return input.sorted{$0.name.localizedStandardCompare($1.name) == .orderedAscending}
        case 3:return input.sorted{$0.edited<$1.edited}
        default:return input
        }
    }
}
extension Recipe:Codable{}
struct Record:Codable,Identifiable {
    var id=UUID()
    var date:Date
    var value:Double
    var note:String
}

struct Theme:Codable,Equatable,Identifiable {
    var id=UUID()
    var name:String
    var paper:Int
    var rail:Int
    var panel:Int
    var accent:Int
    var titleFont:String?
    var bodyFont:String?
    var bodySize:Int?
    init(_ title:String,_ paper:Int,_ rail:Int,_ panel:Int,_ accent:Int){
        self.name=title;self.paper=paper;self.rail=rail;self.panel=panel;self.accent=accent
    }
    static let presets:[Theme]=[
        Theme("Linen",0xFBFAF6,0xEEF0E8,0xFFFFFF,0x194A3D),
        Theme("Snow",0xFFFFFF,0xF0F3F6,0xFAFBFC,0x2C558B),
        Theme("Sand",0xF9F1E3,0xEFE3CF,0xFFF9F1,0x984024),
        Theme("Charcoal",0x1D2222,0x262E2C,0x2F3535,0x88CFB0),
        Theme("Midnight",0x171D2B,0x222A3D,0x272F46,0x9FBDF8),
        Theme("Wisteria",0xF9F6FC,0xEEE7F7,0xFFFFFF,0x654F94),
        Theme("Rosewood",0x2B1C22,0x3D2730,0x432E37,0xF3A9C0),
        Theme("Coast",0xF2F9FA,0xDFEEF0,0xFFFFFF,0x146076),
        Theme("Cypress",0x11251E,0x1D332B,0x243E33,0xC0D98F),
        Theme("Ink",0x0C0D10,0x15171B,0x1E2024,0xEEEEF0),
        Theme("Peach",0xFFF7F2,0xF8E5DA,0xFFFCFA,0xA53523),
        Theme("Aubergine",0x211C31,0x30273F,0x382D4D,0xD7B9F9),
        Theme("Matcha",0xF6F8EE,0xE6EAD6,0xFDFEF9,0x476029),
        Theme("Cocoa",0x281F1C,0x352A25,0x42332D,0xEDBE8F),
        Theme("Nord",0x192935,0x243746,0x2C404B,0x89D4E0),
        Theme("Petal",0xFFF6F8,0xF6E6EE,0xFFFAFB,0x913451)
    ]
    static func light(_ rgb:Int)->Double {
        let bytes:[Int]=[rgb >> 16,(rgb >> 8) & 255,rgb & 255]
        let channels:[Double]=bytes.map{byte in
            let v=Double(byte)/255.0
            if v<=0.04045{return v/12.92}
            return pow((v+0.055)/1.055,2.4)
        }
        return channels[0]*0.2126+channels[1]*0.7152+channels[2]*0.0722
    }
    var dark:Bool {Self.light(paper)<0.18}
    var ink:Int {if paper==0 && accent==0xFFFFFF{return 0xFFFFFF};if paper==0xFFFFFF && accent==0{return 0};return dark ? 0xF7F7F3:0x171D1B}
    static func contrast(_ a:Int,_ b:Int)->Double {
        let x=light(a),y=light(b)
        return (max(x,y)+0.05)/(min(x,y)+0.05)
    }
    var legible:Bool {
        [paper,rail,panel].allSatisfy{Self.contrast(ink,$0)>=4.5 && Self.contrast(accent,$0)>=3}
    }
}
