import SwiftUI

struct SymbolView:View {
    let value:String
    var body:some View {
        if value.hasPrefix("character:") {Text(String(value.dropFirst(10))).lineLimit(1)}
        else {Image(systemName:value).accessibilityHidden(true)}
    }
}
struct IconChooser:View {
    @Binding var value:String
    var size:CGFloat=22
    @State private var open=false
    var body:some View{
        Button{open=true}label:{
            SymbolView(value:value).font(.system(size:size)).frame(width:size+12,height:size+12).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(Color.pine).help("Choose icon").accessibilityLabel("Choose icon")
        .popover(isPresented:$open){IconLibrary{newValue in value=newValue;open=false}}
    }
}
struct IconLibrary:View {
    var select:(String)->Void
    @State private var query=""
    @State private var custom=""
    static let names="""
    doc.text book.closed book.pages notebook pencil pencil.tip pencil.and.outline pen.fountain highlighter
    paperplane envelope envelope.open tray folder folder.fill archivebox shippingbox square.stack books.vertical doc.richtext
    book.bookmark bookmark bookmark.fill tag number paperclip link list.bullet list.number checklist text.quote paragraph
    calendar calendar.badge.clock clock alarm hourglass timer stopwatch clock.arrow.circlepath sun.max moon.stars sunrise sunset
    lightbulb lamp.desk bolt lightbulb.fill star sparkle sparkles heart heart.fill infinity flag pin tag.fill target scope
    leaf leaf.fill tree flame drop cloud.rain snowflake wind mountain.2 water.waves beach.umbrella tent binoculars globe.europe.africa
    house house.fill building.2 door.left.hand.open sofa bed.double bath.shower lightbulb.led deskclock figure.walk figure.run
    figure.hiking figure.yoga dumbbell bicycle sportscourt soccerball basketball tennis.racket trophy medal gamecontroller puzzlepiece
    paintpalette paintbrush paintbrush.pointed scribble.variable square.and.pencil camera photo photo.on.rectangle film music.note headphones
    guitar pianokeys mic waveform tv theatermasks eyeglasses newspaper graduationcap studentdesk backpack ruler scissors hammer wrench
    computer.desktop laptopcomputer iphone keyboard cpu terminal curlybraces chevron.left.forwardslash.chevron.right command externaldrive network
    lock lock.fill key lock.shield shield moon.fill person person.2 person.3 figure.and.child bubble.left quote.bubble brain headprofile
    face.smiling face.dashed facemask cross.case stethoscope pills heart.text.square bandage
    chart.bar chart.pie chart.xyaxis.line chart.line.uptrend.xyaxis gauge.medium percent creditcard wallet.bifold banknote cart bag gift
    fork.knife cup.and.saucer mug wineglass carrot birthday.cake popcorn takeoutbag.and.cup.and.straw
    airplane car bus tram ferry sailboat map mappin.circle location compass suitcase signpost.right globe
    tortoise hare bird ant ladybug butterfly pawprint cat dog fish lizard
    diamond seal circle triangle square hexagon pentagon cube cylinder cone circle.grid.2x2 rectangle.3.group square.grid.2x2
    rectangle.split.3x1 plus minus checkmark checkmark.seal exclamationmark.circle questionmark.circle repeat shuffle bell dice
    """.split(whereSeparator:{$0.isWhitespace}).map(String.init).filter{NSImage(systemSymbolName:$0,accessibilityDescription:nil) != nil}
    var body:some View {
        VStack(alignment:.leading,spacing:12){
            TextField("Search icons or type an SF Symbol name",text:$query).textFieldStyle(.roundedBorder)
            ScrollView{
                LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7),spacing:5){
                    ForEach(results,id:\.self){name in
                        Button{select(name)}label:{Image(systemName:name).font(.system(size:18)).frame(width:36,height:36).contentShape(Rectangle())}
                            .buttonStyle(.plain).help(name).accessibilityLabel(name)
                    }
                }
                if results.isEmpty {Text("No matching symbols").captionStyle()}
            }
            Divider()
            HStack{
                TextField("Or enter an emoji or initial",text:$custom).textFieldStyle(.roundedBorder)
                Button("Use"){if let c=custom.first {select("character:"+String(c))}}.buttonStyle(Primary()).disabled(custom.isEmpty)
            }
        }.padding(17).frame(width:356,height:382)
    }
    var results:[String]{
        if query.isEmpty{return Self.names}
        var names=Self.names.filter{$0.localizedCaseInsensitiveContains(query)}
        if !names.contains(query),NSImage(systemSymbolName:query,accessibilityDescription:nil) != nil {names.insert(query,at:0)}
        return names
    }
}
struct NavigationIcons:View {
    @Binding var opts:Options
    @State private var expanded=false
    var body:some View{
        DisclosureGroup("Customize icons",isExpanded:$expanded){
            LazyVGrid(columns:[GridItem(.adaptive(minimum:162),alignment:.leading)],alignment:.leading,spacing:9){
                ForEach(Destination.allCases){d in
                    HStack{
                        IconChooser(value:Binding(get:{opts.navigationIcon(d)},set:{new in
                            var icons=opts.iconMap ?? [:];icons[d.id]=new;opts.iconMap=icons
                        }),size:18)
                        Text(d.rawValue)
                    }
                }
            }
            Button("Reset navigation icons"){opts.iconMap=nil}.buttonStyle(.link)
        }
    }
}
