import SwiftUI
import UIKit
import AVFoundation
import AVKit
import MediaPlayer
import Combine
import UniformTypeIdentifiers

struct Place: Codable, Identifiable, Sendable {
    let id, name, type, kind, area, confidence, desc: String
    let x, y: Float
    var tags:[String]? = nil
    var rgb: Int? = nil
    var icon: String? = nil
    var shot: String? = nil
    var detailCategory: String {
        if id.hasPrefix("gas-station-") { return "Gas stations" }
        if kind == "towatm" || id.hasPrefix("atm-") || id.hasPrefix("towable-atm-") { return "ATMs" }
        let prefix = id.split(separator:"-").dropLast().joined(separator:"-")
        if kind == "personal" { return "Personal pins" }
        return prefix.isEmpty ? kind.capitalized : prefix.replacingOccurrences(of:"-",with:" ").capitalized
    }
}
struct MapLabel: Codable, Sendable { let name: String; let x, y: Double }
// Decode once off the main thread. Each batch covers a small region.
struct MapBatch: Decodable, Sendable {
    let path: Path
    let bounds: CGRect
    let color: Color
    let width, minZoom: CGFloat
    private struct Source: Decodable {
        let rgb: Int
        let width, minZoom: CGFloat
        let lines: [[Double]]
    }
    init(from decoder: Decoder) throws {
        let source = try Source(from: decoder)
        width = source.width
        minZoom = source.minZoom
        let rgb = source.rgb
        color = Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
        var shape = Path()
        for line in source.lines where line.count >= 4 {
            shape.move(to: CGPoint(x: line[0], y: line[1]))
            for i in stride(from: 2, to: line.count - 1, by: 2) {
                shape.addLine(to: CGPoint(x: line[i], y: line[i+1]))
            }
            if source.width == 0 { shape.closeSubpath() }
        }
        path = shape
        bounds = shape.boundingRect.insetBy(dx: -1, dy: -1)
    }
}

struct DayTile: Decodable, Sendable {
    let x,y,size:CGFloat
    let file:String
    let z:Int
    static let cache:NSCache<NSString,UIImage> = {
        let c=NSCache<NSString,UIImage>(); c.countLimit=32; return c
    }()
    func image()->UIImage? {
        if let i=Self.cache.object(forKey:file as NSString){return i}
        guard let url=Bundle.main.url(forResource:file,withExtension:nil),
              let img=UIImage(contentsOfFile:url.path) else{return nil}
        Self.cache.setObject(img,forKey:file as NSString)
        return img
    }
}
struct BlockModel:Decodable,Sendable,Identifiable {
    let rings:[[CGFloat]], cx:CGFloat, cy:CGFloat, radius:CGFloat, rise:CGFloat, ids:[Int], key:String
    var id:String {key}
}
struct BuildingFace {
    let model:BlockModel, depth:CGFloat, roof:Path, light:Path, dark:Path
}
struct ShotViewer:View {
    let image:Image
    @State private var expanded=false
    @State private var zoom:CGFloat=1
    var body:some View {
        Button {zoom=1;expanded=true} label:{
            image.resizable().scaledToFit().frame(maxWidth:.infinity,maxHeight:245)
                .overlay(alignment:.bottomTrailing){Image(systemName:"arrow.up.left.and.arrow.down.right").padding(9).background(.black.opacity(0.65),in:Circle()).foregroundStyle(.white).padding(5)}
        }.buttonStyle(.plain).accessibilityLabel("Enlarge screenshot")
        .fullScreenCover(isPresented:$expanded){
            ZStack(alignment:.topTrailing){
                Color.black.ignoresSafeArea()
                GeometryReader { geo in
                    ScrollView([.horizontal,.vertical],showsIndicators:false){
                        image.resizable().scaledToFit().frame(width:geo.size.width*zoom,height:geo.size.height*zoom)
                            .onTapGesture(count:2){zoom=zoom==1 ? 2.5:1}
                    }.simultaneousGesture(MagnificationGesture().onChanged{v in zoom=min(5,max(1,v))})
                }
                Button("Done"){expanded=false}.padding().background(.black.opacity(0.75),in:Capsule()).foregroundStyle(.white).padding()
            }
        }
    }
}
struct SitePhoto:View {
    let place:Place
    var body: some View {
        if let path=place.shot,!path.isEmpty,let url=URL(string:path) {
            AsyncImage(url:url){ phase in
                if let image=phase.image {
                    ShotViewer(image:image)
                } else if phase.error != nil { Link("View screenshot online",destination:url) }
                else { ProgressView() }
            }.id(path)
        }
    }
}
struct World: Decodable, Sendable {
    let tiles:[DayTile], buildings:[BlockModel]
    let detail: [MapBatch]
    let id, name, attribution: String
    let land, roads: [[[Double]]]
    let labels: [MapLabel]
    let points: [Place]
    static func load() -> World? {
        guard let url = Bundle.main.url(forResource: "map", withExtension: "json"), let bytes = try? Data(contentsOf: url) else { return nil }
        guard let world = try? JSONDecoder().decode(World.self, from: bytes),
              !world.points.isEmpty,
              world.points.allSatisfy({ $0.x.isFinite && $0.y.isFinite }),
              Set(world.points.map(\.id)).count == world.points.count else { return nil }
        return world
    }
}
let night = Color(red:0.045,green:0.055,blue:0.10)
let panel = Color(red:0.10,green:0.12,blue:0.18)
let sunset = Color(red:1,green:0.34,blue:0.65)
let aqua = Color(red:0.26,green:0.88,blue:0.89)
@main struct ViceNavApp: App {
    var body: some Scene { WindowGroup { RootView().preferredColorScheme(.dark) } }
}
struct RootView: View {
    @State private var world: World?
    @State private var loading = true
    var body: some View {
        Group {
            if let world { NativeMap(world:world,onAddPin:{ pin in var custom=(try? JSONDecoder().decode([Place].self,from:UserDefaults.standard.data(forKey:"preview.customPins") ?? Data())) ?? [];custom.append(pin);if let data=try? JSONEncoder().encode(custom){UserDefaults.standard.set(data,forKey:"preview.customPins")};self.world=World(tiles:world.tiles,buildings:world.buildings,detail:world.detail,id:world.id,name:world.name,attribution:world.attribution,land:world.land,roads:world.roads,labels:world.labels,points:world.points+[pin])}) }
            else if loading { VStack(spacing: 16) { ProgressView().tint(aqua); Text("Loading offline map").foregroundStyle(.secondary) }.frame(maxWidth:.infinity,maxHeight:.infinity).background(night) }
            else { VStack(spacing:14) { Image(systemName:"map").font(.system(size:44)); Text("Map data unavailable").font(.title2); Text("Reinstall this preview using a verified build.").foregroundStyle(.secondary) }.padding() }
        }.task {
            guard loading else { return }
            if let base = await Task.detached(priority: .userInitiated, operation:{World.load()}).value {let custom=(try? JSONDecoder().decode([Place].self,from:UserDefaults.standard.data(forKey:"preview.customPins") ?? Data())) ?? [];world=World(tiles:base.tiles,buildings:base.buildings,detail:base.detail,id:base.id,name:base.name,attribution:base.attribution,land:base.land,roads:base.roads,labels:base.labels,points:base.points+custom)}
            loading = false
        }
    }
}
struct NativeMap: View {
    let world: World
    let onAddPin:(Place)->Void
    private let positions: [Float]
    private let landPath: Path

