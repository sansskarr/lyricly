import SwiftUI

/// The second volume of the library: physical subjects, relationship studies,
/// and sixteen formal sculptures. Each is a finite action on the same stage.
extension VisualCueArtwork {
    private func roundBlock(_ rect: CGRect, radius: CGFloat = 16) -> Path {
        Path(roundedRect: rect, cornerRadius: radius)
    }

    private func band(_ path: Path, in c: inout GraphicsContext, width: CGFloat = 25, color: Color? = nil) {
        let style = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
        if color == nil || color == accent {
            silhouette(path.strokedPath(style), in: &c)
        } else {
            c.stroke(path, with: .color(color ?? accent), style: style)
        }
    }

    private func ring(_ radius: Double, in c: inout GraphicsContext, width: CGFloat = 25, color: Color? = nil) {
        band(disc(0, 0, radius), in: &c, width: width, color: color)
    }

    private func blade(length: Double = 135, breadth: Double = 65) -> Path {
        var p = Path(); p.move(to: CGPoint(x: 0, y: -length))
        p.addQuadCurve(to: CGPoint(x: 0, y: length * 0.45), control: CGPoint(x: -breadth, y: -20))
        p.addQuadCurve(to: CGPoint(x: 0, y: -length), control: CGPoint(x: breadth, y: -20))
        return p
    }

    private func arc(radius: Double, start: Double, end: Double) -> Path {
        var p = Path()
        p.addArc(center: .zero, radius: radius, startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false)
        return p
    }

    private func flare(in c: inout GraphicsContext, radius: Double, rays: Int, t: Double) {
        for i in 0..<rays {
            var ray = c; ray.rotate(by: .degrees(Double(i) * 360 / Double(rays) + t * 12))
            silhouette(roundBlock(CGRect(x: -12, y: -radius, width: 24, height: 45), radius: 12), in: &ray)
        }
    }

