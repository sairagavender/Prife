import SwiftUI

enum Marker:Int,CaseIterable,Identifiable {
    case lemon,mint,sky,rose,peach,lilac
    var id:Int{rawValue}
    var name:String{["Lemon","Mint","Sky","Rose","Peach","Lilac"][rawValue]}
    var color:NSColor{
        let n=[0xFFEA87,0xAAEBC7,0xABDFFF,0xFFBFD5,0xFFCC99,0xD9C4FF][rawValue]
        return NSColor(srgbRed:CGFloat(n>>16)/255,green:CGFloat(n>>8 & 255)/255,blue:CGFloat(n & 255)/255,alpha:1)
    }
    static let ink=NSColor(srgbRed:0.10,green:0.12,blue:0.13,alpha:1)
    static func match(_ color:NSColor)->Marker {
        guard let a=color.usingColorSpace(.sRGB) else{return .lemon}
        func distance(_ m:Marker)->CGFloat{
            let b=m.color
            return abs(a.redComponent-b.redComponent)+abs(a.greenComponent-b.greenComponent)+abs(a.blueComponent-b.blueComponent)
        }
        return allCases.min{distance($0)<distance($1)} ?? .lemon
    }
}

final class PrivateText:NSTextView {
    let undo=UndoManager()
    override var undoManager:UndoManager? {undo}
    override var acceptsFirstResponder:Bool {true}
    override func paste(_ sender:Any?){pasteAsPlainText(sender)}
    var extract:((NSAttributedString)->Void)?
    var findInBlock:(()->Void)?
    var defaultFont:NSFont = .systemFont(ofSize:16)
    var marker:Marker = .lemon
    var selected:NSAttributedString? {
        let range=selectedRange()
        guard range.length>0,NSMaxRange(range)<=string.utf16.count else{return nil}
        return textStorage?.attributedSubstring(from:range)
    }
    func load(_ block:Block){
        if let bytes=block.data,let a=NSAttributedString(rtf:bytes,documentAttributes:nil),a.string==block.text {
            let text=NSMutableAttributedString(attributedString:a)
            let full=NSRange(location:0,length:a.length)
            text.addAttribute(.foregroundColor,value:NSColor.textColor,range:full)
            a.enumerateAttribute(.backgroundColor,in:full){value,r,_ in
                guard let color=value as? NSColor else{return}
                text.addAttributes([.backgroundColor:Marker.match(color).color,.foregroundColor:Marker.ink],range:r)
            }
            textStorage?.setAttributedString(text)
        }else{string=block.text;font=defaultFont;textColor = .textColor}
    }
    func focus(){window?.makeFirstResponder(self)}
    func modify(_ update:([NSAttributedString.Key:Any])->[NSAttributedString.Key:Any]){
        focus()
        let r=selectedRange()
        guard let storage=textStorage else{return}
        if r.length==0 {typingAttributes=update(typingAttributes);return}
        guard NSMaxRange(r)<=storage.length,shouldChangeText(in:r,replacementString:nil) else{return}
        let snapshot=storage.attributedSubstring(from:r)
        storage.beginEditing()
        snapshot.enumerateAttributes(in:NSRange(location:0,length:r.length)){attrs,sub,_ in
            storage.setAttributes(update(attrs),range:NSRange(location:r.location+sub.location,length:sub.length))
        }
        storage.endEditing();didChangeText();setSelectedRange(r)
    }
    func applyFont(name:String?=nil,size:CGFloat?=nil){
        let fm=NSFontManager.shared
        modify{attrs in
            var a=attrs
            let f=a[.font] as? NSFont ?? defaultFont
            a[.font]=name.map{fm.convert(f,toFamily:$0)} ?? fm.convert(f,toSize:size ?? f.pointSize)
            return a
        }
    }
    var current:[NSAttributedString.Key:Any]{
        let r=selectedRange()
        if r.length>0,let textStorage,r.location<textStorage.length{return textStorage.attributes(at:r.location,effectiveRange:nil)}
        return typingAttributes
    }
    func trait(_ mask:NSFontTraitMask){
        let fm=NSFontManager.shared
        let on=fm.traits(of:current[.font] as? NSFont ?? defaultFont).contains(mask)
        modify{attrs in
            var a=attrs
            let f=a[.font] as? NSFont ?? defaultFont
            a[.font]=on ? fm.convert(f,toNotHaveTrait:mask):fm.convert(f,toHaveTrait:mask)
            return a
        }
    }
    func lineStyle(_ key:NSAttributedString.Key){
        let on=(current[key] as? Int ?? 0) != 0
        modify{attrs in var a=attrs;a[key]=on ? nil:NSUnderlineStyle.single.rawValue;return a}
    }
    func highlight(_ chosen:Marker?){
        if let chosen {marker=chosen}
        modify{attrs in
            var a=attrs
            a[.backgroundColor]=chosen?.color
            a[.foregroundColor]=chosen == nil ? NSColor.textColor:Marker.ink
            return a
        }
    }
    func toggleHighlight(){highlight(current[.backgroundColor]==nil ? marker:nil)}
    func style(_ size:CGFloat){
        modify{attrs in
            var a=attrs
            a[.font]=size==0 ? defaultFont:NSFont.systemFont(ofSize:size,weight:.semibold)
            return a
        }
    }
    func resetStyle(){modify{_ in [.font:defaultFont,.foregroundColor:NSColor.textColor]}}
    func noteFromSelection(){if let value=selected{extract?(value)}}
    func insertDate(){focus();insertText(Date().formatted(date:.abbreviated,time:.shortened),replacementRange:selectedRange())}
    // Replace only the line markers. The rest of each line retains its rich text.
    static func prefix(_ text:String)->String {
        let line=text as NSString
        let r=line.range(of:"^(?:• |– |☐ |☑ |[0-9]{1,6}\\. )",options:.regularExpression)
        return r.location==0 ? line.substring(with:r):""
    }
    func list(_ token:String) {
        focus()
        let text=string as NSString
        let r=selectedRange(),lines=text.lineRange(for:r)
        guard let storage=textStorage else{return}
        let value=NSMutableAttributedString(attributedString:storage.attributedSubstring(from:lines))
        var offsets=[(NSRange,String)](),position=0
        repeat {
            let line=text.lineRange(for:NSRange(location:lines.location+position,length:0))
            let prefix=Self.prefix(text.substring(with:line))
            offsets.append((NSRange(location:position,length:prefix.utf16.count),prefix))
            position+=line.length
            if line.length==0 {break}
        }while position<lines.length
        let remove=offsets.allSatisfy{token=="1." ? $0.1.hasSuffix(". "):$0.1==token+" "}
        for (i,entry) in offsets.enumerated().reversed(){
            let mark=remove ? "":(token=="1." ? String(i+1)+". ":token+" ")
            value.replaceCharacters(in:entry.0,with:NSAttributedString(string:mark,attributes:[.font:defaultFont,.foregroundColor:NSColor.textColor]))
        }
        insertText(value,replacementRange:lines)
        if r.length>0 {setSelectedRange(NSRange(location:lines.location,length:value.length))}
        else {setSelectedRange(NSRange(location:max(lines.location,r.location+value.length-lines.length),length:0))}
    }
    override func insertNewline(_ sender:Any?){
        let text=string as NSString,r=selectedRange()
        let line=text.lineRange(for:r)
        let typed=text.substring(with:NSRange(location:line.location,length:r.location-line.location))
        let prefix=Self.prefix(typed)
        guard r.length==0,!prefix.isEmpty else{super.insertNewline(sender);return}
        if prefix==typed && text.substring(with:line).trimmingCharacters(in:.newlines)==typed {
            insertText("",replacementRange:NSRange(location:line.location,length:prefix.utf16.count));return
        }
        let next=Int(prefix.dropLast(2)).map{String($0+1)+". "} ?? (prefix=="☑ " ? "☐ ":prefix)
        insertText("\n"+next,replacementRange:r)
    }
    override func performKeyEquivalent(with event:NSEvent)->Bool{
        if window?.firstResponder===self {
            let flags=event.modifierFlags.intersection([.command,.option,.control,.shift])
            let key=event.charactersIgnoringModifiers?.lowercased()
            if flags == [.command,.shift] {
                if key=="h"{toggleHighlight();return true}
                if key=="x"{lineStyle(.strikethroughStyle);return true}
            }else if flags == [.command]{
                switch key {
                case "b":trait(.boldFontMask)
                case "i":trait(.italicFontMask)
                case "u":lineStyle(.underlineStyle)
                case "f":findInBlock?()
                default:return super.performKeyEquivalent(with:event)
                }
                return true
            }
        }
        return super.performKeyEquivalent(with:event)
    }
    override func menu(for event:NSEvent)->NSMenu?{
        let menu=super.menu(for:event) ?? NSMenu()
        let group=NSMenu()
        for m in Marker.allCases {item(m.name,m.rawValue,in:group)}
        group.addItem(.separator());item("Remove highlight",6,in:group)
        let highlight=NSMenuItem(title:"Highlight",action:nil,keyEquivalent:"");highlight.submenu=group
        let format=NSMenu()
        for (i,title) in ["Bold","Italic","Underline","Strikethrough","Title","Heading","Body","Clear formatting","Bullets","Numbered list"].enumerated(){item(title,10+i,in:format)}
        let style=NSMenuItem(title:"Format",action:nil,keyEquivalent:"");style.submenu=format
        menu.insertItem(.separator(),at:0)
        if selected != nil {item("Make note from selection",20,in:menu,first:true)}
        item("Find in writing…",21,in:menu,first:true)
        menu.insertItem(style,at:0);menu.insertItem(highlight,at:0)
        return menu
    }
    private func item(_ name:String,_ tag:Int,in menu:NSMenu,first:Bool=false){
        let option=NSMenuItem(title:name,action:#selector(runFormat(_:)),keyEquivalent:"")
        option.tag=tag;option.target=self
        menu.insertItem(option,at:first ? 0:menu.items.count)
    }
    @objc private func runFormat(_ item:NSMenuItem){
        switch item.tag {
        case 0...6:highlight(Marker(rawValue:item.tag))
        case 10:trait(.boldFontMask)
        case 11:trait(.italicFontMask)
        case 12:lineStyle(.underlineStyle)
        case 13:lineStyle(.strikethroughStyle)
        case 14:style(28)
        case 15:style(21)
        case 16:style(0)
        case 17:resetStyle()
        case 18:list("•")
        case 19:list("1.")
        case 20:noteFromSelection()
        case 21:findInBlock?()
        default:break
        }
    }
}