    private let roadSegments: [Float]
    private let categoryTypes: [String]
    private let categoryMasks:[String:IndexSet]
    private func visibleMask()->[UInt8] {
        let all=IndexSet(integersIn:0..<world.points.count)
        if filters.contains("All"){return [UInt8](repeating:1,count:world.points.count)}
        var matched=filters.isEmpty ? IndexSet():all
        let groups=Dictionary(grouping:filters){t in
            if t=="Screenshots" || t=="Inside buildings"{return t}
            return t.hasPrefix("District · ") ? "Area":"Kind"
        }
        for group in groups.values{
            var subset=IndexSet()
            for name in group{subset.formUnion(categoryMasks[name] ?? IndexSet())}
            matched.formIntersection(subset)
        }
        var mask=[UInt8](repeating:0,count:world.points.count)
        for i in matched {mask[i]=1}
        return mask
    }
    init(world: World,onAddPin:@escaping(Place)->Void) {
        self.world = world;self.onAddPin=onAddPin
        self.positions = world.points.flatMap { [$0.x, $0.y] }
        var masks=[String:IndexSet]()
        for (i,p) in world.points.enumerated(){
            for tag in (p.tags ?? [])+[p.detailCategory]{masks[tag,default:IndexSet()].insert(i)}
        }
        let first=["All","None","Screenshots","Inside buildings"]
        self.categoryTypes=first+masks.keys.filter{!first.contains($0)}.sorted()
        self.categoryMasks=masks
        self.landPath = Self.makePath(world.land, closed:true)

        self.roadSegments = world.roads.flatMap { line in zip(line,line.dropFirst()).flatMap { (a,b) in a.count>=2 && b.count>=2 ? [Float(a[0]),Float(a[1]),Float(b[0]),Float(b[1])] : [] } }
    }
    private static func makePath(_ shapes: [[[Double]]], closed: Bool) -> Path {
        var path = Path()
        for shape in shapes {
            let vertices = shape.filter { $0.count >= 2 && $0[0].isFinite && $0[1].isFinite }
            guard let first = vertices.first else { continue }
            path.move(to: CGPoint(x: CGFloat(first[0]), y: CGFloat(first[1])))
            for v in vertices.dropFirst() { path.addLine(to: CGPoint(x:CGFloat(v[0]), y:CGFloat(v[1]))) }
            if closed { path.closeSubpath() }
        }
        return path
    }
    @State private var center = CGPoint(x:600,y:500)
    @State private var zoom: CGFloat = 1.0
    @State private var dragOffset: CGSize = .zero
    @State private var bearing: Double = 0
    @State private var rotationOrigin: Double?
    @State private var routeStart: Int?
    @State private var routeEnd: Int?
    @State private var customStart:CGPoint?
    @State private var routePoints:[CGPoint]=[]
    @State private var routeBusy=false
    @State private var showMusic = false
    @StateObject private var radio = LocalRadio()
    @State private var magnificationOrigin: CGFloat?
    @State private var selection: Int? = nil
    @State private var filters: Set<String> = ["All"]
    @State private var filterQuery = ""
    @State private var showTracker=false
    @State private var trackerMode="Missions"
    @State private var trackerQuery=""
    @State private var showPinDialog=false
    @State private var pinName=""
    @State private var showBlocks=true
    @State private var building:BlockModel?
    @State private var choosePhoto=false
    @State private var photoTarget:String?
    @State private var photoVersion=0
    private func photoURL(_ id:String)->URL {FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("LocationPhotos",isDirectory:true).appendingPathComponent(id.replacingOccurrences(of:"/",with:"_")+".jpg")}
    private func photo(_ id:String)->UIImage?{_ = photoVersion;return UIImage(contentsOfFile:photoURL(id).path)}
    private func attachPhoto(_ url:URL){guard let id=photoTarget else{return};let scope=url.startAccessingSecurityScopedResource();defer{if scope{url.stopAccessingSecurityScopedResource()}};guard let img=UIImage(contentsOfFile:url.path),let data=img.jpegData(compressionQuality:0.8)else{return};let target=photoURL(id);do{try FileManager.default.createDirectory(at:target.deletingLastPathComponent(),withIntermediateDirectories:true);try data.write(to:target,options:.atomic);photoVersion += 1}catch{}}
    private func addPin(){let name=pinName.trimmingCharacters(in:.whitespacesAndNewlines);guard !name.isEmpty else{return};let p=Place(id:"personal-"+UUID().uuidString,name:String(name.prefix(80)),type:"custom",kind:"personal",area:"Personal",confidence:"user",desc:"Saved personal location",x:Float(center.x),y:Float(center.y));onAddPin(p);pinName=""}
    @AppStorage("preview.favorites") private var favoriteData=Data()
    private var favorites:Set<String>{(try? JSONDecoder().decode(Set<String>.self,from:favoriteData)) ?? []}
    private func favorite(_ p:Place){var f=favorites;if f.contains(p.id){f.remove(p.id)}else{f.insert(p.id)};favoriteData=(try? JSONEncoder().encode(f)) ?? Data()}
    @State private var tilted = false
    @State private var showFilters = false
    @State private var query = ""
    @State private var showSearch = false
    @State private var showProgress = false
    @State private var showAttribution = false
    @AppStorage("preview.completed") private var completedData = Data()
    private var completed: Set<String> { (try? JSONDecoder().decode(Set<String>.self,from:completedData)) ?? [] }
    private var types: [String] { categoryTypes }
    private var pitchScale: CGFloat { tilted ? 0.58 : 1 }
    private func scale(_ size: CGSize) -> CGFloat { min(size.width/1200,size.height/1000)*zoom*0.88 }
    private func screen(_ x: CGFloat,_ y: CGFloat,_ size:CGSize) -> CGPoint {
        let s = scale(size)
        let a = CGFloat(bearing * .pi / 180)
        let dx = (x-center.x)*s, dy = (y-center.y)*s
        return CGPoint(x:dx*cos(a)-dy*sin(a)+size.width/2,y:(dx*sin(a)+dy*cos(a))*pitchScale+size.height/2)
    }
    private func indices(_ size:CGSize) -> [Int32] {
        let s = scale(size)
        guard s.isFinite, s > 0, center.x.isFinite, center.y.isFinite, zoom.isFinite else { return [] }
        let a = CGFloat(bearing * .pi / 180)
        let dx=(abs(cos(a))*size.width+abs(sin(a))*size.height/pitchScale)/(2*s)
        let dy=(abs(sin(a))*size.width+abs(cos(a))*size.height/pitchScale)/(2*s)
        let p=positions
        let mask = visibleMask()
        let capacity = p.count/2
        var out=[Int32](repeating:0,count:capacity)
        let n = p.withUnsafeBufferPointer { xy in mask.withUnsafeBufferPointer { m in out.withUnsafeMutableBufferPointer { o in
            vicenav_visible_pins(xy.baseAddress,m.baseAddress,capacity,Float(center.x-dx-12),Float(center.y-dy-12),Float(center.x+dx+12),Float(center.y+dy+12),Float(zoom),Int32(selection ?? -1),o.baseAddress,capacity)
        }}}
        let candidates = Array(out.prefix(max(0,min(n,capacity)))).filter { $0 >= 0 && Int($0) < capacity }
        var occupied = [CGPoint]()
        if let selection, candidates.contains(Int32(selection)) {
            let p=world.points[selection]; occupied.append(screen(CGFloat(p.x),CGFloat(p.y),size))
        }
        return candidates.filter { index in
            let i=Int(index)
            if selection==i {return true}
            let p=world.points[i], pt=screen(CGFloat(p.x),CGFloat(p.y),size)
            guard pt.x >= -20, pt.y >= -20, pt.x <= size.width+20, pt.y <= size.height+20 else {return false}
            if occupied.contains(where:{hypot($0.x-pt.x,$0.y-pt.y)<20}) {return false}
            occupied.append(pt); return true
        }
    }
    private var startPoint:CGPoint?{if let customStart{return customStart};guard let i=routeStart,world.points.indices.contains(i)else{return nil};let p=world.points[i];return CGPoint(x:CGFloat(p.x),y:CGFloat(p.y))}
    private func clearRoute(){routeStart=nil;routeEnd=nil;customStart=nil;routePoints=[];routeBusy=false}
    private func calculateRoute(_ i:Int){guard let a=startPoint,world.points.indices.contains(i)else{return};routeEnd=i;routePoints=[];routeBusy=true;let p=world.points[i],b=CGPoint(x:CGFloat(p.x),y:CGFloat(p.y));let segments=roadSegments
        DispatchQueue.global(qos:.userInitiated).async{var out=[Float](repeating:0,count:segments.count+4);let capacity=out.count;let count=segments.withUnsafeBufferPointer{input in out.withUnsafeMutableBufferPointer{output in vicenav_road_path(input.baseAddress,segments.count,Float(a.x),Float(a.y),Float(b.x),Float(b.y),output.baseAddress,capacity)}};let result=stride(from:0,to:min(Int(count),capacity),by:2).compactMap{j in j+1<capacity ? CGPoint(x:CGFloat(out[j]),y:CGFloat(out[j+1])):nil};DispatchQueue.main.async{if routeEnd==i && startPoint==a{routePoints=result;routeBusy=false}}}
    }
    private func bounds(_ p:CGPoint)->CGPoint { CGPoint(x:min(1300,max(-100,p.x)),y:min(1100,max(-100,p.y))) }
    private func choose(_ i:Int, recenter: Bool = false) { guard world.points.indices.contains(i) else { selection=nil; return }; let p=world.points[i]; selection=i; if recenter {zoom=max(zoom,24);center=CGPoint(x:CGFloat(p.x),y:CGFloat(p.y))}; UISelectionFeedbackGenerator().selectionChanged() }
    private func toggle(_ p:Place) { var c=completed; if c.contains(p.id){c.remove(p.id)}else{c.insert(p.id)}; completedData=(try? JSONEncoder().encode(c)) ?? Data(); UIImpactFeedbackGenerator(style:.light).impactOccurred() }
    private func glyph(_ type:String)->String { switch type.lowercased() {case "mission","missions":return "flag.fill";case "collectible","collectibles":return "diamond.fill";case "service","places":return "building.2.fill";case "vehicle":return "car.fill";case "activity","activities":return "star.fill";case "crime":return "exclamationmark.shield.fill";default:return "mappin"} }
    private func symbol(_ p:Place)->String {
        if p.detailCategory == "Gas stations" { return "fuelpump.fill" }
        if p.detailCategory == "ATMs" { return "banknote.fill" }
        switch p.kind {
        case "food": return "fork.knife"
        case "hotel","safehouse": return "house.fill"
        case "shop","clothing": return "bag.fill"
        case "bank","towatm": return "banknote.fill"
        case "vehicle","race","stunt","transport": return "car.fill"
        case "playlist": return "music.note"
        case "card","magazine","bookswap": return "book.fill"
        case "fishing": return "fish.fill"
        case "hoop": return "basketball.fill"
        default: return glyph(p.type)
        }
    }
    private func faces(_ size:CGSize)->[BuildingFace] {
        guard showBlocks,zoom >= 4 else{return []}
        let s=scale(size)
        var out=[BuildingFace]()
        for model in world.buildings {
            let mid=screen(model.cx,model.cy,size)
            let margin=(model.radius+model.rise)*s
            if !CGRect(origin:.zero,size:size).insetBy(dx:-margin,dy:-margin).contains(mid){continue}
            let h:CGFloat = tilted ? model.rise*s*0.815*min(1,(zoom-4)/5) : 0
            var roof=Path(), light=Path(), dark=Path()
            var depth=mid.y
            for r in model.rings {
                var a=screen(r[0],r[1],size)
                roof.move(to:CGPoint(x:a.x,y:a.y-h))
                for i in stride(from:2,to:r.count,by:2){
                    let b=screen(r[i],r[i+1],size)
                    let upper=CGPoint(x:b.x,y:b.y-h)
                    roof.addLine(to:upper)
                    depth=max(depth,b.y)
                    if h>0 && b.x<a.x {
                        var wall=Path()
                        wall.addLines([a,b,upper,CGPoint(x:a.x,y:a.y-h)])
                        wall.closeSubpath()
                        if b.y<a.y {light.addPath(wall)} else {dark.addPath(wall)}
                    }
                    a=b
                }
                roof.closeSubpath()
            }
            out.append(BuildingFace(model:model,depth:depth,roof:roof,light:light,dark:dark))
        }
        return out.sorted{$0.depth<$1.depth}
    }
    private func drawCity(_ ctx:inout GraphicsContext,_ transform:CGAffineTransform,_ size:CGSize) {
        let view=CGRect(origin:.zero,size:size).applying(transform.inverted())
        var layer=ctx
        layer.concatenate(transform)
        for t in world.tiles where t.z == (zoom>9 ? 2:0) {
            let rect=CGRect(x:t.x,y:t.y,width:t.size,height:t.size)
            if view.intersects(rect),let img=t.image(){layer.draw(Image(uiImage:img),in:rect.insetBy(dx:-0.015,dy:-0.015))}
        }
        let visible=faces(size)
        if tilted {
            for f in visible {
                let offset=f.model.rise*scale(size)*min(1,(zoom-4)/5)
                let shadow=f.roof.applying(CGAffineTransform(translationX:offset*0.34,y:offset*0.96))
                ctx.fill(shadow,with:.color(.black.opacity(0.20)),style:FillStyle(eoFill:true))
            }
        }
        for f in visible {
            if tilted {
                ctx.fill(f.dark,with:.color(Color(red:0.27,green:0.28,blue:0.42)))
                ctx.fill(f.light,with:.color(Color(red:0.55,green:0.56,blue:0.69)))
                ctx.fill(f.roof,with:.color(Color(red:0.86,green:0.84,blue:0.93)),style:FillStyle(eoFill:true))
                ctx.stroke(f.roof,with:.color(.black.opacity(0.45)),lineWidth:0.6)
            } else {
                ctx.stroke(f.roof,with:.color(.black.opacity(0.35)),lineWidth:0.7)
            }
        }
    }
    private func drawDetail(_ ctx: inout GraphicsContext, _ transform: CGAffineTransform, _ size: CGSize, _ scale: CGFloat) {
        let view = CGRect(origin: .zero, size: size).insetBy(dx: -6, dy: -6).applying(transform.inverted())
        for batch in world.detail where zoom >= batch.minZoom && view.intersects(batch.bounds) {
            let path = batch.path.applying(transform)
            if batch.width == 0 {
                ctx.fill(path, with: .color(batch.color), style: FillStyle(eoFill: true))
            } else {
                let weight = min(7, max(batch.width * 2, batch.width * scale))
                ctx.stroke(path, with: .color(batch.color), style: StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round))
            }
        }
    }
    private func pinColor(_ p:Place)->Color {
        if let n=p.rgb {return Color(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255)}
        if p.detailCategory == "ATMs" { return .mint }
        if p.detailCategory == "Gas stations" { return .orange }
        if p.id.hasPrefix("side-mission-") { return .purple }
        switch p.type.lowercased(){case "mission","missions","crime":return sunset;case "collectible","collectibles":return .yellow;default:return aqua} }
    var body: some View {
        GeometryReader { geo in
            let size=geo.size
            ZStack(alignment:.top) {
                Color(red:0.08,green:0.12,blue:0.18).ignoresSafeArea()
                Canvas { ctx, sz in
                    let done = completed
                    let s = scale(sz)
                    guard s.isFinite, s > 0, center.x.isFinite, center.y.isFinite else { return }
                    let angle = CGFloat(bearing * .pi / 180)
                    let a = s*cos(angle), b = s*sin(angle)*pitchScale, c = -s*sin(angle), d = a*pitchScale
                    let transform = CGAffineTransform(a:a,b:b,c:c,d:d,tx:sz.width/2-a*center.x-c*center.y,ty:sz.height/2-b*center.x-d*center.y)
                    drawCity(&ctx,transform,sz)
                    if let start=startPoint {
                        let a=screen(start.x,start.y,sz)
                        if let last=routeEnd,world.points.indices.contains(last){
                            let p=world.points[last],b=screen(CGFloat(p.x),CGFloat(p.y),sz)
                            if let first=routePoints.first,let final=routePoints.last{
                                var guide=Path();guide.move(to:screen(first.x,first.y,sz));for point in routePoints.dropFirst(){guide.addLine(to:screen(point.x,point.y,sz))}
                                ctx.stroke(guide,with:.color(sunset),style:StrokeStyle(lineWidth:4,lineCap:.round,lineJoin:.round))
                                var links=Path();links.move(to:a);links.addLine(to:screen(first.x,first.y,sz));links.move(to:screen(final.x,final.y,sz));links.addLine(to:b)
                                ctx.stroke(links,with:.color(aqua),style:StrokeStyle(lineWidth:2,dash:[5,5]))
                            }
                            ctx.draw(Text("B").font(.headline.bold()).foregroundColor(sunset),at:CGPoint(x:b.x,y:b.y-18))
                        }
                        ctx.draw(Text("A").font(.headline.bold()).foregroundColor(aqua),at:CGPoint(x:a.x,y:a.y-18))
                    }
                    for label in world.labels where zoom >= 1.5 { ctx.draw(Text(label.name.uppercased()).font(.system(size:10,weight:.semibold)).foregroundColor(.black.opacity(0.65)),at:screen(CGFloat(label.x),CGFloat(label.y),sz)) }
                    for index in indices(sz) { let i=Int(index), p=world.points[i], pt=screen(CGFloat(p.x),CGFloat(p.y),sz), active=selection==i, r:CGFloat=active ? 12 : (zoom>=3 ? 6:4)
                        let color=done.contains(p.id) ? Color.green : pinColor(p)
                        if active {ctx.fill(Path(ellipseIn:CGRect(x:pt.x-19,y:pt.y-19,width:38,height:38)),with:.color(color.opacity(0.28)))}
                        ctx.fill(Path(ellipseIn:CGRect(x:pt.x-r,y:pt.y-r,width:r*2,height:r*2)),with:.color(color))
                        if active || zoom>=3 { ctx.draw(Text(done.contains(p.id) ? "✓" : (p.icon ?? "•")).font(.system(size:active ? 13:8,weight:.bold)).foregroundColor(.black),at:pt) }
                    }
                }
                .accessibilityLabel("Offline map. Open search to select a location.")
                .gesture(DragGesture(minimumDistance:6).onChanged { v in
                    let s=scale(size)
                    guard s.isFinite, s > 0, v.translation.width.isFinite, v.translation.height.isFinite else { return }
                    let dx = (v.translation.width-dragOffset.width)/s, dy = (v.translation.height-dragOffset.height)/(s*pitchScale)
                    dragOffset=v.translation
                    let a = CGFloat(bearing * .pi / 180)
                    center=bounds(CGPoint(x:center.x-dx*cos(a)-dy*sin(a),y:center.y+dx*sin(a)-dy*cos(a)))
                }.onEnded{_ in dragOffset = .zero})
                .simultaneousGesture(MagnificationGesture().onChanged{v in guard v.isFinite, v > 0 else { return };if magnificationOrigin==nil{magnificationOrigin=zoom};zoom=min(72,max(0.35,(magnificationOrigin ?? zoom)*v))}.onEnded{_ in magnificationOrigin=nil})
                .simultaneousGesture(RotationGesture().onChanged{ v in
                    if rotationOrigin == nil { rotationOrigin=bearing }
                    bearing=((rotationOrigin ?? bearing)+v.degrees).truncatingRemainder(dividingBy:360)
                }.onEnded{_ in rotationOrigin=nil})
                .simultaneousGesture(SpatialTapGesture().onEnded{ v in
                    if let exact=indices(size).first(where:{ index in
                        let p=world.points[Int(index)]
                        let pt=screen(CGFloat(p.x),CGFloat(p.y),size)
                        return hypot(pt.x-v.location.x,pt.y-v.location.y)<9
                    }){choose(Int(exact));return}
                    if let hit=faces(size).reversed().first(where:{$0.roof.contains(v.location,eoFill:true) || $0.light.contains(v.location) || $0.dark.contains(v.location)}) {
                        selection=nil;building=hit.model;return
                    }
                    let shown=indices(size);selection=nil; if let i=shown.min(by:{a,b in let p=world.points[Int(a)],q=world.points[Int(b)],s=screen(CGFloat(p.x),CGFloat(p.y),size),t=screen(CGFloat(q.x),CGFloat(q.y),size); return hypot(s.x-v.location.x,s.y-v.location.y)<hypot(t.x-v.location.x,t.y-v.location.y) }) {
                        let p=world.points[Int(i)],pt=screen(CGFloat(p.x),CGFloat(p.y),size); if hypot(pt.x-v.location.x,pt.y-v.location.y)<25 {choose(Int(i))} else {selection=nil}
                    }
                })
                VStack(spacing:12) {
                    HStack { VStack(alignment:.leading,spacing:2){Text("VICENAV").font(.system(size:25,weight:.black,design:.rounded)).foregroundStyle(sunset);Text("LEONIDA • DAY").font(.system(size:10,weight:.semibold)).tracking(2).foregroundStyle(aqua)};Spacer();Button{showSearch=true}label:{Image(systemName:"magnifyingglass").font(.title3).padding(12).background(panel,in:Circle())}.accessibilityLabel("Search locations");Button{showTracker=true}label:{Image(systemName:"list.bullet.clipboard").font(.title3).padding(10).background(panel,in:Circle())}.accessibilityLabel("Mission and collectible tracker");Button{showProgress=true}label:{Image(systemName:"chart.bar.xaxis").font(.title3).padding(12).background(panel,in:Circle())}.accessibilityLabel("Your progress") }
                    HStack {
                        Button { filterQuery="";showFilters=true } label:{Label(filters.contains("All") ? "Filters" : filters.isEmpty ? "None" : "\(filters.count) filters",systemImage:"line.3.horizontal.decrease.circle").padding(10).background(panel,in:Capsule())}.accessibilityLabel("Map filters").accessibilityIdentifier("filterOpen")
                        Button{showMusic=true}label:{Label("Radio",systemImage:"music.note").padding(10).background(panel,in:Capsule())}.accessibilityLabel("Vice Radio").accessibilityIdentifier("radioOpen")
                        Spacer()
                        if startPoint != nil {Button("Clear route"){clearRoute()}.font(.caption)}
                    }
                    Spacer()
                    HStack {VStack(alignment:.leading,spacing:8){Button("Set center as A"){clearRoute();customStart=center};Button("Add pin here"){pinName="";showPinDialog=true}}.font(.caption).padding(8).background(panel,in:RoundedRectangle(cornerRadius:12));Spacer();VStack(spacing:8){Button{zoom=min(72,zoom*1.35)}label:{Image(systemName:"plus")};Button{zoom=max(0.35,zoom/1.35)}label:{Image(systemName:"minus")};Button{bearing=(bearing+45).truncatingRemainder(dividingBy:360)}label:{Image(systemName:"rotate.right")}.accessibilityLabel("Rotate map");Button{center=CGPoint(x:600,y:500);zoom=1;bearing=0;tilted=false}label:{Image(systemName:"location.north.line")}.accessibilityLabel("Reset map");Button{if !tilted && zoom<4 && selection==nil && startPoint==nil {center=CGPoint(x:686.5,y:432);zoom=44};tilted.toggle()}label:{Text(tilted ? "2D" : "3D").font(.caption.bold())}.accessibilityLabel("Toggle tilted map").accessibilityValue(Text(tilted ? "3D":"2D"))}.font(.title3.weight(.semibold)).buttonStyle(.borderless).padding(14).background(panel,in:RoundedRectangle(cornerRadius:22))}
                    if let i=selection, world.points.indices.contains(i) { let p=world.points[i]
                        ScrollView { VStack(alignment:.leading,spacing:11){Capsule().fill(.white.opacity(0.28)).frame(width:35,height:4).frame(maxWidth:.infinity);HStack{Image(systemName:symbol(p)).font(.title2).foregroundStyle(pinColor(p));VStack(alignment:.leading){Text(p.name).font(.title2.bold());Text(p.area.isEmpty ? p.type.capitalized:p.area).foregroundStyle(.secondary).font(.subheadline)};Spacer();Button{selection=nil}label:{Image(systemName:"xmark.circle.fill").foregroundStyle(.secondary).font(.title2)}};SitePhoto(place:p);if let picture=photo(p.id){ShotViewer(image:Image(uiImage:picture))};HStack{Button("Add photo"){photoTarget=p.id;choosePhoto=true}.fileImporter(isPresented:$choosePhoto,allowedContentTypes:[.image]){result in if case .success(let url)=result{attachPhoto(url)}};Spacer();Button{favorite(p)}label:{Label(favorites.contains(p.id) ? "Saved":"Save place",systemImage:favorites.contains(p.id) ? "bookmark.fill":"bookmark")}}.font(.caption);Text(p.desc).font(.subheadline).foregroundStyle(.secondary).lineLimit(3);HStack{Button("Set A"){clearRoute();routeStart=i}.buttonStyle(.bordered);Button("Set B"){calculateRoute(i)}.buttonStyle(.bordered).disabled(startPoint == nil || routeStart == i);if routeEnd != nil {Text(routeBusy ? "Finding road…" : routePoints.isEmpty ? "No connected guide" : "Community road guide").font(.caption).foregroundStyle(.secondary)}};Button{toggle(p)}label:{Label(completed.contains(p.id) ? "Undo completion":"Mark complete",systemImage:completed.contains(p.id) ? "arrow.uturn.backward":"checkmark").font(.headline).frame(maxWidth:.infinity).padding(14).background(sunset,in:RoundedRectangle(cornerRadius:15)).foregroundStyle(.black)}}
                            .padding(18)}.frame(maxHeight:size.height*0.53).background(panel,in:RoundedRectangle(cornerRadius:26)).transition(.move(edge:.bottom).combined(with:.opacity))
                    }
                    MiniRadioBar(radio:radio,open:{showMusic=true})
                    Button{showAttribution=true}label:{Text("Open GTA 6 Map • CC BY 4.0").font(.caption2).foregroundStyle(.secondary).padding(6).background(night.opacity(0.8),in:Capsule())}
                }.padding(15)
            }
            .sheet(item:$building){ b in
                NavigationStack {
                    List {
                        Text(tilted ? "Community footprint • estimated height" : "Community footprint")
                        ForEach(b.ids,id:\.self){ i in
                            let p=world.points[i]
                            VStack(alignment:.leading) {
                                Button(p.name){building=nil;choose(i)}
                                SitePhoto(place:p)
                            }.buttonStyle(.borderless)
                        }
                        ForEach(0..<4,id:\.self){ n in
                            let key=b.key+"-"+String(n)
                            if let img=photo(key){ShotViewer(image:Image(uiImage:img))}
                            Button(photo(key)==nil ? "Attach screenshot "+String(n+1):"Replace screenshot "+String(n+1)){photoTarget=key;choosePhoto=true}
                        }
                    }.navigationTitle("Building").toolbar{Button("Done"){building=nil}}
                    .fileImporter(isPresented:$choosePhoto,allowedContentTypes:[.image]){if case .success(let url)=$0{attachPhoto(url)}}
                }
            }
            .sheet(isPresented:$showFilters){NavigationStack{List{
                Toggle("Show building layer",isOn:$showBlocks)
                Text("Choose any types, then narrow by district, screenshots or buildings.").font(.caption)
                ForEach(types.filter { filterQuery.isEmpty || $0.localizedCaseInsensitiveContains(filterQuery) },id:\.self){type in Button{
                if type=="All" { filters=["All"]; showFilters=false }
                else if type=="None" { filters=[]; showFilters=false }
                else { filters.remove("All"); if filters.contains(type){filters.remove(type)}else{filters.insert(type)} }
                selection=nil
            }label:{HStack{Text(type);Spacer();if filters.contains(type) || (type=="None" && filters.isEmpty){Image(systemName:"checkmark")}}}.accessibilityLabel(type).accessibilityIdentifier("filter-"+type)}}.safeAreaInset(edge:.bottom){Button("Done"){filterQuery="";showFilters=false}.font(.headline).frame(maxWidth:.infinity).padding(16).background(panel).accessibilityIdentifier("filterDone")}.searchable(text:$filterQuery).navigationTitle("Map filters")}}
            .sheet(isPresented:$showSearch){NavigationStack{List{ForEach(Array(world.points.indices.filter{query.isEmpty || "\(world.points[$0].name) \(world.points[$0].area)".localizedCaseInsensitiveContains(query)}.prefix(150)),id:\.self){i in Button{showSearch=false;choose(i,recenter:true)}label:{VStack(alignment:.leading){Text(world.points[i].name);Text(world.points[i].area).font(.caption).foregroundStyle(.secondary)}}}}.searchable(text:$query).navigationTitle("Explore")}}
            .sheet(isPresented:$showTracker){NavigationStack{List{Picker("Tracker",selection:$trackerMode){Text("Missions").tag("Missions");Text("Collectibles").tag("Collectibles");Text("Saved").tag("Saved");Text("Pins").tag("Pins")}.pickerStyle(.segmented);ForEach(Array(world.points.indices.filter{i in let p=world.points[i];let category=p.type.lowercased();let match=trackerMode=="Saved" ? favorites.contains(p.id) : trackerMode=="Pins" ? p.kind=="personal" : trackerMode=="Missions" ? category.contains("mission") : category.contains("collectible");return match && (trackerQuery.isEmpty || p.name.localizedCaseInsensitiveContains(trackerQuery))}.prefix(300)),id:\.self){i in let p=world.points[i];HStack{Button{showTracker=false;choose(i,recenter:true)}label:{VStack(alignment:.leading){Text(p.name);Text(p.detailCategory).font(.caption).foregroundStyle(.secondary)}};Spacer();Button{toggle(p)}label:{Image(systemName:completed.contains(p.id) ? "checkmark.circle.fill":"circle")}.buttonStyle(.borderless)}}}.searchable(text:$trackerQuery).navigationTitle("Tracker").toolbar{ToolbarItem(placement:.confirmationAction){Button("Done"){showTracker=false}}}}}
            .sheet(isPresented:$showProgress){NavigationStack{VStack(spacing:22){Text("\(completed.count)").font(.system(size:65,weight:.black,design:.rounded)).foregroundStyle(sunset);Text("Locations completed");ProgressView(value:Double(min(completed.count,world.points.count)),total:Double(max(1,world.points.count))).tint(aqua);Text("Saved locally • manual tracking").foregroundStyle(.secondary);Spacer()}.padding(24).navigationTitle("Your progress")}}
            .sheet(isPresented:$showMusic){RadioSheet(radio:radio)}
            .alert("Add personal pin",isPresented:$showPinDialog){TextField("Location name",text:$pinName);Button("Add"){addPin()};Button("Cancel",role:.cancel){}}message:{Text("Save a pin at the current map center.")}
            .alert("Map attribution",isPresented:$showAttribution){Button("OK",role:.cancel){}}message:{Text("Open GTA 6 Map contributors • CC BY 4.0 https://creativecommons.org/licenses/by/4.0/ • Adapted roads and surfaces. Adapted community data; not official game assets or guaranteed accurate. https://github.com/fbritoferreira/gta6")}
        }
    }
}


