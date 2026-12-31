import SwiftUI
import UIKit
import AVFoundation
import Combine
import UniformTypeIdentifiers

struct Place: Codable, Identifiable, Sendable {
    let id, name, type, kind, area, confidence, desc: String
    let x, y: Float
}
struct MapLabel: Codable, Sendable { let name: String; let x, y: Double }
struct World: Codable, Sendable {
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
            if let world { NativeMap(world: world) }
            else if loading { VStack(spacing: 16) { ProgressView().tint(aqua); Text("Loading offline map").foregroundStyle(.secondary) }.frame(maxWidth:.infinity,maxHeight:.infinity).background(night) }
            else { VStack(spacing:14) { Image(systemName:"map").font(.system(size:44)); Text("Map data unavailable").font(.title2); Text("Reinstall this preview using a verified build.").foregroundStyle(.secondary) }.padding() }
        }.task {
            guard loading else { return }
            world = await Task.detached(priority: .userInitiated) { World.load() }.value
            loading = false
        }
    }
}
struct NativeMap: View {
    let world: World
    private let positions: [Float]
    private let landPath: Path
    private let roadPath: Path
    private let categoryTypes: [String]
    private let categoryMasks: [String:[UInt8]]
    init(world: World) {
        self.world = world
        self.positions = world.points.flatMap { [$0.x, $0.y] }
        let types = ["All"] + Set(world.points.map(\.type)).sorted()
        self.categoryTypes = types
        self.categoryMasks = Dictionary(uniqueKeysWithValues: (types + ["None"]).map { type in (type, world.points.map { UInt8(type == "All" || $0.type == type ? 1 : 0) }) })
        self.landPath = Self.makePath(world.land, closed:true)
        self.roadPath = Self.makePath(world.roads, closed:false)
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
    @State private var showMusic = false
    @StateObject private var radio = LocalRadio()
    @State private var magnificationOrigin: CGFloat?
    @State private var selection: Int? = nil
    @State private var filter = "All"
    @State private var showFilters = false
    @State private var query = ""
    @State private var showSearch = false
    @State private var showProgress = false
    @State private var showAttribution = false
    @AppStorage("preview.completed") private var completedData = Data()
    private var completed: Set<String> { (try? JSONDecoder().decode(Set<String>.self,from:completedData)) ?? [] }
    private var types: [String] { categoryTypes }
    private func scale(_ size: CGSize) -> CGFloat { min(size.width/1200,size.height/1000)*zoom }
    private func screen(_ x: CGFloat,_ y: CGFloat,_ size:CGSize) -> CGPoint {
        let s = scale(size)
        let a = CGFloat(bearing * .pi / 180)
        let dx = (x-center.x)*s, dy = (y-center.y)*s
        return CGPoint(x:dx*cos(a)-dy*sin(a)+size.width/2,y:dx*sin(a)+dy*cos(a)+size.height/2)
    }
    private func indices(_ size:CGSize) -> [Int32] {
        let s = scale(size)
        guard s.isFinite, s > 0, center.x.isFinite, center.y.isFinite, zoom.isFinite else { return [] }
        let a = CGFloat(bearing * .pi / 180)
        let dx=(abs(cos(a))*size.width+abs(sin(a))*size.height)/(2*s)
        let dy=(abs(sin(a))*size.width+abs(cos(a))*size.height)/(2*s)
        let p=positions,mask=categoryMasks[filter] ?? Array(repeating:0,count:world.points.count)
        let capacity = p.count/2
        var out=[Int32](repeating:0,count:capacity)
        let n = p.withUnsafeBufferPointer { xy in mask.withUnsafeBufferPointer { m in out.withUnsafeMutableBufferPointer { o in
            vicenav_visible_pins(xy.baseAddress,m.baseAddress,capacity,Float(center.x-dx-12),Float(center.y-dy-12),Float(center.x+dx+12),Float(center.y+dy+12),Float(zoom),Int32(selection ?? -1),o.baseAddress,capacity)
        }}}
        return Array(out.prefix(max(0,min(n,capacity)))).filter { $0 >= 0 && Int($0) < capacity }
    }
    private func bounds(_ p:CGPoint)->CGPoint { CGPoint(x:min(1300,max(-100,p.x)),y:min(1100,max(-100,p.y))) }
    private func choose(_ i:Int, recenter: Bool = false) { guard world.points.indices.contains(i) else { selection=nil; return }; let p=world.points[i]; selection=i; if recenter {center=CGPoint(x:CGFloat(p.x),y:CGFloat(p.y))}; UISelectionFeedbackGenerator().selectionChanged() }
    private func toggle(_ p:Place) { var c=completed; if c.contains(p.id){c.remove(p.id)}else{c.insert(p.id)}; completedData=(try? JSONEncoder().encode(c)) ?? Data(); UIImpactFeedbackGenerator(style:.light).impactOccurred() }
    private func glyph(_ type:String)->String { switch type.lowercased() {case "mission","missions":return "flag.fill";case "collectible","collectibles":return "diamond.fill";case "service","places":return "building.2.fill";case "vehicle":return "car.fill";case "activity","activities":return "star.fill";case "crime":return "exclamationmark.shield.fill";default:return "mappin"} }
    private func symbol(_ p:Place)->String {
        switch p.kind {
        case "food": return "fork.knife"
        case "hotel","safehouse": return "house.fill"
        case "shop","clothing": return "bag.fill"
        case "bank": return "building.columns.fill"
        case "vehicle","race","stunt","transport": return "car.fill"
        case "playlist": return "music.note"
        case "card","magazine","bookswap": return "book.fill"
        case "fishing": return "fish.fill"
        case "hoop": return "basketball.fill"
        default: return glyph(p.type)
        }
    }
    private func pinColor(_ p:Place)->Color { switch p.type.lowercased(){case "mission","missions","crime":return sunset;case "collectible","collectibles":return .yellow;default:return aqua} }
    var body: some View {
        GeometryReader { geo in
            let size=geo.size
            ZStack(alignment:.top) {
                night.ignoresSafeArea()
                Canvas { ctx, sz in
                    let done = completed
                    let s = scale(sz)
                    guard s.isFinite, s > 0, center.x.isFinite, center.y.isFinite else { return }
                    let angle = CGFloat(bearing * .pi / 180)
                    let a = s*cos(angle), b = s*sin(angle), c = -b, d = a
                    let transform = CGAffineTransform(a:a,b:b,c:c,d:d,tx:sz.width/2-a*center.x-c*center.y,ty:sz.height/2-b*center.x-d*center.y)
                    let land = landPath.applying(transform)
                    ctx.fill(land,with:.color(Color(red:0.12,green:0.19,blue:0.23)))
                    ctx.stroke(land,with:.color(aqua.opacity(0.22)),lineWidth:0.7)
                    ctx.stroke(roadPath.applying(transform),with:.color(.white.opacity(0.14)),lineWidth:max(0.45,min(2,s*0.65)))
                    if let first=routeStart, world.points.indices.contains(first) {
                        let p=world.points[first], point=screen(CGFloat(p.x),CGFloat(p.y),sz)
                        if let last=routeEnd, world.points.indices.contains(last) {
                            let q=world.points[last], end=screen(CGFloat(q.x),CGFloat(q.y),sz)
                            var line=Path(); line.move(to:point); line.addLine(to:end)
                            ctx.stroke(line,with:.color(sunset),style:StrokeStyle(lineWidth:3,lineCap:.round,dash:[7,5]))
                            ctx.draw(Text("B").font(.headline.bold()).foregroundColor(sunset),at:CGPoint(x:end.x,y:end.y-18))
                        }
                        ctx.draw(Text("A").font(.headline.bold()).foregroundColor(aqua),at:CGPoint(x:point.x,y:point.y-18))
                    }
                    for label in world.labels where zoom >= 1.5 { ctx.draw(Text(label.name.uppercased()).font(.system(size:10,weight:.semibold)).foregroundColor(.white.opacity(0.5)),at:screen(CGFloat(label.x),CGFloat(label.y),sz)) }
                    for index in indices(sz) { let i=Int(index), p=world.points[i], pt=screen(CGFloat(p.x),CGFloat(p.y),sz), active=selection==i, r:CGFloat=active ? 12 : (zoom>=3 ? 6:4)
                        let color=done.contains(p.id) ? Color.green : pinColor(p)
                        if active {ctx.fill(Path(ellipseIn:CGRect(x:pt.x-19,y:pt.y-19,width:38,height:38)),with:.color(color.opacity(0.28)))}
                        ctx.fill(Path(ellipseIn:CGRect(x:pt.x-r,y:pt.y-r,width:r*2,height:r*2)),with:.color(color))
                        if active || zoom>=3 { ctx.draw(Text(Image(systemName:done.contains(p.id) ? "checkmark" : symbol(p))).font(.system(size:active ? 13:8,weight:.bold)).foregroundColor(.black),at:pt) }
                    }
                }
                .accessibilityLabel("Offline map. Open search to select a location.")
                .gesture(DragGesture(minimumDistance:6).onChanged { v in
                    let s=scale(size)
                    guard s.isFinite, s > 0, v.translation.width.isFinite, v.translation.height.isFinite else { return }
                    let dx = (v.translation.width-dragOffset.width)/s, dy = (v.translation.height-dragOffset.height)/s
                    dragOffset=v.translation
                    let a = CGFloat(bearing * .pi / 180)
                    center=bounds(CGPoint(x:center.x-dx*cos(a)-dy*sin(a),y:center.y+dx*sin(a)-dy*cos(a)))
                }.onEnded{_ in dragOffset = .zero})
                .simultaneousGesture(MagnificationGesture().onChanged{v in guard v.isFinite, v > 0 else { return };if magnificationOrigin==nil{magnificationOrigin=zoom};zoom=min(18,max(0.65,(magnificationOrigin ?? zoom)*v))}.onEnded{_ in magnificationOrigin=nil})
                .simultaneousGesture(RotationGesture().onChanged{ v in
                    if rotationOrigin == nil { rotationOrigin=bearing }
                    bearing=((rotationOrigin ?? bearing)+v.degrees).truncatingRemainder(dividingBy:360)
                }.onEnded{_ in rotationOrigin=nil})
                .simultaneousGesture(SpatialTapGesture().onEnded{ v in
                    let shown=indices(size); if let i=shown.min(by:{a,b in let p=world.points[Int(a)],q=world.points[Int(b)],s=screen(CGFloat(p.x),CGFloat(p.y),size),t=screen(CGFloat(q.x),CGFloat(q.y),size); return hypot(s.x-v.location.x,s.y-v.location.y)<hypot(t.x-v.location.x,t.y-v.location.y) }) {
                        let p=world.points[Int(i)],pt=screen(CGFloat(p.x),CGFloat(p.y),size); if hypot(pt.x-v.location.x,pt.y-v.location.y)<25 {choose(Int(i))} else {selection=nil}
                    }
                })
                VStack(spacing:12) {
                    HStack { VStack(alignment:.leading,spacing:2){Text("VICENAV").font(.system(size:25,weight:.black,design:.rounded)).foregroundStyle(sunset);Text("LEONIDA • OFFLINE").font(.system(size:10,weight:.semibold)).tracking(2).foregroundStyle(aqua)};Spacer();Button{showSearch=true}label:{Image(systemName:"magnifyingglass").font(.title3).padding(12).background(panel,in:Circle())}.accessibilityLabel("Search locations");Button{showProgress=true}label:{Image(systemName:"chart.bar.xaxis").font(.title3).padding(12).background(panel,in:Circle())}.accessibilityLabel("Your progress") }
                    HStack {
                        Button { showFilters=true } label:{Label(filter == "All" ? "Filters" : filter.capitalized,systemImage:"line.3.horizontal.decrease.circle").padding(10).background(panel,in:Capsule())}.accessibilityLabel("Map filters")
                        Button{showMusic=true}label:{Label("Radio",systemImage:"music.note").padding(10).background(panel,in:Capsule())}.accessibilityLabel("Vice Radio")
                        Spacer()
                        if routeStart != nil {Button("Clear route"){routeStart=nil;routeEnd=nil}.font(.caption)}
                    }
                    Spacer()
                    HStack {Spacer();VStack(spacing:8){Button{zoom=min(18,zoom*1.35)}label:{Image(systemName:"plus")};Button{zoom=max(0.65,zoom/1.35)}label:{Image(systemName:"minus")};Button{bearing=(bearing+45).truncatingRemainder(dividingBy:360)}label:{Image(systemName:"rotate.right")}.accessibilityLabel("Rotate map");Button{center=CGPoint(x:600,y:500);zoom=1;bearing=0}label:{Image(systemName:"location.north.line")}.accessibilityLabel("Reset map")}.font(.title3.weight(.semibold)).padding(14).background(panel,in:RoundedRectangle(cornerRadius:22))}
                    if let i=selection, world.points.indices.contains(i) { let p=world.points[i]
                        VStack(alignment:.leading,spacing:11){Capsule().fill(.white.opacity(0.28)).frame(width:35,height:4).frame(maxWidth:.infinity);HStack{Image(systemName:symbol(p)).font(.title2).foregroundStyle(pinColor(p));VStack(alignment:.leading){Text(p.name).font(.title2.bold());Text(p.area.isEmpty ? p.type.capitalized:p.area).foregroundStyle(.secondary).font(.subheadline)};Spacer();Button{selection=nil}label:{Image(systemName:"xmark.circle.fill").foregroundStyle(.secondary).font(.title2)}};Text(p.desc).font(.subheadline).foregroundStyle(.secondary).lineLimit(3);HStack{Button("Set A"){routeStart=i;routeEnd=nil}.buttonStyle(.bordered);Button("Set B"){routeEnd=i}.buttonStyle(.bordered).disabled(routeStart == nil || routeStart == i);if routeEnd != nil {Text("Direct guide only").font(.caption).foregroundStyle(.secondary)}};Button{toggle(p)}label:{Label(completed.contains(p.id) ? "Undo completion":"Mark complete",systemImage:completed.contains(p.id) ? "arrow.uturn.backward":"checkmark").font(.headline).frame(maxWidth:.infinity).padding(14).background(sunset,in:RoundedRectangle(cornerRadius:15)).foregroundStyle(.black)}}
                            .padding(18).background(panel,in:RoundedRectangle(cornerRadius:26)).transition(.move(edge:.bottom).combined(with:.opacity))
                    }
                    if let title=radio.title { Button{showMusic=true}label:{HStack{Image(systemName:"music.note");Text(title).lineLimit(1);Spacer();Image(systemName:radio.playing ? "waveform":"pause.fill")}.padding(10).background(panel,in:RoundedRectangle(cornerRadius:14))} }
                    Button{showAttribution=true}label:{Text("Community map • CC BY 4.0 • preview").font(.caption2).foregroundStyle(.secondary).padding(6).background(night.opacity(0.8),in:Capsule())}
                }.padding(15)
            }
            .sheet(isPresented:$showFilters){NavigationStack{List{ForEach(types + ["None"],id:\.self){type in Button{filter=type;selection=nil;showFilters=false}label:{HStack{Text(type.capitalized);Spacer();if filter==type{Image(systemName:"checkmark")}}}.accessibilityLabel(type.capitalized)}}.navigationTitle("Map filters")}}
            .sheet(isPresented:$showSearch){NavigationStack{List{ForEach(Array(world.points.indices.filter{query.isEmpty || "\(world.points[$0].name) \(world.points[$0].area)".localizedCaseInsensitiveContains(query)}.prefix(150)),id:\.self){i in Button{showSearch=false;choose(i,recenter:true)}label:{VStack(alignment:.leading){Text(world.points[i].name);Text(world.points[i].area).font(.caption).foregroundStyle(.secondary)}}}}.searchable(text:$query).navigationTitle("Explore")}}
            .sheet(isPresented:$showProgress){NavigationStack{VStack(spacing:22){Text("\(completed.count)").font(.system(size:65,weight:.black,design:.rounded)).foregroundStyle(sunset);Text("Locations completed");ProgressView(value:Double(min(completed.count,world.points.count)),total:Double(max(1,world.points.count))).tint(aqua);Text("Saved locally • manual tracking").foregroundStyle(.secondary);Spacer()}.padding(24).navigationTitle("Your progress")}}
            .sheet(isPresented:$showMusic){RadioSheet(radio:radio)}
            .alert("Map attribution",isPresented:$showAttribution){Button("OK",role:.cancel){}}message:{Text("Open GTA 6 Map contributors • CC BY 4.0. Adapted community data; not official game assets or guaranteed accurate. https://github.com/fbritoferreira/gta6")}
        }
    }
}

final class LocalRadio: ObservableObject {
    @Published var title: String?
    @Published var playing = false
    @Published var error: String?
    private var player: AVAudioPlayer?
    private var scopedURL: URL?
    func load(_ url:URL) {
        let scoped=url.startAccessingSecurityScopedResource()
        do {
            let next=try AVAudioPlayer(contentsOf:url)
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)
            player?.stop()
            scopedURL?.stopAccessingSecurityScopedResource()
            scopedURL=scoped ? url : nil
            player=next; title=url.lastPathComponent; error=nil
            playing=next.play()
        } catch {if scoped {url.stopAccessingSecurityScopedResource()}; self.error="Unable to play this audio file."}
    }
    deinit { scopedURL?.stopAccessingSecurityScopedResource() }
    func toggle() {
        guard let player else {return}
        if player.isPlaying { player.pause();playing=false }
        else {playing=player.play()}
    }
    func seek(_ delta:Double) {
        guard let player else {return}
        player.currentTime=max(0,min(player.duration,player.currentTime+delta))
    }
    func refresh(){playing=player?.isPlaying ?? false}
}
struct RadioSheet: View {
    @ObservedObject var radio: LocalRadio
    @State private var importing=false
    @Environment(\.dismiss) private var dismiss
    private let clock=Timer.publish(every:1,on:.main,in:.common).autoconnect()
    var body: some View {
        NavigationStack {
            VStack(spacing:22) {
                Image(systemName:"music.note.list").font(.system(size:54)).foregroundStyle(sunset)
                Text(radio.title ?? "Choose an audio file").font(.title2.bold()).multilineTextAlignment(.center)
                if let error=radio.error {Text(error).foregroundStyle(.secondary)}
                HStack(spacing:32) {
                    Button{radio.seek(-15)}label:{Image(systemName:"gobackward.15")}
                    Button{radio.toggle()}label:{Image(systemName:radio.playing ? "pause.circle.fill":"play.circle.fill").font(.system(size:58))}
                    Button{radio.seek(15)}label:{Image(systemName:"goforward.15")}
                }.font(.title).disabled(radio.title == nil)
                Button{importing=true}label:{Label("Import audio",systemImage:"folder").font(.headline).padding()}
                Text("Play your own audio while exploring.").font(.footnote).foregroundStyle(.secondary)
                Spacer()
            }.padding(24).navigationTitle("Vice Radio")
             .toolbar{ToolbarItem(placement:.confirmationAction){Button("Done"){dismiss()}}}
             .fileImporter(isPresented:$importing,allowedContentTypes:[.audio]) { result in
                switch result {case .success(let url):radio.load(url);case .failure:radio.error="Could not open audio."}
             }
             .onReceive(clock){_ in radio.refresh()}
        }
    }
}
