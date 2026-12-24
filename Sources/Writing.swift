import SwiftUI

struct Writing:View {
    var s:Store
    let pageID:UUID
    @Binding var block:Block
    @State private var editor=PrivateText()
    @State private var fonts=false
    @State private var colors=false
    @State private var searching=false
    @State private var search=""
    @State private var occurrence=0
    @State private var count=0
    @FocusState private var searchFocused:Bool
    var body:some View {
        VStack(alignment:.leading,spacing:6){
            ViewThatFits(in:.horizontal){
                HStack(spacing:2){format;common;extra}
                HStack(spacing:2){format;common}
                HStack(spacing:2){common}
            }.foregroundStyle(Color.muted)
            if searching {findBar}
            ZStack(alignment:.topLeading){
                if block.text.isEmpty {Text("Start writing…").font(.system(size:16)).foregroundStyle(Color.muted.opacity(0.6)).allowsHitTesting(false)}
                Rich(block:$block,view:editor).frame(minHeight:90)
            }
        }.onAppear{
            let find=$searching
            editor.findInBlock={find.wrappedValue=true}
            editor.extract={ [weak s] value in s?.extractNote(value,from:pageID)}
        }.onDisappear{editor.extract=nil;editor.findInBlock=nil}
        .onChange(of:s.jumpTo,initial:true){_,id in
            if id==block.id,let r=s.jumpRange,NSMaxRange(r)<=block.text.utf16.count{
                DispatchQueue.main.async {editor.focus();editor.setSelectedRange(r);editor.scrollRangeToVisible(r)}
            }
        }
    }
    @ViewBuilder var format:some View {
        Glyph("textformat","Select typeface"){fonts=true}
            .popover(isPresented:$fonts){FontList{name in fonts=false;editor.applyFont(name:name)}}
        Menu{
            Button("Title"){editor.style(28)}
            Button("Heading"){editor.style(21)}
            Button("Body"){editor.style(0)}
            Divider()
            ForEach([10,12,14,16,18,20,24,28,32,36,48,60],id:\.self){size in
                Button("\(size) pt"){editor.applyFont(size:CGFloat(size))}
            }
        }label:{Image(systemName:"textformat.size").frame(width:26)}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Style and size")
    }
    @ViewBuilder var common:some View {
        Glyph("bold","Bold · ⌘B"){editor.trait(.boldFontMask)}
        Glyph("italic","Italic · ⌘I"){editor.trait(.italicFontMask)}
        Glyph("underline","Underline · ⌘U"){editor.lineStyle(.underlineStyle)}
        Glyph("strikethrough","Strikethrough · ⇧⌘X"){editor.lineStyle(.strikethroughStyle)}
        Glyph("highlighter","Highlight · ⇧⌘H"){colors=true}
            .popover(isPresented:$colors){
                VStack(alignment:.leading,spacing:12){
                    Text("Highlight").font(.headline)
                    HStack{
                        ForEach(Marker.allCases){m in
                            Button{colors=false;editor.highlight(m)}label:{
                                Circle().fill(Color(nsColor:m.color)).frame(width:28,height:28)
                            }.buttonStyle(.plain).help(m.name).accessibilityLabel(m.name)
                        }
                    }
                    Button("Remove highlight"){colors=false;editor.highlight(nil)}.buttonStyle(.link)
                }.padding(16)
            }
        Menu{
            Button("Bulleted list"){editor.list("•")}
            Button("Numbered list"){editor.list("1.")}
            Button("Dash list"){editor.list("–")}
            Divider()
            Button("Align left"){editor.focus();editor.alignLeft(nil)}
            Button("Center"){editor.focus();editor.alignCenter(nil)}
            Button("Align right"){editor.focus();editor.alignRight(nil)}
        }label:{Image(systemName:"list.bullet").frame(width:27,height:26)}.menuStyle(.borderlessButton).fixedSize().menuIndicator(.hidden).help("Lists and alignment")
        Glyph("magnifyingglass","Find in writing · ⌘F"){searching.toggle()}
        Menu {
            Button("Insert date and time"){editor.insertDate()}
            Button("Clear formatting"){editor.resetStyle()}
            Button("Make note from selection"){editor.noteFromSelection()}
            Button("Review highlights…"){s.reviewing=true}
            Divider()
            Text("\(block.text.split(whereSeparator:{$0.isWhitespace}).count) words · \(block.text.count) characters")
        }label:{Image(systemName:"ellipsis.circle").frame(width:26,height:24)}.menuStyle(.borderlessButton).fixedSize().menuIndicator(.hidden).help("Writing tools")
    }
    @ViewBuilder var extra:some View {
        Divider().frame(height:15)
        Glyph("text.alignleft","Align left"){editor.focus();editor.alignLeft(nil)}
        Glyph("text.aligncenter","Center"){editor.focus();editor.alignCenter(nil)}
        Glyph("text.alignright","Align right"){editor.focus();editor.alignRight(nil)}
    }
    var findBar:some View{
        HStack(spacing:3){
            TextField("Find in writing",text:$search).textFieldStyle(.roundedBorder).focused($searchFocused).onSubmit{
                find(1)
                DispatchQueue.main.async{if searching{searchFocused=true}}
            }
                .onChange(of:search){_,_ in find(0)}
            if !search.isEmpty {Text(count==0 ? "No matches":"\(occurrence+1)/\(count)").captionStyle()}
            Glyph("chevron.up","Previous match"){find(-1)}
            Glyph("chevron.down","Next match"){find(1)}
            Glyph("xmark","Close find"){searching=false;editor.focus()}
        }.task{
            // Wait until the native field is attached before transferring focus.
            await Task.yield()
            guard !Task.isCancelled else{return}
            find(0)
            searchFocused=true
        }.onExitCommand{searching=false;editor.focus()}
    }
    func find(_ step:Int){
        let source=editor.string as NSString
        var matches=[NSRange](),start=0
        while !search.isEmpty,start<source.length {
            let r=source.range(of:search,options:[.caseInsensitive,.diacriticInsensitive],range:NSRange(location:start,length:source.length-start))
            if r.location==NSNotFound || r.length==0 {break}
            matches.append(r);start=NSMaxRange(r)
        }
        count=matches.count
        if count>0 {
            occurrence=step==0 ? 0:(occurrence+count+step)%count
            editor.setSelectedRange(matches[occurrence]);editor.scrollRangeToVisible(matches[occurrence])
            editor.showFindIndicator(for:matches[occurrence])
        }
    }
}