struct RadioTrack: Codable, Identifiable {
    var id: String
    var file: String
    var name: String
}
final class LocalRadio: ObservableObject {
    @Published var title:String?
    @Published var artist=""
    @Published var album=""
    @Published var tags=""
    @Published var artwork:UIImage?
    @Published var playing=false
    @Published var error:String?
    @Published var tracks:[RadioTrack]=[]
    @Published var playlists:[String:[String]]=[:]
    @Published var activePlaylist:String?
    private var playOrder:[Int]{guard let name=activePlaylist,let ids=playlists[name]else{return Array(tracks.indices)};return ids.compactMap{id in tracks.firstIndex(where:{$0.id==id})}}
    @Published var index:Int?
    @Published var duration:Double=0
    @Published var elapsed:Double=0
    @Published var shuffle=false
    @Published var repeatTrack=false
    @Published var video=false
    @Published var importing=false
    let player=AVPlayer()
    private var endObserver:NSObjectProtocol?
    private var tick:Any?
    private let directory:URL = FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("ViceRadio",isDirectory:true)
    init() {
        try? FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        if let data=UserDefaults.standard.data(forKey:"radio.queue"), let saved=try? JSONDecoder().decode([RadioTrack].self,from:data) {
            tracks=saved.filter{FileManager.default.fileExists(atPath:directory.appendingPathComponent($0.file).path)}
        }
        endObserver=NotificationCenter.default.addObserver(forName:.AVPlayerItemDidPlayToEndTime,object:nil,queue:.main){[weak self] n in
            guard let self, let item=n.object as? AVPlayerItem, self.player.currentItem === item else{return}
            if self.repeatTrack {self.seekTo(0);self.player.play()}else{self.next(automatic:true)}
        }
        tick=player.addPeriodicTimeObserver(forInterval:CMTime(seconds:0.4,preferredTimescale:600),queue:.main){[weak self] _ in self?.refresh()}
        playlists=UserDefaults.standard.dictionary(forKey:"radio.playlists") as? [String:[String]] ?? [:]
        let commands=MPRemoteCommandCenter.shared()
        commands.playCommand.addTarget{[weak self] _ in DispatchQueue.main.async{self?.play()};return .success}
        commands.pauseCommand.addTarget{[weak self] _ in DispatchQueue.main.async{self?.pause()};return .success}
        commands.nextTrackCommand.addTarget{[weak self] _ in DispatchQueue.main.async{self?.next()};return .success}
        commands.previousTrackCommand.addTarget{[weak self] _ in DispatchQueue.main.async{self?.previous()};return .success}
        commands.changePlaybackPositionCommand.addTarget{[weak self] event in
            guard let event=event as? MPChangePlaybackPositionCommandEvent else{return .commandFailed}
            DispatchQueue.main.async{self?.seekTo(event.positionTime)};return .success
        }
    }
    deinit{if let endObserver{NotificationCenter.default.removeObserver(endObserver)};if let tick{player.removeTimeObserver(tick)}}
    private func persist(){if let data=try? JSONEncoder().encode(tracks){UserDefaults.standard.set(data,forKey:"radio.queue")}}
    private func copy(_ source:URL, name:String?=nil) throws -> RadioTrack {
        let scope=source.startAccessingSecurityScopedResource();defer{if scope{source.stopAccessingSecurityScopedResource()}}
        let id=UUID().uuidString
        let ext=source.pathExtension.lowercased()
        guard let type=UTType(filenameExtension:ext), type.conforms(to:.audio)||type.conforms(to:.movie)||type.conforms(to:.video) else{throw CocoaError(.fileReadUnsupportedScheme)}
        let file=id+"."+ext
        let destination=directory.appendingPathComponent(file)
        try FileManager.default.copyItem(at:source,to:destination)
        return RadioTrack(id:id,file:file,name:name ?? source.deletingPathExtension().lastPathComponent)
    }
    func importFiles(_ urls:[URL]) {
        guard !urls.isEmpty else{return}
        importing=true
        let shouldPlay=index == nil || !playing
        DispatchQueue.global(qos:.userInitiated).async{[weak self] in
            guard let self else{return}
            let results=urls.compactMap{try? self.copy($0)}
            DispatchQueue.main.async{
                self.importing=false
                self.append(results,autoplay:shouldPlay)
                if results.count != urls.count{self.error="Some files could not be imported."}
            }
        }
    }
    private func append(_ new:[RadioTrack],autoplay:Bool) {
        guard !new.isEmpty else{error="No supported audio or video files could be imported.";return}
        let start=tracks.count; tracks.append(contentsOf:new);persist()
        if autoplay{select(start)}
    }
    func drop(_ providers:[NSItemProvider])->Bool{
        let accepted=providers.filter{$0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier)||$0.hasItemConformingToTypeIdentifier(UTType.audio.identifier)||$0.hasItemConformingToTypeIdentifier(UTType.movie.identifier)}
        guard !accepted.isEmpty else{return false}
        for provider in accepted {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                provider.loadItem(forTypeIdentifier:UTType.fileURL.identifier,options:nil){[weak self] item,_ in
                    let url=(item as? URL) ?? (item as? Data).flatMap{URL(dataRepresentation:$0,relativeTo:nil)}
                    guard let url else{return}
                    DispatchQueue.main.async{self?.importFiles([url])}
                }
            }else if let type=provider.registeredTypeIdentifiers.first(where:{UTType($0)?.conforms(to:.audio)==true || UTType($0)?.conforms(to:.movie)==true}){
                provider.loadFileRepresentation(forTypeIdentifier:type){[weak self] url,_ in
                    guard let self,let url else{return}
                    let new=try? self.copy(url,name:provider.suggestedName)
                    DispatchQueue.main.async{if let new{self.append([new],autoplay:self.index==nil || !self.playing)}else{self.error="Unable to import dropped file."}}
                }
            }
        }; return true
    }
    func cover(_ url:URL) {
        guard let index,tracks.indices.contains(index) else{return}
        let scope=url.startAccessingSecurityScopedResource();defer{if scope{url.stopAccessingSecurityScopedResource()}}
        guard let image=UIImage(contentsOfFile:url.path),let bytes=image.jpegData(compressionQuality:0.8) else{error="Invalid cover image.";return}
        do{try bytes.write(to:directory.appendingPathComponent(tracks[index].id+".jpg"),options:.atomic); artwork=image;publishNowPlaying()}catch{self.error="Unable to save artwork."}
    }
    func select(_ i:Int) {
        guard tracks.indices.contains(i) else{return}
        let track=tracks[i];let url=directory.appendingPathComponent(track.file)
        let asset=AVURLAsset(url:url)
        let metadata=asset.commonMetadata + asset.metadata(forFormat:.id3Metadata)
        func field(_ keys:[String])->String?{
            metadata.first(where:{item in
                let common=item.commonKey?.rawValue.lowercased() ?? ""
                let identifier=item.identifier?.rawValue.lowercased() ?? ""
                return keys.contains(where:{common==$0 || identifier.hasSuffix("/"+$0)})
            })?.stringValue?.trimmingCharacters(in:.whitespacesAndNewlines)
        }
        title=field(["title","tit2"]) ?? track.name
        artist=field(["artist","tpe1"]) ?? "Unknown artist"
        album=field(["albumname","album","talb"]) ?? "Unknown album"
        tags=[field(["type","genre","tcon"]),field(["tracknumber","trck"]).map{"Track "+$0},field(["creationdate","tyer","tdrc"])].compactMap{$0}.joined(separator:" · ")
        let bytes=metadata.first(where:{$0.commonKey == .commonKeyArtwork || $0.identifier?.rawValue.lowercased().hasSuffix("/apic")==true})?.dataValue
        artwork=UIImage(contentsOfFile:directory.appendingPathComponent(track.id+".jpg").path) ?? bytes.flatMap{UIImage(data:$0)}
        video = !asset.tracks(withMediaType:.video).isEmpty && ["mp4","mov","m4v","mkv","webm","avi"].contains(url.pathExtension.lowercased())
        index=i;elapsed=0;duration=0;error=nil
        player.replaceCurrentItem(with:AVPlayerItem(asset:asset));play()
    }
    func play(){if index==nil{if !tracks.isEmpty{select(0)};return};do{try AVAudioSession.sharedInstance().setCategory(.playback);try AVAudioSession.sharedInstance().setActive(true);player.play();playing=true;publishNowPlaying()}catch{self.error="Audio session unavailable."}}
    func pause(){player.pause();playing=false;publishNowPlaying()}
    func toggle(){if playing{pause()}else{play()}}
    func seek(_ delta:Double){seekTo(elapsed+delta)}
    func seekTo(_ seconds:Double){guard seconds.isFinite,duration>0 else{return};elapsed=max(0,min(duration,seconds));player.seek(to:CMTime(seconds:elapsed,preferredTimescale:600));publishNowPlaying()}
    func savePlaylist(_ name:String){let n=name.trimmingCharacters(in:.whitespacesAndNewlines);guard !n.isEmpty else{return};playlists[n]=tracks.map(\.id);UserDefaults.standard.set(playlists,forKey:"radio.playlists")}
    func startPlaylist(_ name:String?){activePlaylist=name;if let first=playOrder.first{select(first)}}
    func next(automatic:Bool=false){guard let i=index else{play();return};let order=playOrder;let alternatives=order.filter{$0 != i};if shuffle,let next=alternatives.randomElement(){select(next)}else if let p=order.firstIndex(of:i),p+1<order.count{select(order[p+1])}else if !automatic,let first=order.first{select(first)}else{pause()}}
    func previous(){guard let i=index else{return};if elapsed>3{seekTo(0)}else{let order=playOrder;if let p=order.firstIndex(of:i),p>0{select(order[p-1])}else{seekTo(0)}}}
    func remove(_ i:Int){guard tracks.indices.contains(i),i != index else{return};let track=tracks.remove(at:i);try? FileManager.default.removeItem(at:directory.appendingPathComponent(track.file));if let current=index,i<current{index=current-1};persist()}
    func refresh(){
        if let item=player.currentItem {
            let time=item.duration.seconds
            if time.isFinite,time>0{duration=time}
            let pos=player.currentTime().seconds;if pos.isFinite{elapsed=max(0,pos)}
            if item.status == .failed {error="This media file could not be played.";playing=false}
            else if player.timeControlStatus == .playing {playing=true}
            else if player.timeControlStatus == .paused {playing=false}
        }
        publishNowPlaying()
    }
    private func publishNowPlaying(){
        guard let title else{return}
        var info:[String:Any]=[MPMediaItemPropertyTitle:title,MPMediaItemPropertyArtist:artist,MPMediaItemPropertyAlbumTitle:album,MPMediaItemPropertyPlaybackDuration:duration,MPNowPlayingInfoPropertyElapsedPlaybackTime:elapsed,MPNowPlayingInfoPropertyPlaybackRate:playing ? 1.0:0.0]
        if let image=artwork{info[MPMediaItemPropertyArtwork]=MPMediaItemArtwork(boundsSize:image.size){_ in image}}
        MPNowPlayingInfoCenter.default().nowPlayingInfo=info
    }
}
struct CoverTile:View {
    let artwork:UIImage?
    var body:some View { ZStack{
        RoundedRectangle(cornerRadius:18).fill(LinearGradient(colors:[sunset.opacity(0.75),panel,aqua.opacity(0.55)],startPoint:.topLeading,endPoint:.bottomTrailing))
        if let artwork{Image(uiImage:artwork).resizable().scaledToFill()}else{Image(systemName:"waveform").font(.system(size:42,weight:.medium)).foregroundStyle(.white)}
    }.clipShape(RoundedRectangle(cornerRadius:18)) }
}
struct RadioSheet: View {
    @ObservedObject var radio: LocalRadio
    @State private var importing=false
    @State private var choosingCover=false
    @State private var targeted=false
    @State private var scrubbing=false
    @State private var scrub=0.0
    @State private var namingPlaylist=false
    @State private var playlistName=""
    @Environment(\.dismiss) private var dismiss
    private func time(_ seconds:Double)->String {let s=max(0,Int(seconds.isFinite ? seconds:0));return String(format:"%d:%02d",s/60,s%60)}
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:16){
                    if radio.video { VideoPlayer(player:radio.player).frame(height:220).clipShape(RoundedRectangle(cornerRadius:20)) }
                    else {CoverTile(artwork:radio.artwork).aspectRatio(1,contentMode:.fit).frame(maxWidth:270).frame(maxWidth:.infinity)}
                    VStack(alignment:.leading,spacing:4){Text(radio.title ?? "Your music, your route").font(.title2.bold()).lineLimit(2);if radio.title != nil{Text(radio.artist+" · "+radio.album).foregroundStyle(.secondary);if !radio.tags.isEmpty{Text(radio.tags).font(.caption).foregroundStyle(.secondary)}}}
                    if let error=radio.error{Text(error).font(.caption).foregroundStyle(sunset)}
                    VStack(spacing:2){
                        if scrubbing{Text(time(scrub)).font(.caption.bold()).foregroundStyle(aqua).frame(maxWidth:.infinity)}
                        Slider(value:Binding(get:{scrubbing ? scrub : min(radio.elapsed,max(1,radio.duration))},set:{scrub=$0}),in:0...max(1,radio.duration),onEditingChanged:{editing in if editing{scrub=radio.elapsed;scrubbing=true}else{radio.seekTo(scrub);scrubbing=false}}).tint(sunset).disabled(radio.duration<=0).accessibilityLabel("Playback position")
                        HStack{Text(time(scrubbing ? scrub:radio.elapsed));Spacer();Text(time(radio.duration))}.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    HStack(spacing:26){Button{radio.shuffle.toggle()}label:{Image(systemName:"shuffle").foregroundStyle(radio.shuffle ? aqua:.secondary)}.accessibilityLabel("Shuffle");Button{radio.previous()}label:{Image(systemName:"backward.fill")}.accessibilityLabel("Previous track");Button{radio.toggle()}label:{Image(systemName:radio.playing ? "pause.circle.fill":"play.circle.fill").font(.system(size:58)).foregroundStyle(sunset)}.accessibilityLabel(radio.playing ? "Pause":"Play");Button{radio.next()}label:{Image(systemName:"forward.fill")}.accessibilityLabel("Next track");Button{radio.repeatTrack.toggle()}label:{Image(systemName:"repeat.1").foregroundStyle(radio.repeatTrack ? aqua:.secondary)}.accessibilityLabel("Repeat track")}.font(.title3).frame(maxWidth:.infinity).disabled(radio.tracks.isEmpty)
                    HStack{Button{importing=true}label:{Label("Import audio",systemImage:"plus.circle.fill")}.accessibilityLabel("Import audio").accessibilityIdentifier("radioImport");Spacer();if radio.index != nil{Button("Change cover"){choosingCover=true}.fileImporter(isPresented:$choosingCover,allowedContentTypes:[.image]){result in if case .success(let url)=result{radio.cover(url)}}}}.buttonStyle(.bordered)
                    Text(radio.importing ? "Importing…" : "Drop audio or video here").font(.subheadline.weight(.medium)).frame(maxWidth:.infinity).padding(18).background(targeted ? aqua.opacity(0.25):panel,in:RoundedRectangle(cornerRadius:14)).onDrop(of:[UTType.fileURL.identifier,UTType.audio.identifier,UTType.movie.identifier],isTargeted:$targeted){radio.drop($0)}
                    HStack{Text("Queue").font(.headline);Spacer();Menu("Playlists"){Button("All media"){radio.startPlaylist(nil)};ForEach(radio.playlists.keys.sorted(),id:\.self){name in Button(name){radio.startPlaylist(name)}};Button("Save queue as playlist"){playlistName="";namingPlaylist=true}}.disabled(radio.tracks.isEmpty)}
                    if let name=radio.activePlaylist{Text("Playing playlist: "+name).font(.caption).foregroundStyle(aqua)}
                    ForEach(radio.tracks.indices,id:\.self){i in let track=radio.tracks[i]
                        HStack{Button{if radio.index==i{radio.toggle()}else{radio.select(i)}}label:{HStack{Image(systemName:radio.index==i ? "waveform":"music.note");Text(track.name).lineLimit(1);Spacer();Image(systemName:radio.index==i && radio.playing ? "pause.fill":"play.fill")}}.foregroundStyle(radio.index==i ? aqua:.primary);if radio.index != i{Button{radio.remove(i)}label:{Image(systemName:"minus.circle")}.accessibilityLabel("Remove track")}}.padding(10).background(panel,in:RoundedRectangle(cornerRadius:10))
                    }
                }.padding(20)
            }.background(night).navigationTitle("Vice Radio").navigationBarTitleDisplayMode(.inline)
            .toolbar{ToolbarItem(placement:.confirmationAction){Button("Done"){dismiss()}.accessibilityIdentifier("radioDone")}}
            .fileImporter(isPresented:$importing,allowedContentTypes:[.audio,.movie,.video],allowsMultipleSelection:true){result in
                switch result{case .success(let urls):radio.importFiles(urls);case .failure:radio.error="Could not import media."}
            }
        }.presentationDragIndicator(.visible).alert("Save playlist",isPresented:$namingPlaylist){TextField("Playlist name",text:$playlistName);Button("Save"){radio.savePlaylist(playlistName)};Button("Cancel",role:.cancel){}}
    }
}