    func drawLibraryMotif(_ motif: VisualMotif, in c: inout GraphicsContext, t: Double) {
        if motif.isSignature {
            // The seed adjusts a fixed sculpture, never generates frame-local noise.
            let variant = Double((cue.variation ?? 0) % 7) - 3
            c.rotate(by: .degrees(variant * 3))
        }
        switch motif {
        case .longing:
            for side in [-1.0, 1.0] {
                var half = c; half.translateBy(x: side * (78 - t * 15), y: side * 26)
                half.rotate(by: .degrees(side < 0 ? 180 : 0))
                band(arc(radius: 78, start: 58, end: 302), in: &half, width: 32)
            }
            c.fill(disc(0, 0, 12), with: .color(paper))
        case .devotion:
            for i in 0..<3 {
                var layer = c; layer.rotate(by: .degrees(Double(i) * 60 + t * 8))
                band(Path(ellipseIn: CGRect(x: -55, y: -141, width: 110, height: 282)), in: &layer, width: 22)
            }
            c.fill(disc(0, 0, 26), with: .color(paper))
        case .trust:
            var arch = Path(); arch.move(to: CGPoint(x: -106, y: 65))
            arch.addLine(to: CGPoint(x: -106, y: -40))
            arch.addCurve(to: CGPoint(x: 106, y: -40), control1: CGPoint(x: -106, y: -155), control2: CGPoint(x: 106, y: -155))
            arch.addLine(to: CGPoint(x: 106, y: 65)); band(arch, in: &c, width: 31)
            silhouette(roundBlock(CGRect(x: -133, y: 23, width: 266, height: 100), radius: 32), in: &c)
            stroke([CGPoint(x: -39, y: 67), CGPoint(x: -5, y: 93), CGPoint(x: 49, y: 50)], in: &c, color: paper, width: 12)
        case .betrayal:
            for side in [-1.0, 1.0] {
                var half = c; half.translateBy(x: side * (10 + 20 * t), y: side * 12)
                half.scaleBy(x: side, y: 1)
                silhouette(polygon([(0,-140),(112,-97),(127,28),(66,120),(0,151),(15,61),(-15,15),(18,-42)]), in: &half)
            }
        case .healing:
            c.rotate(by: .degrees(-35 + t * 10))
            silhouette(roundBlock(CGRect(x: -146, y: -58, width: 292, height: 116), radius: 56), in: &c)
            c.fill(roundBlock(CGRect(x: -50, y: -49, width: 100, height: 98), radius: 16), with: .color(paper))
            for x in [-105.0, -80, 80, 105] {
                for y in [-18.0, 18] { cutout(disc(x, y, 5), in: &c) }
            }
        case .courage:
            silhouette(polygon([(0,-148),(131,-98),(111,44),(56,113),(0,152),(-56,113),(-111,44),(-131,-98)]), in: &c)
            var crest = c; crest.translateBy(x: 0, y: 10)
            crest.fill(polygon([(0,-90),(26,-23),(85,-11),(34,28),(48,90),(0,58),(-48,90),(-34,28),(-85,-11),(-26,-23)]), with: .color(paper))
        case .surrender:
            for side in [-1.0, 1.0] {
                var petal = c; petal.translateBy(x: side * 70, y: 35 - t * 22)
                petal.rotate(by: .degrees(side * (30 + t * 20)))
                silhouette(blade(length: 146, breadth: 122), in: &petal)
            }
            band(arc(radius: 80, start: 25, end: 155), in: &c, width: 18, color: paper)
        case .desire:
            for side in [-1.0, 1.0] {
                var loop = c; loop.translateBy(x: side * (52 - t * 15), y: 0)
                loop.rotate(by: .degrees(side * 28))
                band(Path(ellipseIn: CGRect(x: -66, y: -132, width: 132, height: 264)), in: &loop, width: 30)
            }
            c.fill(disc(0, 0, 19 + t * 7), with: .color(paper))
        case .regret:
            band(arc(radius: 116, start: -70, end: 230 + t * 15), in: &c, width: 32)
            silhouette(polygon([(-105,-106),(-148,-61),(-80,-51)]), in: &c)
            stroke([.zero, CGPoint(x: 0, y: -70)], in: &c, color: paper, width: 16)
            c.fill(disc(0, 0, 16), with: .color(paper))
        case .patience:
            // Sand gathers quietly between two generous, separated bowls.
            silhouette(polygon([(-126,-131),(126,-131),(72,-48),(0,-13),(-72,-48)]), in: &c)
            silhouette(polygon([(-126,135),(126,135),(80,56),(0,35),(-80,56)]), in: &c)
            stroke([CGPoint(x: 0, y: -12), CGPoint(x: 0, y: 29)], in: &c, color: paper, width: 10)
            c.fill(polygon([(-64,113),(64,113),(0,68-t*12)]), with: .color(paper))
        case .promise:
            for side in [-1.0, 1.0] {
                var link = c; link.translateBy(x: side * 53, y: 0)
                link.rotate(by: .degrees(side * 24))
                band(Path(ellipseIn: CGRect(x: -67, y: -106, width: 134, height: 212)), in: &link, width: 29)
            }
            stroke([CGPoint(x: -18, y: -7), CGPoint(x: 8, y: 17)], in: &c, color: paper, width: 15)
        case .gratitude:
            for i in 0..<5 {
                var petal = c; petal.rotate(by: .degrees(Double(i) * 72 + t * 9))
                petal.translateBy(x: 0, y: -69)
                silhouette(Path(ellipseIn: CGRect(x: -44, y: -75, width: 88, height: 150)), in: &petal)
            }
            c.fill(disc(0, 0, 49), with: .color(paper)); cutout(disc(0, 0, 17), in: &c)
        case .anger:
            silhouette(polygon([(-18,-156),(20,-80),(97,-133),(78,-47),(155,-28),(85,23),(129,95),(39,81),(14,155),(-29,84),(-105,121),(-80,38),(-153,9),(-77,-32),(-110,-110),(-34,-81)]), in: &c)
            c.fill(polygon([(-13,-63),(27,-19),(10,5),(43,61),(-26,20),(-5,-4)]), with: .color(paper))
        case .sadness:
            // A weighted crescent settles over one low, warm cutout.
            silhouette(disc(0, -12, 139), in: &c)
            cutout(disc(0, -71-t*8, 121), in: &c)
            c.fill(Path(ellipseIn: CGRect(x: -39, y: 73, width: 78, height: 37)), with: .color(paper))
        case .confusion:
            var knot = Path(); knot.move(to: CGPoint(x: -132, y: 97))
            knot.addCurve(to: CGPoint(x: 116, y: -62), control1: CGPoint(x: 134, y: 141), control2: CGPoint(x: -119, y: -145))
            knot.addCurve(to: CGPoint(x: -100, y: -83), control1: CGPoint(x: 176, y: 84), control2: CGPoint(x: -161, y: 113))
            knot.addCurve(to: CGPoint(x: 115, y: 117), control1: CGPoint(x: -133, y: -160), control2: CGPoint(x: 70, y: -150))
            band(knot, in: &c, width: 32)
            c.fill(disc(115, 117, 16), with: .color(paper))
        case .discovery:
            flare(in: &c, radius: 148, rays: 8, t: t)
            silhouette(disc(0, 0, 77), in: &c)
            c.fill(polygon([(0,-49),(16,-13),(49,0),(16,13),(0,49),(-16,13),(-49,0),(-16,-13)]), with: .color(paper))
        case .sunrise, .sunset:
            let rising = motif == .sunrise
            let y = rising ? 40 - t * 45 : -5 + t * 45
            let sun = disc(0, y, 109).intersection(Path(CGRect(x: -165, y: -166, width: 330, height: 222)))
            silhouette(sun, in: &c)
            for (i, width) in [148.0, 116, 73].enumerated() {
                stroke([CGPoint(x: -width, y: 63 + Double(i)*30), CGPoint(x: width, y: 63 + Double(i)*30)], in: &c, color: i == 0 ? paper : accent, width: i == 0 ? 14 : 19)
            }
            if rising { flare(in: &c, radius: 152, rays: 7, t: 0) }
        case .desert:
            var dune = Path(); dune.move(to: CGPoint(x: -154, y: 117))
            dune.addCurve(to: CGPoint(x: 156, y: 68), control1: CGPoint(x: -77, y: -117), control2: CGPoint(x: 52, y: 126))
            dune.addLine(to: CGPoint(x: 156, y: 140)); dune.addLine(to: CGPoint(x: -154, y: 140)); dune.closeSubpath()
            silhouette(dune, in: &c)
            var ridge = Path(); ridge.move(to: CGPoint(x: -127, y: 105))
            ridge.addQuadCurve(to: CGPoint(x: 130, y: 102), control: CGPoint(x: -22, y: 18))
            band(ridge, in: &c, width: 10, color: paper)
            silhouette(disc(80, -91, 47), in: &c)
        case .island:
            c.fill(Path(ellipseIn: CGRect(x: -147, y: 87, width: 294, height: 58)), with: surface)
            var trunk = Path(); trunk.move(to: CGPoint(x: 5, y: 100))
            trunk.addQuadCurve(to: CGPoint(x: -14, y: -85), control: CGPoint(x: 54, y: 9))
            band(trunk, in: &c, width: 23)
            for (angle, x) in [(-64.0,-30.0),(-25,0),(27,20),(69,35)] {
                var leaf = c; leaf.translateBy(x: -14, y: -82); leaf.rotate(by: .degrees(angle+t*5))
                leaf.translateBy(x: x*0.2, y: 0); leaf.scaleBy(x: 1.0, y: 0.68)
                silhouette(blade(length: 120, breadth: 82), in: &leaf)
            }
            stroke([CGPoint(x: -121, y: 144), CGPoint(x: 119, y: 144)], in: &c, color: paper, width: 9)
        case .garden:
            for (x, y, radius) in [(-87.0, -26.0, 54.0),(12,-72,64),(100,-1,48)] {
                stroke([CGPoint(x: x, y: y), CGPoint(x: x, y: 133)], in: &c, color: accent, width: 18)
                var bloom = c; bloom.translateBy(x: x, y: y)
                for i in 0..<5 {
                    var petal = bloom; petal.rotate(by: .degrees(Double(i)*72+t*8))
                    petal.fill(Path(ellipseIn: CGRect(x: -radius*0.35, y: -radius, width: radius*0.7, height: radius)), with: surface)
                }
                bloom.fill(disc(0, 0, radius*0.27), with: .color(paper))
            }
            stroke([CGPoint(x: -135, y: 139), CGPoint(x: 136, y: 139)], in: &c, color: paper, width: 12)
        case .seed:
            silhouette(Path(ellipseIn: CGRect(x: -102, y: 31, width: 204, height: 113)), in: &c)
            stroke([CGPoint(x: 0, y: 49), CGPoint(x: 0, y: -75)], in: &c, color: paper, width: 16)
            for side in [-1.0,1.0] {
                var leaf = c; leaf.translateBy(x: side*35, y: -69); leaf.rotate(by: .degrees(side*48))
                leaf.scaleBy(x: 1, y: 0.68); silhouette(blade(length: 109, breadth: 100), in: &leaf)
            }
        case .roots:
            stroke([CGPoint(x: 0, y: -143), CGPoint(x: 0, y: 35)], in: &c, color: accent, width: 34)
            for side in [-1.0,1.0] {
                for i in 0..<3 {
                    let y = Double(i)*36-21
                    var root = Path(); root.move(to: CGPoint(x: 0, y: y))
                    root.addQuadCurve(to: CGPoint(x: side*(135-Double(i)*28), y: y+85), control: CGPoint(x: side*42, y: y+70))
                    band(root, in: &c, width: 21)
                }
            }
            stroke([CGPoint(x: -140, y: -50), CGPoint(x: 140, y: -50)], in: &c, color: paper, width: 9)
        case .rainbow:
            for i in 0..<4 {
                var arch = c; arch.translateBy(x: 0, y: 67)
                band(arc(radius: 145-Double(i)*33, start: 180, end: 360), in: &arch, width: 23, color: i == 1 ? paper : nil)
            }
        case .eclipse:
            silhouette(disc(0, 0, 144), in: &c)
            cutout(disc(36-t*32, -20, 124), in: &c)
            c.fill(disc(-114, 49, 11), with: .color(paper))
        case .comet:
            c.rotate(by: .degrees(-34+t*10))
            silhouette(polygon([(-144,-91),(68,-31),(113,38),(-154,91),(-74,12)]), in: &c)
            c.fill(disc(82, 0, 66), with: .color(paper)); c.fill(disc(82, 0, 35), with: surface)
            stroke([CGPoint(x: -112, y: -43), CGPoint(x: 16, y: -12)], in: &c, color: paper, width: 9)
        case .cloud:
            var cloud = Path(roundedRect: CGRect(x: -145, y: -29, width: 290, height: 119), cornerRadius: 55)
            cloud = cloud.union(disc(-61,-36,69)).union(disc(25,-68,81)).union(disc(99,-18,54))
            silhouette(cloud, in: &c)
            band(arc(radius: 52, start: 205, end: 285), in: &c, width: 11, color: paper)
        case .horizon:
            silhouette(polygon([(-150,27),(-60,-27),(19,15),(105,-67),(153,30),(153,109),(-150,109)]), in: &c)
            stroke([CGPoint(x: -151, y: 116), CGPoint(x: 150, y: 116)], in: &c, color: paper, width: 12)
            c.fill(disc(-81,-88,35), with: .color(paper))
        case .stone:
            c.rotate(by: .degrees(-8+t*7))
            silhouette(polygon([(-145,32),(-121,-78),(-48,-132),(73,-116),(142,-35),(113,97),(10,142),(-104,114)]), in: &c)
            c.fill(polygon([(-121,-78),(-48,-132),(15,-22),(-72,17)]), with: .color(paper.opacity(0.8)))
            stroke([CGPoint(x: 15, y: -22), CGPoint(x: 113, y: 97)], in: &c, color: ink, width: 8)
        case .pearl:
            // A shell opens around its pearl, distinct from a diamond facet.
            for i in 0..<7 {
                var rib = c; rib.translateBy(x: 0, y: 84); rib.rotate(by: .degrees((Double(i)-3)*18))
                silhouette(Path(ellipseIn: CGRect(x: -22, y: -198, width: 44, height: 201)), in: &rib)
            }
            cutout(disc(0, 25, 63), in: &c); c.fill(disc(0, 25, 49), with: .color(paper))
            c.fill(disc(-15, 8, 12), with: .color(accent.opacity(0.5)))
        case .fruit:
            var fruit = disc(-45, 23, 99).union(disc(45,23,99))
            fruit = fruit.union(Path(roundedRect: CGRect(x: -78, y: 25, width: 156, height: 125), cornerRadius: 55))
            silhouette(fruit, in: &c)
            stroke([CGPoint(x: 0, y: -62), CGPoint(x: 16, y: -143)], in: &c, color: paper, width: 15)
            var leaf = c; leaf.translateBy(x: 52, y: -114); leaf.rotate(by: .degrees(70))
            leaf.scaleBy(x: 0.7, y: 0.65); leaf.fill(blade(length: 83, breadth: 70), with: surface)
            band(arc(radius: 62, start: 180, end: 239), in: &c, width: 10, color: paper)
        case .wolf:
            silhouette(polygon([(-143,-137),(-112,30),(-57,110),(0,148),(57,110),(112,30),(143,-137),(52,-82),(0,-97),(-52,-82)]), in: &c)
            for side in [-1.0,1.0] {
                c.fill(polygon([(side*29,-14),(side*97,-42),(side*68,8)]), with: .color(paper))
                cutout(polygon([(side*78,-93),(side*117,-118),(side*104,-56)]), in: &c)
            }
            cutout(polygon([(-30,61),(30,61),(0,92)]), in: &c)
        case .bridge:
            silhouette(roundBlock(CGRect(x: -153, y: 17, width: 306, height: 52), radius: 8), in: &c)
            for side in [-1.0,1.0] {
                silhouette(roundBlock(CGRect(x: side*96-13, y: -127, width: 26, height: 262), radius: 6), in: &c)
                for x in stride(from: -132.0, through: 132, by: 44) {
                    stroke([CGPoint(x: x, y: -70+abs(x)*0.36), CGPoint(x: x, y: 13)], in: &c, color: paper, width: 7)
                }
            }
            var cable = Path(); cable.move(to: CGPoint(x: -140, y: -84))
            cable.addQuadCurve(to: CGPoint(x: 140, y: -84), control: CGPoint(x: 0, y: 40))
            band(cable, in: &c, width: 17)
        case .stairs:
            silhouette(polygon([(-145,129),(-145,65),(-81,65),(-81,1),(-17,1),(-17,-63),(47,-63),(47,-127),(130,-127),(130,129)]), in: &c)
            for i in 0..<4 {
                let x = -133.0+Double(i)*64, y = 70.0-Double(i)*64
                stroke([CGPoint(x:x,y:y),CGPoint(x:x+44,y:y)], in:&c,color:paper,width:8)
            }
        case .ladder:
            c.rotate(by: .degrees(14-t*7))
            for x in [-81.0,81] { silhouette(roundBlock(CGRect(x:x-13,y:-155,width:26,height:310),radius:8),in:&c) }
            for y in stride(from:-122.0,through:122,by:61) { stroke([CGPoint(x:-80,y:y),CGPoint(x:80,y:y)],in:&c,color:accent,width:21) }
            stroke([CGPoint(x:-62,y:-119),CGPoint(x:56,y:-119)],in:&c,color:paper,width:7)
        case .cage:
            var body = Path(); body.move(to:CGPoint(x:-127,y:126)); body.addLine(to:CGPoint(x:-127,y:-9))
            body.addCurve(to:CGPoint(x:127,y:-9),control1:CGPoint(x:-127,y:-172),control2:CGPoint(x:127,y:-172))
            body.addLine(to:CGPoint(x:127,y:126)); band(body,in:&c,width:24)
            for x in [-63.0,0,63] { stroke([CGPoint(x:x,y:-82),CGPoint(x:x,y:121)],in:&c,color:accent,width:18) }
            silhouette(roundBlock(CGRect(x:-146,y:118,width:292,height:28),radius:10),in:&c)
            c.fill(disc(0,-141,14),with:.color(paper))
        case .anchor:
            c.translateBy(x:0,y:-40)
            ring(34,in:&c,width:18)
            stroke([CGPoint(x:0,y:35),CGPoint(x:0,y:140)],in:&c,color:accent,width:30)
            stroke([CGPoint(x:-62,y:55),CGPoint(x:62,y:55)],in:&c,color:accent,width:23)
            var arms = Path(); arms.move(to:CGPoint(x:-133,y:49)); arms.addQuadCurve(to:CGPoint(x:133,y:49),control:CGPoint(x:0,y:224))
            band(arms,in:&c,width:29)
            for side in [-1.0,1.0] { silhouette(polygon([(side*131,26),(side*153,82),(side*90,65)]),in:&c) }
        case .rope:
            var rope = Path(); rope.move(to:CGPoint(x:-138,y:143))
            rope.addCurve(to:CGPoint(x:23,y:-131),control1:CGPoint(x:-15,y:51),control2:CGPoint(x:-156,y:-143))
            rope.addCurve(to:CGPoint(x:-21,y:46),control1:CGPoint(x:178,y:-127),control2:CGPoint(x:126,y:112))
            rope.addCurve(to:CGPoint(x:136,y:141),control1:CGPoint(x:-151,y:-32),control2:CGPoint(x:41,y:-59))
            band(rope,in:&c,width:26)
            for y in [-70.0,-22,26] { stroke([CGPoint(x:-26,y:y),CGPoint(x:-6,y:y+12)],in:&c,color:paper,width:7) }
        case .thread:
            c.rotate(by:.degrees(-12+t*8))
            silhouette(roundBlock(CGRect(x:-84,y:-96,width:168,height:192),radius:14),in:&c)
            for y in stride(from:-67.0,through:69,by:27) { stroke([CGPoint(x:-76,y:y),CGPoint(x:76,y:y-8)],in:&c,color:paper,width:8) }
            for y in [-118.0,115] { silhouette(roundBlock(CGRect(x:-117,y:y-16,width:234,height:32),radius:14),in:&c) }
            var loose = Path(); loose.move(to:CGPoint(x:85,y:57)); loose.addCurve(to:CGPoint(x:136,y:152),control1:CGPoint(x:183,y:36),control2:CGPoint(x:58,y:147))
            band(loose,in:&c,width:10,color:paper)
        case .needle:
            c.rotate(by:.degrees(32))
            silhouette(polygon([(-17,-154),(17,-154),(18,68),(0,158),(-18,68)]),in:&c)
            cutout(roundBlock(CGRect(x:-7,y:-134,width:14,height:53),radius:7), in: &c)
            var thread = Path(); thread.move(to:CGPoint(x:0,y:-107)); thread.addCurve(to:CGPoint(x:98,y:66),control1:CGPoint(x:-170,y:-168),control2:CGPoint(x:-124,y:130))
            thread.addQuadCurve(to:CGPoint(x:102,y:146),control:CGPoint(x:148,y:103)); band(thread,in:&c,width:22)
        case .mask:
            var mask = Path(); mask.move(to:CGPoint(x:-143,y:-105)); mask.addQuadCurve(to:CGPoint(x:143,y:-105),control:CGPoint(x:0,y:-61))
            mask.addCurve(to:CGPoint(x:0,y:149),control1:CGPoint(x:134,y:55),control2:CGPoint(x:101,y:132))
            mask.addCurve(to:CGPoint(x:-143,y:-105),control1:CGPoint(x:-101,y:132),control2:CGPoint(x:-134,y:55)); silhouette(mask,in:&c)
            for side in [-1.0,1.0] { cutout(Path(ellipseIn:CGRect(x:side*65-33,y:-45,width:66,height:36)), in: &c) }
            var mouth = Path(); mouth.move(to:CGPoint(x:-52,y:70)); mouth.addQuadCurve(to:CGPoint(x:52,y:70),control:CGPoint(x:0,y:104))
            band(mouth,in:&c,width:10,color:paper)
        case .candle:
            silhouette(roundBlock(CGRect(x:-65,y:-20,width:130,height:167),radius:12),in:&c)
            c.fill(Path(ellipseIn:CGRect(x:-65,y:-31,width:130,height:30)),with:.color(paper))
            stroke([CGPoint(x:0,y:-18),CGPoint(x:0,y:-59)],in:&c,color:ink,width:7)
            var flame = c; flame.translateBy(x:0,y:-92); flame.rotate(by:.degrees(-7+t*14))
            silhouette(blade(length:78,breadth:91),in:&flame)
            flame.fill(Path(ellipseIn:CGRect(x:-13,y:-33,width:26,height:61)),with:.color(paper))
        case .lantern:
            band(arc(radius:49,start:180,end:360),in:&c,width:17)
            silhouette(roundBlock(CGRect(x:-102,y:-41,width:204,height:172),radius:24),in:&c)
            cutout(roundBlock(CGRect(x:-74,y:-15,width:148,height:116),radius:12), in: &c)
            c.fill(disc(0,47,40),with:.color(paper)); c.fill(blade(length:28,breadth:29).offsetBy(dx:0,dy:42),with:surface)
            for y in [-55.0,140] { silhouette(roundBlock(CGRect(x:-121,y:y-12,width:242,height:24),radius:10),in:&c) }
            stroke([CGPoint(x:-84,y:12),CGPoint(x:84,y:80)],in:&c,color:accent,width:13)
        case .balloon:
            var balloon = c; balloon.translateBy(x:0,y:-45-t*12)
            silhouette(Path(ellipseIn:CGRect(x:-109,y:-101,width:218,height:220)),in:&balloon)
            balloon.fill(polygon([(-13,111),(13,111),(0,137)]),with:surface)
            band(arc(radius:70,start:204,end:254),in:&balloon,width:12,color:paper)
            var string = Path(); string.move(to:CGPoint(x:0,y:88)); string.addCurve(to:CGPoint(x:7,y:157),control1:CGPoint(x:-61,y:99),control2:CGPoint(x:52,y:139))
            band(string,in:&c,width:9,color:paper)
        case .umbrella:
            var canopy = Path(); canopy.move(to:CGPoint(x:-152,y:1)); canopy.addQuadCurve(to:CGPoint(x:152,y:1),control:CGPoint(x:0,y:-250))
            for x in stride(from:152.0,through:-76,by:-76) { canopy.addQuadCurve(to:CGPoint(x:x-76,y:1),control:CGPoint(x:x-38,y:-34)) }
            canopy.closeSubpath(); silhouette(canopy,in:&c)
            var handle = Path(); handle.move(to:CGPoint(x:0,y:-130)); handle.addLine(to:CGPoint(x:0,y:123)); handle.addQuadCurve(to:CGPoint(x:61,y:123),control:CGPoint(x:30,y:181))
            band(handle,in:&c,width:16,color:paper)
        case .guitar:
            c.rotate(by:.degrees(28-t*7))
            var guitar = disc(0,68,86).union(disc(0,-7,63))
            guitar = guitar.union(roundBlock(CGRect(x:-20,y:-149,width:40,height:170),radius:5)); silhouette(guitar,in:&c)
            cutout(disc(0,24,31), in: &c)
            silhouette(roundBlock(CGRect(x:-33,y:-157,width:66,height:52),radius:13),in:&c)
            for x in [-9.0,0,9] { stroke([CGPoint(x:x,y:-130),CGPoint(x:x,y:100)],in:&c,color:paper,width:3) }
            stroke([CGPoint(x:-33,y:102),CGPoint(x:33,y:102)],in:&c,color:ink,width:12)
        case .vinyl:
            silhouette(disc(0,0,147),in:&c)
            for radius in [118.0,98,78] { ring(radius,in:&c,width:3,color:ink.opacity(0.7)) }
            c.fill(disc(0,0,51),with:.color(paper)); cutout(disc(0,0,9), in: &c)
            c.rotate(by:.degrees(t*35)); band(arc(radius:121,start:210,end:254),in:&c,width:11,color:paper.opacity(0.7))
        case .hourglass:
            silhouette(polygon([(-107,-127),(107,-127),(80,-44),(23,0),(80,44),(107,127),(-107,127),(-80,44),(-23,0),(-80,-44)]),in:&c)
            cutout(polygon([(-67,-94),(67,-94),(0,-14)]), in: &c)
            c.fill(polygon([(-63,103),(63,103),(0,51-t*16)]),with:.color(paper))
            stroke([CGPoint(x:0,y:-8),CGPoint(x:0,y:43)],in:&c,color:paper,width:7)
            for y in [-145.0,145] { silhouette(roundBlock(CGRect(x:-131,y:y-10,width:262,height:20),radius:7),in:&c) }
        case .signatureAperture:
            for i in 0..<6 {
                var blade = c; blade.rotate(by:.degrees(Double(i)*60+t*22))
                silhouette(polygon([(-14,-142),(91,-112),(70,-27),(-12,32),(-63,-36)]),in:&blade)
            }
            cutout(disc(0,0,38), in: &c); c.fill(disc(0,0,13),with:.color(paper))
        case .signatureRosette:
            for i in 0..<8 {
                var petal = c; petal.rotate(by:.degrees(Double(i)*45+t*14))
                petal.translateBy(x:0,y:-68)
                silhouette(Path(ellipseIn:CGRect(x:-30,y:-84,width:60,height:158)),in:&petal)
            }
            c.fill(disc(0,0,38),with:.color(paper)); cutout(disc(0,0,16), in: &c)
        case .signatureBraid:
            for side in [-1.0,1.0] {
                var strand = Path(); strand.move(to:CGPoint(x:side*69,y:-139))
                strand.addCurve(to:CGPoint(x:side*69,y:139),control1:CGPoint(x:-side*185,y:-46),control2:CGPoint(x:-side*185,y:46))
                band(strand,in:&c,width:34)
                var counter = Path(); counter.move(to:CGPoint(x:-side*69,y:-139))
                counter.addCurve(to:CGPoint(x:-side*69,y:139),control1:CGPoint(x:side*185,y:-46),control2:CGPoint(x:side*185,y:46))
                band(counter,in:&c,width:12,color:paper)
            }
        case .signatureFold:
            c.rotate(by:.degrees(-12+t*12))
            silhouette(polygon([(-142,-71),(-12,-145),(142,-78),(81,129),(-59,148)]),in:&c)
            c.fill(polygon([(-12,-145),(17,26),(142,-78)]),with:.color(paper))
            c.fill(polygon([(17,26),(81,129),(-59,148)]),with:.color(ink.opacity(0.65)))
        case .signaturePrism:
            c.rotate(by:.degrees(-8+t*14))
            silhouette(polygon([(0,-153),(143,102),(0,150),(-143,102)]),in:&c)
            c.fill(polygon([(0,-153),(0,150),(-143,102)]),with:.color(paper.opacity(0.77)))
            c.fill(polygon([(0,-153),(32,62),(143,102)]),with:.color(ink.opacity(0.7)))
        case .signatureRipple:
            for i in 0..<4 {
                var layer = c; layer.translateBy(x:Double(i-2)*10*t,y:0)
                band(Path(ellipseIn:CGRect(x:-149+Double(i)*35,y:-106+Double(i)*25,width:298-Double(i)*70,height:212-Double(i)*50)),in:&layer,width:18,color:i==2 ? paper:nil)
            }
        case .signatureSpiral:
            var spiral = Path()
            for i in 0...120 {
                let u = Double(i)/120, angle = u*Double.pi*4.8+t*0.35, r = 13+u*129
                let point = CGPoint(x:cos(angle)*r,y:sin(angle)*r)
                if i==0 { spiral.move(to:point) } else { spiral.addLine(to:point) }
            }
            band(spiral,in:&c,width:23)
            c.fill(disc(0,0,13),with:.color(paper))
        case .signatureLattice:
            c.rotate(by:.degrees(45+t*6))
            let field = roundBlock(CGRect(x:-112,y:-112,width:224,height:224),radius:23)
            silhouette(field,in:&c)
            for x in stride(from:-68.0,through:68,by:45) {
                for y in stride(from:-68.0,through:68,by:45) { cutout(roundBlock(CGRect(x:x-13,y:y-13,width:26,height:26),radius:7), in: &c) }
            }
            c.fill(disc(0,0,13),with:.color(paper))
        case .signatureBalance:
            for side in [-1.0,1.0] {
                var half = c; half.translateBy(x:side*65,y:side*(25-t*22))
                silhouette(Path(ellipseIn:CGRect(x:-68,y:-119,width:136,height:238)),in:&half)
                cutout(Path(ellipseIn:CGRect(x:-39,y:-90,width:78,height:180)), in: &half)
            }
            c.fill(disc(0,0,22),with:.color(paper))
        case .signatureRibbon:
            var sheet = Path(); sheet.move(to:CGPoint(x:-138,y:-109))
            sheet.addCurve(to:CGPoint(x:141,y:-42),control1:CGPoint(x:83,y:-168),control2:CGPoint(x:-23,y:106))
            sheet.addLine(to:CGPoint(x:141,y:49))
            sheet.addCurve(to:CGPoint(x:-138,y:-18),control1:CGPoint(x:-23,y:198),control2:CGPoint(x:83,y:-77)); sheet.closeSubpath()
            silhouette(sheet,in:&c)
            var tail = Path(); tail.move(to:CGPoint(x:-118,y:46)); tail.addCurve(to:CGPoint(x:121,y:118),control1:CGPoint(x:20,y:-23),control2:CGPoint(x:3,y:179))
            band(tail,in:&c,width:26,color:paper)
        case .signatureOrbitals:
            for i in 0..<3 {
                var orbit = c; orbit.rotate(by:.degrees(Double(i)*60+t*18))
                band(Path(ellipseIn:CGRect(x:-147,y:-64,width:294,height:128)),in:&orbit,width:20)
            }
            c.fill(disc(0,0,28),with:.color(paper))
        case .signatureMonolith:
            c.rotate(by:.degrees(-9+t*8))
            silhouette(polygon([(-91,-118),(48,-153),(113,-90),(100,123),(-53,155),(-108,84)]),in:&c)
            c.fill(polygon([(48,-153),(113,-90),(100,123),(34,87)]),with:.color(ink.opacity(0.6)))
            c.fill(polygon([(-91,-118),(48,-153),(34,-86),(-108,-48)]),with:.color(paper))
            stroke([CGPoint(x:-50,y:-16),CGPoint(x:-50,y:98)],in:&c,color:paper,width:9)
        case .signatureFacets:
            c.rotate(by:.degrees(t*16))
            silhouette(polygon([(0,-152),(132,-76),(132,76),(0,152),(-132,76),(-132,-76)]),in:&c)
            c.fill(polygon([(0,-152),(0,0),(-132,-76)]),with:.color(paper))
            c.fill(polygon([(132,-76),(0,0),(132,76)]),with:.color(ink.opacity(0.65)))
            c.fill(polygon([(0,152),(0,0),(-132,76)]),with:.color(paper.opacity(0.65)))
        case .signaturePendulum:
            var swing = c; swing.translateBy(x:0,y:-111); swing.rotate(by:.degrees(-18+t*36))
            stroke([.zero,CGPoint(x:0,y:199)],in:&swing,color:accent,width:23)
            silhouette(disc(0,199,58),in:&swing); swing.fill(disc(0,199,23),with:.color(paper))
            band(arc(radius:64,start:197,end:343),in:&c,width:27)
            c.fill(disc(0,-111,19),with:.color(paper))
        case .signatureFan:
            for i in 0..<7 {
                var slat = c; slat.translateBy(x:0,y:75); slat.rotate(by:.degrees((Double(i)-3)*(17+t*3)))
                silhouette(roundBlock(CGRect(x:-15,y:-218,width:30,height:218),radius:15),in:&slat)
            }
            c.fill(disc(0,75,32),with:.color(paper)); cutout(disc(0,75,11), in: &c)
        case .signatureHelix:
            for i in 0..<7 {
                let y = -132.0+Double(i)*44
                let offset = sin(Double(i)*0.7+t*1.2)*37
                band(Path(ellipseIn:CGRect(x:-103+offset,y:y-15,width:206,height:32)),in:&c,width:16,color:i==3 ? paper:nil)
            }
        default:
            // Existing subjects are exhaustively dispatched in VisualCueArtwork.draw.
            assertionFailure("Unexpected library artwork dispatch: \(motif.rawValue)")
        }
    }
}
