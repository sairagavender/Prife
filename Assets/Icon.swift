import AppKit
let dir=".build/Prife.iconset"
try FileManager.default.createDirectory(atPath:dir,withIntermediateDirectories:true)
for n in [16,32,128,256,512] {
    for scale in 1...2 {
        let pixels=n*scale
        let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:pixels,pixelsHigh:pixels,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep)
        let ctx=NSGraphicsContext.current!.cgContext
        ctx.scaleBy(x:Double(pixels)/1024,y:Double(pixels)/1024)
        let rect=NSRect(x:85,y:85,width:854,height:854)
        let shape=NSBezierPath(roundedRect:rect,xRadius:192,yRadius:192)
        NSGradient(starting:NSColor(srgbRed:0.14,green:0.38,blue:0.30,alpha:1),ending:NSColor(srgbRed:0.03,green:0.17,blue:0.15,alpha:1))!.draw(in:shape,angle:-88)
        let leaf=NSImage(systemSymbolName:"leaf.fill",accessibilityDescription:nil)!.withSymbolConfiguration(.init(pointSize:470,weight:.regular))!
        let tint=NSImage.SymbolConfiguration(paletteColors:[NSColor(srgbRed:1,green:0.94,blue:0.8,alpha:1)])
        leaf.withSymbolConfiguration(tint)!.draw(in:NSRect(x:220,y:252,width:584,height:520))
        NSGraphicsContext.restoreGraphicsState()
        let suffix=scale==2 ? "@2x":""
        try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"\(dir)/icon_\(n)x\(n)\(suffix).png"))
    }
}
func chunk(_ name:String,_ data:Data)->Data {
    var len=UInt32(data.count+8).bigEndian
    return Data(name.utf8)+withUnsafeBytes(of:&len){Data($0)}+data
}
var icons=Data()
for (tag,n,suffix) in [("icp4",16,""),("ic11",16,"@2x"),("icp5",32,""),("ic12",32,"@2x"),("ic07",128,""),("ic13",128,"@2x"),("ic08",256,""),("ic14",256,"@2x"),("ic09",512,""),("ic10",512,"@2x")] {
    let png=try Data(contentsOf:URL(fileURLWithPath:"\(dir)/icon_\(n)x\(n)\(suffix).png"))
    icons.append(chunk(tag,png))
}
try chunk("icns",icons).write(to:URL(fileURLWithPath:"Prife.app/Contents/Resources/Prife.icns"))