struct MiniRadioBar:View{
    @ObservedObject var radio:LocalRadio
    var open:()->Void
    @State private var targeted=false
    @State private var current=0.0
    @State private var scrubbing=false
    var body:some View{
        VStack(spacing:2){
            HStack(spacing:12){Button(action:open){HStack{CoverTile(artwork:radio.artwork).frame(width:44,height:44);VStack(alignment:.leading){Text(radio.title ?? "Your music").font(.subheadline.bold()).lineLimit(1);Text(radio.title == nil ? "Drop or import music":radio.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)};Spacer()}}.buttonStyle(.plain);Button{radio.toggle()}label:{Image(systemName:radio.playing ? "pause.fill":"play.fill").font(.title3)}.disabled(radio.tracks.isEmpty)}
            if radio.duration>0{HStack{if scrubbing{Text(String(format:"%d:%02d",Int(current)/60,Int(current)%60)).font(.caption2.monospacedDigit()).foregroundStyle(aqua)};Slider(value:Binding(get:{scrubbing ? current:min(radio.elapsed,radio.duration)},set:{current=$0}),in:0...max(1,radio.duration),onEditingChanged:{editing in if editing{current=radio.elapsed;scrubbing=true}else{radio.seekTo(current);scrubbing=false}}).tint(sunset).accessibilityLabel("Mini-player playback position")}}
        }.padding(10).background(targeted ? aqua.opacity(0.25):panel,in:RoundedRectangle(cornerRadius:16)).onDrop(of:[UTType.fileURL.identifier,UTType.audio.identifier,UTType.movie.identifier],isTargeted:$targeted){radio.drop($0)}
    }
}
