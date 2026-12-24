import SwiftUI

extension StudioTheme {
    func type(_ size:CGFloat,_ weight:Font.Weight = .regular)->Font {
        switch self {
        case .water:return .system(size:size,weight:weight,design:.rounded)
        case .forest:return .custom(weight == .semibold || weight == .bold ? "Optima-Bold":"Optima-Regular",size:size+1)
        case .mono:return .system(size:size,weight:weight)
        case .customize:return .system(size:size,weight:weight)
        }
    }

    var symbolMode:SymbolRenderingMode {self == .water ? .hierarchical:.monochrome}
    var mark:String {
        switch self {
        case .water:return "water.waves"
        case .forest:return "tree.fill"
        case .mono:return "leaf"
        case .customize:return "leaf.fill"
        }
    }

    /// Leave explicit page icons and user overrides alone. Only change the built-in defaults.
    func symbol(_ destination:Destination)->String {
        let set:[Destination:String]
        switch self {
        case .water:
            set=[.today:"sun.haze.fill",.all:"square.stack.3d.up.fill",.calendar:"calendar.circle.fill",
                 .reminders:"bell.badge.fill",.memories:"bubbles.and.sparkles.fill",.templates:"square.grid.2x2.fill",
                 .tasks:"checkmark.circle.fill",.media:"photo.stack.fill",.insights:"chart.bar.fill",.random:"shuffle.circle.fill"]
        case .forest:
            set=[.today:"sunrise.fill",.all:"books.vertical.fill",.calendar:"calendar.badge.clock",
                 .reminders:"bell.fill",.memories:"leaf.fill",.templates:"square.grid.2x2.fill",
                 .tasks:"checkmark.seal.fill",.media:"mountain.2.fill",.insights:"chart.line.uptrend.xyaxis",.random:"dice.fill"]
        case .mono:
            set=[.today:"circle",.all:"rectangle.stack",.calendar:"calendar",.reminders:"bell",
                 .memories:"clock.arrow.circlepath",.templates:"square.grid.2x2",.tasks:"checkmark.square",
                 .media:"photo",.insights:"chart.bar",.random:"shuffle"]
        case .customize:return destination.symbol
        }
        return set[destination] ?? destination.symbol
    }

    func shortcut(_ r:Recipe)->String {
        switch (self,r) {
        case (.water,.journal):return "book.closed.fill"
        case (.water,.sketch):return "paintbrush.pointed.fill"
        case (.water,.schedule):return "clock.fill"
        case (.water,.tasks):return "checkmark.circle.fill"
        case (.forest,.journal):return "book.fill"
        case (.forest,.sketch):return "pencil.and.outline"
        case (.forest,.schedule):return "sun.max.fill"
        case (.forest,.tasks):return "checkmark.seal.fill"
        case (.mono,.sketch):return "pencil"
        case (.mono,.tasks):return "checkmark.square"
        default:return r.icon
        }
    }

    func shape(_ corner:CGFloat=9, pill:Bool=true)->UnevenRoundedRectangle {
        let radius=self == .water ? (pill ? CGFloat(100):16):self == .mono ? 0:corner
        let tip=self == .forest ? CGFloat(3):radius
        return UnevenRoundedRectangle(topLeadingRadius:radius,bottomLeadingRadius:tip,
                                      bottomTrailingRadius:radius,topTrailingRadius:tip,style:.continuous)
    }

    var primaryFill:AnyShapeStyle {
        switch self {
        case .water:
            return AnyShapeStyle(LinearGradient(colors:[Color(hex:0x34697D),Color(hex:0x485887),Color(hex:0x68547E)],startPoint:.topLeading,endPoint:.bottomTrailing))
        case .forest:
            return AnyShapeStyle(LinearGradient(colors:[Color(hex:0xE0E8B4),Color(hex:0xB5CF94)],startPoint:.topLeading,endPoint:.bottomTrailing))
        default:return AnyShapeStyle(Color.pine)
        }
    }
}

extension Options {
    func navigationIcon(_ destination:Destination)->String {
        iconMap?[destination.id] ?? family.symbol(destination)
    }
    func newTextFont(size:CGFloat)->NSFont {
        if let writingFamily,let font=NSFontManager.shared.font(withFamily:writingFamily,traits:[],weight:5,size:size){return font}
        if writingFont==1 {return NSFont(name:"Georgia",size:size) ?? .systemFont(ofSize:size)}
        if writingFont==2 {return .monospacedSystemFont(ofSize:size,weight:.regular)}
        let standard=NSFont.systemFont(ofSize:size)
        switch family {
        case .water:
            return standard.fontDescriptor.withDesign(.rounded).flatMap{NSFont(descriptor:$0,size:size)} ?? standard
        case .forest:return NSFont(name:"Baskerville",size:size+1) ?? standard
        default:return standard
        }
    }
}

struct Primary:ButtonStyle {
    var full=false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration:Configuration)->some View {
        let theme=look.style.family
        let shape=theme.shape(theme == .forest ? 16:10)
        configuration.label.font(theme.type(14,.semibold)).frame(maxWidth:full ? .infinity:nil)
            .padding(.horizontal,16).frame(height:full ? 47:35)
            .foregroundStyle(Color.onAccent).background(theme.primaryFill,in:shape)
            .overlay(shape.strokeBorder(.white.opacity(theme.painted ? 0.24:0)))
            .opacity(enabled ? (configuration.isPressed ? 0.72:1):0.45)
            .contentShape(shape)
    }
}

struct SecondaryAction:ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration:Configuration)->some View {
        let theme=look.style.family
        let shape=theme.shape(11)
        configuration.label.font(theme.type(13,.medium)).foregroundStyle(Color.pine)
            .padding(.horizontal,10).frame(minHeight:27)
            .background(Color.pine.opacity(configuration.isPressed ? 0.18:theme == .mono ? 0:0.075),in:shape)
            .overlay(shape.strokeBorder(Color.pine.opacity(theme == .mono ? 1:0.22)))
            .contentShape(shape).opacity(enabled ? 1:0.45)
    }
}

struct NavigationSelection:View {
    var selected:Bool
    var body:some View {
        let family=look.style.family
        if selected {
            let shape=family.shape(family == .forest ? 16:8)
            shape.fill(Color.pine.opacity(family == .mono ? 0:0.125))
                .overlay(shape.strokeBorder(Color.pine.opacity(family == .mono ? 1:family.painted ? 0.18:0)))
                .allowsHitTesting(false)
        }
    }
}
