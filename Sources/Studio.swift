import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

struct Studio:View {
    @Binding var block:Block
    @State private var mode=0
    @State private var color=0
    @State private var width=3.0
    @State private var current=[CGPoint]()
    @State private var selected:UUID?
    @State private var camera=false
    @State private var error=""
    @State private var redo=[Mark]()
    let inks:[Color]=[Color(hex:0x1F2B26),Color(hex:0x194A3D),.blue,.ember,.orange,.purple,.white]
    func insert(_ data:Data) {
        guard data.count<=25_000_000,NSImage(data:data) != nil else {error="Choose an image under 25 MB.";return}
        let p=Photo(data:data)
        block.photos.append(p);selected=p.id;mode=1;error=""
    }
    func choose(){
        let panel=NSOpenPanel();panel.allowedContentTypes=[.image];panel.allowsMultipleSelection=true
        if panel.runModal() == .OK {
            for url in panel.urls {
                guard let size=try? url.resourceValues(forKeys:[.fileSizeKey]).fileSize,size<=25_000_000,let bytes=try? Data(contentsOf:url) else{error="Choose a readable image under 25 MB.";continue}
                insert(bytes)
            }
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:10){
            HStack(spacing:6){
                Picker("Tool",selection:$mode){
                    Text("Draw").tag(0);Text("Move").tag(1);Text("Erase").tag(2)
                }.pickerStyle(.segmented).labelsHidden().frame(width:190)
                Glyph("photo.badge.plus","Import images"){choose()}
                Glyph("camera","Take a photo"){camera=true}
                Spacer()
                Glyph("arrow.uturn.backward","Undo stroke"){if let mark=block.marks.popLast(){redo.append(mark)}}.disabled(block.marks.isEmpty)
                Glyph("arrow.uturn.forward","Redo stroke"){if let mark=redo.popLast(){block.marks.append(mark)}}.disabled(redo.isEmpty)
            }
            if mode==0 {
                HStack{
                    ForEach(inks.indices,id:\.self){i in
                        Button{color=i}label:{
                            Circle().fill(inks[i]).frame(width:17,height:17).overlay(Circle().stroke(Color.rule)).padding(3).overlay(Circle().stroke(color==i ? Color.pine:.clear,lineWidth:1.5))
                        }.accessibilityLabel(["Black","Green","Blue","Red","Orange","Purple","White"][i])
                    }
                    Slider(value:$width,in:1...22).frame(width:100)
                    Circle().fill(inks[color]).frame(width:width,height:width)
                }.frame(height:28)
            } else if mode==1,let i=block.photos.firstIndex(where:{$0.id==selected}){
                HStack{
                    Text("Size").captionStyle()
                    Slider(value:$block.photos[i].size,in:0.1...1).frame(width:150)
                    Button("Bring forward"){let p=block.photos.remove(at:i);block.photos.append(p)}.buttonStyle(.link)
                    Glyph("trash","Remove photo"){selected=nil;block.photos.remove(at:i)}
                }.frame(height:28)
            } else { Text(mode==1 ? "Choose a photo to move or resize.":"Drag over a stroke to erase it.").captionStyle().frame(height:28) }
            GeometryReader{g in
                ZStack{
                    Color.white
                    ForEach($block.photos){$photo in
                        MovablePhoto(photo:$photo,selected:$selected,size:g.size,active:mode==1)
                    }
                    Canvas{ctx,size in
                        for mark in block.marks+[Mark(points:current,color:color,width:width)] {
                            guard let first=mark.points.first else{continue}
                            var path=Path()
                            path.move(to:CGPoint(x:first.x*size.width,y:first.y*size.height))
                            for pt in mark.points {path.addLine(to:CGPoint(x:pt.x*size.width+0.01,y:pt.y*size.height))}
                            ctx.stroke(path,with:.color(inks[mark.color]),style:StrokeStyle(lineWidth:mark.width,lineCap:.round,lineJoin:.round))
                        }
                    }.contentShape(Rectangle()).allowsHitTesting(mode != 1)
                    .gesture(DragGesture(minimumDistance:0).onChanged{e in
                        let pt=CGPoint(x:e.location.x/g.size.width,y:e.location.y/g.size.height)
                        if mode==2 {
                            if let i=block.marks.lastIndex(where:{$0.points.contains{hypot(($0.x-pt.x)*g.size.width,($0.y-pt.y)*g.size.height)<12}}){redo.append(block.marks.remove(at:i))}
                        } else {current.append(pt)}
                    }.onEnded{_ in
                        if !current.isEmpty {block.marks.append(Mark(points:current,color:color,width:width));current=[];redo=[]}
                    })
                }.clipShape(RoundedRectangle(cornerRadius:10)).overlay(RoundedRectangle(cornerRadius:10).stroke(Color.rule))
            }.aspectRatio(1.5,contentMode:.fit)
            if !error.isEmpty {Text(error).foregroundStyle(.red)}
        }.dropDestination(for:URL.self){urls,_ in
            var accepted=false
            for url in urls.prefix(8) {
                if let data=LocalPhoto.load(url){insert(data);accepted=true}
                else {error="Choose an image under 25 MB."}
            }
            return accepted
        }.sheet(isPresented:$camera){PhotoBooth{data in camera=false;insert(data)}}
    }
}
struct MovablePhoto:View {
    @Binding var photo:Photo
    @Binding var selected:UUID?
    let size:CGSize
    let active:Bool
    @State private var start:CGPoint?
    @State private var image:NSImage?
    var body:some View {
        Group{
            if let image {
                Image(nsImage:image).resizable().scaledToFit()
                    .frame(width:photo.size*size.width,height:min(size.height,photo.size*size.width*image.size.height/max(1,image.size.width)))
                    .overlay(Rectangle().stroke(active && selected==photo.id ? Color.pine:.clear,lineWidth:2))
                    .position(x:photo.x*size.width,y:photo.y*size.height)
                    .gesture(DragGesture(minimumDistance:0).onChanged{e in
                        selected=photo.id
                        if start==nil {start=CGPoint(x:photo.x,y:photo.y)}
                        if let start {
                            photo.x=min(0.98,max(0.02,start.x+e.translation.width/size.width))
                            photo.y=min(0.98,max(0.02,start.y+e.translation.height/size.height))
                        }
                    }.onEnded{_ in start=nil})
            } else {Color.clear.onAppear{image=NSImage(data:photo.data)}}
        }.allowsHitTesting(active)
    }
}

