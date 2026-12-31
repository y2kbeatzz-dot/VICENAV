import SwiftUI
import UIKit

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
    init(world: World) {
        self.world = world
        self.positions = world.points.flatMap { [$0.x, $0.y] }
        self.categoryTypes = ["All"] + Set(world.points.map(\.type)).sorted()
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
    @State private var dragOrigin: CGPoint?
    @State private var magnificationOrigin: CGFloat?
    @State private var selection: Int? = nil
    @State private var filter = "All"
    @State private var query = ""
    @State private var showSearch = false
    @State private var showProgress = false
    @State private var showAttribution = false
    @AppStorage("preview.completed") private var completedData = Data()
    private var completed: Set<String> { (try? JSONDecoder().decode(Set<String>.self,from:completedData)) ?? [] }
    private var types: [String] { categoryTypes }
    private func scale(_ size: CGSize) -> CGFloat { max(size.width/1200,size.height/1000)*zoom }
    private func screen(_ x: CGFloat,_ y: CGFloat,_ size:CGSize) -> CGPoint {
        let s = scale(size)
        return CGPoint(x:(x-center.x)*s+size.width/2,y:(y-center.y)*s+size.height/2)
    }
    private func indices(_ size:CGSize) -> [Int32] {
        let s = scale(size)
        guard s.isFinite, s > 0, center.x.isFinite, center.y.isFinite, zoom.isFinite else { return [] }
        let dx=size.width/(2*s),dy=size.height/(2*s)
        let p=positions,mask=world.points.map{UInt8(filter == "All" || $0.type == filter ? 1:0)}
        let capacity = p.count/2
        var out=[Int32](repeating:0,count:capacity)
        let n = p.withUnsafeBufferPointer { xy in mask.withUnsafeBufferPointer { m in out.withUnsafeMutableBufferPointer { o in
            vicenav_visible_pins(xy.baseAddress,m.baseAddress,capacity,Float(center.x-dx-12),Float(center.y-dy-12),Float(center.x+dx+12),Float(center.y+dy+12),Float(zoom),Int32(selection ?? -1),o.baseAddress,capacity)
        }}}
        return Array(out.prefix(max(0,min(n,capacity)))).filter { $0 >= 0 && Int($0) < capacity }
    }
    private func bounds(_ p:CGPoint)->CGPoint { CGPoint(x:min(1300,max(-100,p.x)),y:min(1100,max(-100,p.y))) }
    private func choose(_ i:Int) { guard world.points.indices.contains(i) else { selection=nil; return }; let p=world.points[i]; selection=i; withAnimation(.spring(response:0.32,dampingFraction:0.86)){ center=CGPoint(x:CGFloat(p.x),y:CGFloat(p.y)) }; UISelectionFeedbackGenerator().selectionChanged() }
    private func toggle(_ p:Place) { var c=completed; if c.contains(p.id){c.remove(p.id)}else{c.insert(p.id)}; completedData=(try? JSONEncoder().encode(c)) ?? Data(); UIImpactFeedbackGenerator(style:.light).impactOccurred() }
    private func glyph(_ type:String)->String { switch type {case "mission":return "flag.fill";case "collectible":return "diamond.fill";case "service":return "wrench.fill";case "vehicle":return "car.fill";case "activity":return "star.fill";default:return "mappin"} }
    private func pinColor(_ p:Place)->Color { p.type=="mission" ? sunset : (p.type=="collectible" ? .yellow : aqua) }
    var body: some View {
        GeometryReader { geo in
            let size=geo.size
            ZStack(alignment:.top) {
                night.ignoresSafeArea()
                Canvas { ctx, sz in
                    let done = completed
                    let s = scale(sz)
                    guard s.isFinite, s > 0, center.x.isFinite, center.y.isFinite else { return }
                    let transform = CGAffineTransform(a:s,b:0,c:0,d:s,tx:sz.width/2-center.x*s,ty:sz.height/2-center.y*s)
                    let land = landPath.applying(transform)
                    ctx.fill(land,with:.color(Color(red:0.12,green:0.19,blue:0.23)))
                    ctx.stroke(land,with:.color(aqua.opacity(0.22)),lineWidth:0.7)
                    ctx.stroke(roadPath.applying(transform),with:.color(.white.opacity(0.14)),lineWidth:max(0.45,min(2,s*0.65)))
                    for label in world.labels { ctx.draw(Text(label.name.uppercased()).font(.system(size:10,weight:.semibold)).foregroundColor(.white.opacity(0.5)),at:screen(CGFloat(label.x),CGFloat(label.y),sz)) }
                    for index in indices(sz) { let i=Int(index), p=world.points[i], pt=screen(CGFloat(p.x),CGFloat(p.y),sz), active=selection==i, r:CGFloat=active ? 12 : (zoom>=3 ? 6:4)
                        let color=done.contains(p.id) ? Color.green : pinColor(p)
                        if active {ctx.fill(Path(ellipseIn:CGRect(x:pt.x-19,y:pt.y-19,width:38,height:38)),with:.color(color.opacity(0.28)))}
                        ctx.fill(Path(ellipseIn:CGRect(x:pt.x-r,y:pt.y-r,width:r*2,height:r*2)),with:.color(color))
                        if active || zoom>=6 { ctx.draw(Image(systemName:done.contains(p.id) ? "checkmark" : glyph(p.type)),at:pt) }
                    }
                }
                .accessibilityLabel("Offline map. Open search to select a location.")
                .gesture(DragGesture(minimumDistance:6).onChanged { v in
                    if dragOrigin == nil { dragOrigin=center }; let s=scale(size), origin=dragOrigin ?? center
                    guard s.isFinite, s > 0, v.translation.width.isFinite, v.translation.height.isFinite else { return }
                    center=bounds(CGPoint(x:origin.x-v.translation.width/s,y:origin.y-v.translation.height/s))
                }.onEnded{_ in dragOrigin=nil})
                .simultaneousGesture(MagnificationGesture().onChanged{v in guard v.isFinite, v > 0 else { return };if magnificationOrigin==nil{magnificationOrigin=zoom};zoom=min(18,max(0.65,(magnificationOrigin ?? zoom)*v))}.onEnded{_ in magnificationOrigin=nil})
                .simultaneousGesture(SpatialTapGesture().onEnded{ v in
                    let shown=indices(size); if let i=shown.min(by:{a,b in let p=world.points[Int(a)],q=world.points[Int(b)],s=screen(CGFloat(p.x),CGFloat(p.y),size),t=screen(CGFloat(q.x),CGFloat(q.y),size); return hypot(s.x-v.location.x,s.y-v.location.y)<hypot(t.x-v.location.x,t.y-v.location.y) }) {
                        let p=world.points[Int(i)],pt=screen(CGFloat(p.x),CGFloat(p.y),size); if hypot(pt.x-v.location.x,pt.y-v.location.y)<25 {choose(Int(i))} else {selection=nil}
                    }
                })
                VStack(spacing:12) {
                    HStack { VStack(alignment:.leading,spacing:2){Text("VICENAV").font(.system(size:25,weight:.black,design:.rounded)).foregroundStyle(sunset);Text("LEONIDA • OFFLINE").font(.system(size:10,weight:.semibold)).tracking(2).foregroundStyle(aqua)};Spacer();Button{showSearch=true}label:{Image(systemName:"magnifyingglass").font(.title3).padding(12).background(panel,in:Circle())}.accessibilityLabel("Search locations");Button{showProgress=true}label:{Image(systemName:"chart.bar.xaxis").font(.title3).padding(12).background(panel,in:Circle())}.accessibilityLabel("Your progress") }
                    ScrollView(.horizontal,showsIndicators:false){HStack(spacing:8){ForEach(types,id:\.self){type in Button{filter=type;selection=nil}label:{Text(type.capitalized).font(.subheadline.weight(.semibold)).padding(.horizontal,15).padding(.vertical,10).background(filter==type ? sunset:panel,in:Capsule()).foregroundStyle(filter==type ? .black:.white)}}}}
                    Spacer()
                    HStack {Spacer();VStack(spacing:8){Button{zoom=min(18,zoom*1.35)}label:{Image(systemName:"plus")};Button{zoom=max(0.65,zoom/1.35)}label:{Image(systemName:"minus")};Button{withAnimation(.spring()){center=CGPoint(x:600,y:500);zoom=1}}label:{Image(systemName:"location.north.line")}}.font(.title3.weight(.semibold)).padding(14).background(panel,in:RoundedRectangle(cornerRadius:22))}
                    if let i=selection, world.points.indices.contains(i) { let p=world.points[i]
                        VStack(alignment:.leading,spacing:11){Capsule().fill(.white.opacity(0.28)).frame(width:35,height:4).frame(maxWidth:.infinity);HStack{Image(systemName:glyph(p.type)).font(.title2).foregroundStyle(pinColor(p));VStack(alignment:.leading){Text(p.name).font(.title2.bold());Text(p.area.isEmpty ? p.type.capitalized:p.area).foregroundStyle(.secondary).font(.subheadline)};Spacer();Button{selection=nil}label:{Image(systemName:"xmark.circle.fill").foregroundStyle(.secondary).font(.title2)}};Text(p.desc).font(.subheadline).foregroundStyle(.secondary);Button{toggle(p)}label:{Label(completed.contains(p.id) ? "Undo completion":"Mark complete",systemImage:completed.contains(p.id) ? "arrow.uturn.backward":"checkmark").font(.headline).frame(maxWidth:.infinity).padding(14).background(sunset,in:RoundedRectangle(cornerRadius:15)).foregroundStyle(.black)}}
                            .padding(18).background(panel,in:RoundedRectangle(cornerRadius:26)).transition(.move(edge:.bottom).combined(with:.opacity))
                    }
                    Button{showAttribution=true}label:{Text("Community map • CC BY 4.0 • preview").font(.caption2).foregroundStyle(.secondary).padding(6).background(night.opacity(0.8),in:Capsule())}
                }.padding(15)
            }.animation(.spring(response:0.36,dampingFraction:0.88),value:selection)
            .sheet(isPresented:$showSearch){NavigationStack{List{ForEach(Array(world.points.indices.filter{query.isEmpty || "\(world.points[$0].name) \(world.points[$0].area)".localizedCaseInsensitiveContains(query)}.prefix(150)),id:\.self){i in Button{showSearch=false;choose(i)}label:{VStack(alignment:.leading){Text(world.points[i].name);Text(world.points[i].area).font(.caption).foregroundStyle(.secondary)}}}}.searchable(text:$query).navigationTitle("Explore")}}
            .sheet(isPresented:$showProgress){NavigationStack{VStack(spacing:22){Text("\(completed.count)").font(.system(size:65,weight:.black,design:.rounded)).foregroundStyle(sunset);Text("Locations completed");ProgressView(value:Double(min(completed.count,world.points.count)),total:Double(max(1,world.points.count))).tint(aqua);Text("Saved locally • manual tracking").foregroundStyle(.secondary);Spacer()}.padding(24).navigationTitle("Your progress")}}
            .alert("Map attribution",isPresented:$showAttribution){Button("OK",role:.cancel){}}message:{Text("Open GTA 6 Map contributors • CC BY 4.0. Adapted community data; not official game assets or guaranteed accurate. https://github.com/fbritoferreira/gta6")}
        }
    }
}