final class Camera:NSObject,ObservableObject,AVCapturePhotoCaptureDelegate {
    let session=AVCaptureSession()
    let output=AVCapturePhotoOutput()
    let queue=DispatchQueue(label:"Prife.camera")
    @Published var status="Waiting for camera access…"
    @Published var bytes:Data?
    private var closed=false
    func start(){
        AVCaptureDevice.requestAccess(for:.video){ok in
            self.queue.async {
                guard !self.closed else{return}
                guard ok,let device=AVCaptureDevice.default(for:.video),let input=try? AVCaptureDeviceInput(device:device),self.session.canAddInput(input),self.session.canAddOutput(self.output) else{
                    DispatchQueue.main.async{self.status="Camera unavailable. Check Camera in System Settings."};return
                }
                self.session.addInput(input);self.session.addOutput(self.output);self.session.startRunning()
                DispatchQueue.main.async{self.status=""}
            }
        }
    }
    func stop(){queue.async{self.closed=true;self.session.stopRunning()}}
    func shoot(){
        status="Capturing…"
        output.capturePhoto(with:AVCapturePhotoSettings(),delegate:self)
    }
    func photoOutput(_ output:AVCapturePhotoOutput,didFinishProcessingPhoto photo:AVCapturePhoto,error:Error?){
        let data=photo.fileDataRepresentation()
        DispatchQueue.main.async{ self.bytes=data;self.status=data==nil ? "Couldn’t capture a photo.":"" }
    }
}
struct Preview:NSViewRepresentable {
    var session:AVCaptureSession
    func makeNSView(context:Context)->NSView{
        let v=NSView(frame:CGRect(x:0,y:0,width:520,height:340))
        let layer=AVCaptureVideoPreviewLayer(session:session);layer.videoGravity = .resizeAspectFill
        v.wantsLayer=true;v.layer=layer;return v
    }
    func updateNSView(_ v:NSView,context:Context){}
}
struct PhotoBooth:View {
    @Environment(\.dismiss) var dismiss
    @StateObject private var camera=Camera()
    var completion:(Data)->Void
    var body:some View {
        VStack{
            Preview(session:camera.session).frame(width:520,height:340)
            if !camera.status.isEmpty{Text(camera.status)}
            HStack{
                Button("Cancel"){dismiss()}
                Spacer()
                Button("Take photo"){camera.shoot()}.buttonStyle(Primary()).disabled(!camera.status.isEmpty)
            }
        }.padding().onAppear{camera.start()}.onDisappear{camera.stop()}.onChange(of:camera.bytes){_,data in if let data {completion(data)}}
    }
}
