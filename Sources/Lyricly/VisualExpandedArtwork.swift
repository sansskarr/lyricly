import SwiftUI

/// Fourteen authored subject studies and thirty-two formal sculptures. All
/// coordinates are local to the lyric-safe stage; no bitmap or icon dependency.
extension VisualCueArtwork {
    /// Continuous contours give organic subjects their own anatomy; a rounded
    /// rectangle or regular polygon is reserved for manufactured objects.
    private func contour(_ start: (Double, Double), _ curves: [(Double, Double, Double, Double, Double, Double)], closed: Bool = true) -> Path {
        var path = Path(); path.move(to: CGPoint(x: start.0, y: start.1))
        for segment in curves {
            path.addCurve(to: CGPoint(x: segment.4, y: segment.5),
                          control1: CGPoint(x: segment.0, y: segment.1),
                          control2: CGPoint(x: segment.2, y: segment.3))
        }
        if closed { path.closeSubpath() }
        return path
    }
    private func block(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double = 14) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
    }
    private func ellipse(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Path {
        Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h))
    }
    private func line(_ points: [(Double, Double)], in c: inout GraphicsContext, width: CGFloat = 25, color: Color? = nil) {
        stroke(points.map { CGPoint(x: $0.0, y: $0.1) }, in: &c, color: color ?? accent, width: width)
    }
    private func curve(_ points: [(Double, Double)], in c: inout GraphicsContext, width: CGFloat = 25, color: Color? = nil) {
        guard points.count == 4 else { return }
        var path = Path(); path.move(to: CGPoint(x: points[0].0, y: points[0].1))
        path.addCurve(to: CGPoint(x: points[3].0, y: points[3].1), control1: CGPoint(x: points[1].0, y: points[1].1), control2: CGPoint(x: points[2].0, y: points[2].1))
        if color == nil || color == accent {
            silhouette(path.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round)), in: &c)
        } else {
            c.stroke(path, with: .color(color ?? accent), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
    }
    private func rim(_ radius: Double, in c: inout GraphicsContext, width: CGFloat = 26, color: Color? = nil) {
        let path = disc(0, 0, radius).strokedPath(StrokeStyle(lineWidth: width))
        if color == nil || color == accent { silhouette(path, in: &c) }
        else { c.fill(path, with: .color(color ?? accent)) }
    }
    private func sweep(_ radius: Double, _ start: Double, _ end: Double, in c: inout GraphicsContext, width: CGFloat = 27, color: Color? = nil) {
        var path = Path(); path.addArc(center: .zero, radius: radius, startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false)
        if color == nil || color == accent {
            silhouette(path.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round)), in: &c)
        } else {
            c.stroke(path, with: .color(color ?? accent), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
    }
    private func leaf(_ length: Double, _ breadth: Double) -> Path {
        var path = Path(); path.move(to: CGPoint(x: 0, y: -length / 2))
        path.addQuadCurve(to: CGPoint(x: 0, y: length / 2), control: CGPoint(x: breadth, y: 0))
        path.addQuadCurve(to: CGPoint(x: 0, y: -length / 2), control: CGPoint(x: -breadth, y: 0))
        return path
    }
    private func rayWheel(_ count: Int, radius: Double, length: Double, breadth: Double, in c: inout GraphicsContext, t: Double = 0) {
        for i in 0..<count {
            var petal = c; petal.rotate(by: .degrees(Double(i) * 360 / Double(count) + t * 6))
            petal.translateBy(x: 0, y: -radius); silhouette(leaf(length, breadth), in: &petal)
        }
    }
    private func cut(_ path: Path, in c: inout GraphicsContext) { c.fill(path, with: .color(paper)) }
    private func dark(_ path: Path, in c: inout GraphicsContext) { cutout(path, in: &c) }
    private func person(_ x: Double, _ y: Double, height: Double = 210, in c: inout GraphicsContext) {
        let scale = height / 210
        var p = c; p.translateBy(x: x, y: y); p.scaleBy(x: scale, y: scale)
        silhouette(disc(0, -79, 31), in: &p)
        var torso = Path(); torso.move(to: CGPoint(x: -49, y: 103))
        torso.addCurve(to: CGPoint(x: -39, y: -16), control1: CGPoint(x: -54, y: 62), control2: CGPoint(x: -54, y: 0))
        torso.addCurve(to: CGPoint(x: 39, y: -16), control1: CGPoint(x: -20, y: -40), control2: CGPoint(x: 20, y: -40))
        torso.addCurve(to: CGPoint(x: 49, y: 103), control1: CGPoint(x: 54, y: 0), control2: CGPoint(x: 54, y: 62))
        torso.addQuadCurve(to: CGPoint(x: -49, y: 103), control: CGPoint(x: 0, y: 118))
        silhouette(torso, in: &p)
    }

    func drawExpandedMotif(_ motif: VisualMotif, in c: inout GraphicsContext, t: Double) {
        guard let entry = VisualExpandedCatalog.entries[motif] else { assertionFailure("Missing authored visual: \(motif)"); return }
        switch entry.study {
        case .celestial: celestial(entry.form, in: &c, t: t)
        case .landscape: landscape(entry.form, in: &c, t: t)
        case .botanical: botanical(entry.form, in: &c, t: t)
        case .creature: creature(entry.form, in: &c, t: t)
        case .material: material(entry.form, in: &c, t: t)
        case .temporal: temporal(entry.form, in: &c, t: t)
        case .anatomy: anatomy(entry.form, in: &c, t: t)
        case .people: people(entry.form, in: &c, t: t)
        case .architecture: architecture(entry.form, in: &c, t: t)
        case .transport: transport(entry.form, in: &c, t: t)
        case .keepsake: keepsake(entry.form, in: &c, t: t)
        case .interior: interior(entry.form, in: &c, t: t)
        case .instrument: instrument(entry.form, in: &c, t: t)
        case .relationship: relationship(entry.form, in: &c, t: t)
        case .formal:
            c.rotate(by: .degrees((Double((cue.variation ?? 3) % 7) - 3) * 3))
            formal(entry.form, in: &c, t: t)
        }
    }

    private func celestial(_ form: Int, in c: inout GraphicsContext, t: Double) {
        switch form {
        case 1: // Cosmos: an expansive armature around a dark centre.
            rim(119, in: &c, width: 34); rim(59, in: &c, width: 22, color: paper)
            for angle in [-32.0, 67, 157] { var arm = c; arm.rotate(by: .degrees(angle)); line([(-149, 0),(-108, 0)], in: &arm, width: 24) }
        case 2:
            // Interleaved gas folds give the cloud an open, airy centre.
            for i in 0..<3 {
                var fold=c; fold.rotate(by: .degrees(Double(i)*49-42))
                silhouette(contour((-135,42), [(-147,-69,-28,-144,71,-93),(120,-71,143,-18,129,41),(105,0,67,-22,13,-12),(-65,6,-97,81,-135,42)]), in: &fold)
            }
            cut(disc(14,-8,12), in: &c)
        case 3: // Constellation: connected fixed stars, never a particle field.
            let points = [(-118.0,91.0),(-80,-56),(17,-109),(100,-39),(58,95)]
            line(points, in: &c, width: 19)
            for (x,y) in points { silhouette(disc(x,y,24), in: &c); cut(disc(x,y,8), in: &c) }
        case 4:
            // Four broad auroral ribbons with distinct folds, not five pipes.
            for i in (0..<4).reversed() {
                let x = -102.0+Double(i)*58
                silhouette(contour((x-22,95), [(x-54,4,x-24,-63,x+9,-122),(x+28,-112,x+29,-92,x+11,-69),(x-16,-23,x-24,35,x+13,86),(x+1,101,x-10,104,x-22,95)]), in: &c)
                curve([(x-1,70),(x-21,14),(x-9,-23),(x+5,-60)], in: &c, width: 4, color: paper.opacity(0.65))
            }
            silhouette(contour((-139,139), [(-97,103,-73,126,-34,108),(8,77,25,120,61,106),(93,88,112,125,139,139),(-37,143,-54,143,-139,139)]), in: &c)
        case 5:
            c.rotate(by: .degrees(-28))
            for (x,y,r) in [(46.0,-48.0,90.0),(-43,51,55),(-95,111,33)] {
                let waist = r * 0.34
                silhouette(contour((x,y-r), [(x+waist,y-waist,x+waist,y-waist,x+r,y),(x+waist,y+waist,x+waist,y+waist,x,y+r),(x-waist,y+waist,x-waist,y+waist,x-r,y),(x-waist,y-waist,x-waist,y-waist,x,y-r)]), in: &c)
            }
            curve([(-122,133),(-84,103),(-65,79),(-43,55)], in: &c, width: 5, color: paper)
        case 6:
            rayWheel(9,radius: 101,length: 107,breadth: 27,in: &c,t: t)
            silhouette(disc(0,0,60), in: &c); cut(disc(0,0,28), in: &c)
        case 7: // Satellite's panel wings.
            c.rotate(by: .degrees(-25+t*6)); silhouette(block(-42,-55,84,110), in: &c)
            for side in [-1.0,1.0] { silhouette(block(side*95-39,-76,78,152,8), in: &c); line([(side*95,-64),(side*95,64)], in: &c, width: 7, color: paper) }
            cut(disc(0,0,22), in: &c)
        case 8:
            c.rotate(by: .degrees(-23)); silhouette(block(-145,-45,236,90,18), in: &c)
            silhouette(block(77,-61,57,122,12), in: &c); cut(block(-139,-31,28,62,8), in: &c)
            line([(-15,44),(-74,139)], in: &c,width: 23); line([(-15,44),(48,139)], in: &c,width: 23)
        case 9:
            silhouette(disc(0,0,54), in: &c)
            c.stroke(ellipse(-144,-81,288,162),with: surface,style: StrokeStyle(lineWidth: 24))
            c.stroke(ellipse(-90,-140,180,280),with: .color(paper),style: StrokeStyle(lineWidth: 13))
            silhouette(disc(129,34,22), in: &c)
        case 10:
            // Boolean aperture avoids an opaque disc extending past the moon.
            let moon = disc(-10,0,143).subtracting(disc(48,-43,132))
            silhouette(moon, in: &c)
            curve([(-95,50),(-78,82),(-46,102),(-15,110)], in: &c, width: 5, color: paper.opacity(0.65))
        case 11:
            c.rotate(by: .degrees(27)); c.stroke(ellipse(-145,-89,290,178),with: surface,style: StrokeStyle(lineWidth: 35))
            silhouette(disc(0,0,54), in: &c); cut(disc(120,49,23), in: &c)
        case 12:
            var discPlane=c;discPlane.rotate(by: .degrees(-18))
            silhouette(ellipse(-155,-69,310,138).subtracting(ellipse(-124,-46,248,92)), in: &discPlane)
            silhouette(disc(0,0,87).subtracting(disc(0,0,66)), in: &c)
            dark(disc(0,0,65), in: &c)
            // The nearer arc passes in front; its fine seam reveals the tilt.
            var arc=Path();arc.addArc(center: .zero,radius: 127,startAngle: .degrees(9),endAngle: .degrees(171),clockwise: false)
            var front=discPlane;front.scaleBy(x: 1,y: 0.43)
            silhouette(arc.strokedPath(StrokeStyle(lineWidth: 18,lineCap: .round)), in: &front)
            curve([(-108,-24),(-67,-56),(42,-66),(110,-31)], in: &discPlane, width: 4, color: paper)
        case 13:
            for i in 0..<3 {
                let y = -89.0+Double(i)*73
                curve([(-132,y),(-64,y+83),(58,y+83),(132,y)], in: &c, width: CGFloat(17+i*3))
            }
            silhouette(disc(0,109,25), in: &c)
        case 14:
            silhouette(contour((0,-151), [(-49,-102,-54,-48,-46,54),(-42,91,-27,110,0,114),(27,110,42,91,46,54),(54,-48,49,-102,0,-151)]), in: &c)
            for side in [-1.0,1.0] { silhouette(contour((side*39,14), [(side*63,29,side*87,74,side*93,119),(side*71,113,side*52,94,side*32,88),(side*34,60,side*38,33,side*39,14)]), in: &c) }
            dark(disc(0,-35,29), in: &c);cut(disc(0,-35,18), in: &c)
            cut(contour((-15,116), [(-17,136,-5,151,0,162),(5,151,17,136,15,116),(-3,121,3,121,-15,116)]), in: &c)
        case 15:
            silhouette(polygon([(-112,-69),(-44,-137),(69,-121),(133,-38),(93,89),(-17,137),(-124,65)]),in: &c)
            dark(disc(-28,-35,29),in: &c); cut(disc(53,57,23),in: &c); cut(disc(-64,69,11),in: &c)
        case 16:
            rim(131,in: &c,width: 28); rayWheel(6,radius: 61,length: 95,breadth: 36,in: &c,t: t)
            cut(disc(0,0,20),in: &c)
        default: assertionFailure("Unregistered celestial form")
        }
    }

    private func landscape(_ form: Int, in c: inout GraphicsContext, t: Double) {
        switch form {
        case 1:
            silhouette(polygon([(-150,39),(150,-10),(150,111),(-150,111)]),in: &c)
            curve([(-147,-37),(-33,-2),(37,-104),(147,-69)],in: &c,width: 32)
            cut(disc(-83,75,15),in: &c)
        case 2:
            silhouette(polygon([(-144,-130),(-12,-130),(43,-43),(-1,10),(49,81),(-15,133),(-144,133)]),in: &c)
            curve([(77,-117),(8,-14),(141,41),(81,125)],in: &c,width: 25,color: paper)
        case 3:
            silhouette(polygon([(-142,-114),(129,-114),(129,-48),(53,-48),(20,52),(-58,52),(-84,138),(-142,138)]),in: &c)
            line([(-125,-85),(77,-85)],in: &c,width: 10,color: paper)
        case 4:
            silhouette(polygon([(-152,-107),(-88,-18),(0,89),(82,-20),(149,-102),(149,125),(-152,125)]),in: &c)
            line([(-62,42),(0,98),(66,39)],in: &c,width: 12,color: paper)
        case 5:
            for side in [-1.0,1.0] {
                var bank=c;bank.scaleBy(x: side,y: 1)
                silhouette(contour((36,-131), [(64,-120,97,-137,142,-126),(137,-43,139,46,139,132),(91,123,69,141,25,130),(40,96,72,77,61,41),(51,5,33,-7,68,-46),(95,-78,58,-99,36,-131)]), in: &bank)
                curve([(92,-86),(68,-54),(101,-12),(78,9)], in: &bank, width: 5, color: paper)
                curve([(92,51),(88,86),(104,103),(121,106)], in: &bank, width: 4, color: paper.opacity(0.65))
            }
            curve([(9,-89),(-21,-30),(31,38),(-8,124)], in: &c, width: 7, color: paper)
        case 6:
            silhouette(disc(0,11,144),in: &c); dark(ellipse(-87,-75,174,225),in: &c)
            silhouette(polygon([(-71,-100),(-17,-100),(-44,-8)]),in: &c); cut(polygon([(29,113),(72,113),(55,43)]),in: &c)
        case 7:
            silhouette(contour((-145,120), [(-117,62,-92,58,-44,60),(31,26,103,34,145,120),(-51,141,-50,137,-145,120)]), in: &c)
            for (x,y) in [(-94.0,-54.0),(-23,-94),(72,-41)] {
                curve([(x,90),(x+10,23),(x-7,-9),(x,y)], in: &c, width: 9)
                var flower=c;flower.translateBy(x: x,y: y);rayWheel(5,radius: 12,length: 32,breadth: 14,in: &flower);cut(disc(x,y,7), in: &c)
            }
            curve([(-96,101),(-28,82),(47,116),(112,99)], in: &c, width: 5, color: paper)
        case 8:
            silhouette(block(-144,-105,288,229,12),in: &c)
            for i in 0..<4 { let x = -124.0+Double(i)*62; line([(x,108),(x+67,-83)],in: &c,width: 13,color: paper) }
        case 9:
            silhouette(block(-128,-128,256,52,10),in: &c)
            for x in [-89.0,-29,31,91] { curve([(x,-75),(x-20,1),(x+13,50),(x-13,128)],in: &c,width: 30) }
            line([(-141,139),(141,139)],in: &c,width: 11,color: paper)
        case 10:
            silhouette(ellipse(-151,-81,302,199),in: &c)
            for y in [-13.0,36,79] { line([(-106,y),(102,y)],in: &c,width: 10,color: paper) }
        case 11:
            silhouette(ellipse(-139,-59,278,170),in: &c); cut(ellipse(-78,-2,156,57),in: &c)
            line([(-93,-32),(-93,-115)],in: &c,width: 17); silhouette(ellipse(-128,-133,67,25),in: &c)
        case 12:
            silhouette(polygon([(-149,132),(-44,-57),(42,-57),(149,132)]),in: &c)
            dark(ellipse(-46,-73,92,31),in: &c)
            curve([(0,-64),(-54,-102),(67,-117),(22,-143)],in: &c,width: 24,color: paper)
        case 13:
            silhouette(polygon([(-148,126),(-122,-45),(-60,-135),(-19,-61),(39,-130),(104,-20),(148,126)]),in: &c)
            cut(polygon([(-60,-112),(-26,-45),(-102,-37)]),in: &c); line([(25,-72),(15,103)],in: &c,width: 12,color: paper)
        case 14:
            for i in 0..<5 { var grass=c; grass.translateBy(x: -107+Double(i)*53,y: 87); silhouette(leaf(173,31),in: &grass); grass.translateBy(x: 0,y: -102); silhouette(ellipse(-14,-48,28,68),in: &grass) }
            line([(-138,139),(138,139)],in: &c,width: 10,color: paper)
        case 15:
            silhouette(ellipse(-139,41,278,91),in: &c)
            curve([(25,49),(21,-29),(48,-68),(44,-101)],in: &c,width: 24)
            for a in [-80.0,-42,12,58] { var palm=c; palm.translateBy(x: 44,y: -100); palm.rotate(by: .degrees(a)); silhouette(leaf(116,37),in: &palm) }
            cut(ellipse(-94,66,146,32),in: &c)
        case 16:
            for x in [-96.0,-33,35,101] { line([(x,110),(x,-90)],in: &c,width: 17); silhouette(block(x-16,-139,32,77,16),in: &c) }
            curve([(-144,86),(-44,33),(22,145),(146,94)],in: &c,width: 32)
        default: assertionFailure("Unregistered landscape form")
        }
    }

    private func botanical(_ form: Int, in c: inout GraphicsContext, t: Double) {
        switch form {
        case 1: // Lily's long trumpet petals.
            rayWheel(6,radius: 55,length: 188,breadth: 40,in: &c,t: t); cut(disc(0,0,32),in: &c)
            for a in [0.0,120,240] { var stamen=c; stamen.rotate(by: .degrees(a)); line([(0,0),(0,-63)],in: &stamen,width: 8,color: ink); dark(disc(0,-63,9),in: &stamen) }
        case 2:
            // Petal layers open around a low, curved bowl.
            for (x,y,a) in [(-53.0,-14.0,-49.0),(53,-14,49),(-24,-47,-24),(24,-47,24),(0,-61,0)] {
                var petal=c;petal.translateBy(x: x,y: y);petal.rotate(by: .degrees(a))
                silhouette(leaf(182,68), in: &petal)
                curve([(0,-61),(-10,-11),(-8,37),(0,68)], in: &petal, width: 4, color: paper.opacity(0.55))
            }
            silhouette(contour((-139,35), [(-83,57,-47,51,0,65),(47,51,83,57,139,35),(113,112,-113,112,-139,35)]), in: &c)
            cut(ellipse(-108,119,216,18), in: &c)
        case 3:
            rayWheel(12,radius: 87,length: 120,breadth: 25,in: &c,t: t);cut(disc(0,0,48),in: &c);dark(disc(0,0,15),in: &c)
        case 4:
            line([(0,16),(0,138)], in: &c, width: 13)
            silhouette(contour((-89,-115), [(-80,-73,-51,-71,-38,-91),(-21,-115,-8,-124,0,-142),(8,-124,21,-115,38,-91),(51,-71,80,-73,89,-115),(92,-20,78,25,0,31),(-78,25,-92,-20,-89,-115)]), in: &c)
            curve([(0,-99),(-15,-55),(-13,-14),(0,14)], in: &c, width: 5, color: paper)
            var l=c;l.translateBy(x: 47,y: 78);l.rotate(by: .degrees(51));silhouette(leaf(117,45), in: &l)
        case 5:
            rayWheel(15,radius: 107,length: 87,breadth: 24,in: &c,t: t);silhouette(disc(0,0,76),in: &c);dark(disc(0,0,62),in: &c)
            for y in [-31.0,0,31] { for x in [-31.0,0,31] { cut(disc(x,y,7),in: &c) } }
        case 6:
            for a in [0.0,72,144,216,288] { var petal=c;petal.rotate(by: .degrees(a));petal.translateBy(x: 0,y: -75);silhouette(ellipse(-53,-66,106,132),in: &petal) }
            cut(polygon([(-50,-6),(0,-35),(50,-6),(32,69),(0,100),(-32,69)]),in: &c);dark(disc(0,7,18),in: &c)
        case 7:
            rayWheel(5,radius: 57,length: 187,breadth: 48,in: &c,t: t);cut(disc(0,0,32),in: &c)
            for a in [36.0,108,180,252,324] {var s=c;s.rotate(by: .degrees(a));line([(0,-39),(0,-106)],in: &s,width: 7,color: paper)}
        case 8:
            curve([(0,137),(17,63),(-13,-32),(0,-139)], in: &c, width: 8)
            for i in 0..<6 {
                let y = -119.0+Double(i)*33; let size=22.0+Double(i)*3
                for side in [-1.0,1.0] {
                    var bud=c;bud.translateBy(x: side*(size*0.52),y: y);bud.rotate(by: .degrees(side*52))
                    silhouette(leaf(size*1.6,size*0.71), in: &bud)
                }
            }
            for side in [-1.0,1.0] { var l=c;l.translateBy(x: side*37,y: 94);l.rotate(by: .degrees(side*49));silhouette(leaf(120,29), in: &l) }
        case 9:
            curve([(-112,117),(-106,-110),(105,106),(99,-119)],in: &c,width: 21)
            for (x,y,a) in [(-100.0,49.0,-65.0),(-37,-21,38),(34,39,-45),(98,-51,42)] {var l=c;l.translateBy(x: x,y: y);l.rotate(by: .degrees(a));silhouette(leaf(107,52),in: &l)}
        case 10:
            for (x,y,a) in [(-88.0,-38.0,-35.0),(78,-49,43),(-33,77,-15)] {var l=c;l.translateBy(x: x,y: y);l.rotate(by: .degrees(a));silhouette(polygon([(0,-80),(38,-24),(63,-16),(42,27),(30,67),(0,52),(-38,71),(-44,17),(-66,-18),(-29,-29)]),in: &l);line([(0,-56),(0,46)],in: &l,width: 7,color: paper)}
        case 11:
            c.rotate(by: .degrees(-19));line([(0,-136),(0,138)],in: &c,width: 32)
            for (y,side) in [(-83.0,-1.0),(-14,1),(64,-1)] {silhouette(polygon([(0,y-27),(side*104,y-74),(side*54,y+21),(0,y+27)]),in: &c)}
        case 12:
            c.rotate(by: .degrees(-24+t*9));silhouette(leaf(301,170),in: &c)
            curve([(0,-118),(-44,-31),(55,24),(0,123)],in: &c,width: 13,color: paper)
        case 13:
            line([(-29,138),(-7,31),(20,-137)],in: &c,width: 28)
            for (x,y,a) in [(-71.0,71.0,-55.0),(65,0,45),(-32,-61,-37)] {var l=c;l.translateBy(x: x,y: y);l.rotate(by: .degrees(a));silhouette(leaf(150,56),in: &l);line([(0,-43),(0,47)],in: &l,width: 7,color: paper)}
        case 14:
            silhouette(contour((-142,119), [(-128,44,-57,13,4,30),(62,-8,122,21,142,106),(78,151,-90,153,-142,119)]), in: &c)
            for (x,y,h) in [(-93.0,27.0,87.0),(-42,2,110),(23,-7,129),(79,19,99)] {
                curve([(x,100),(x+16,57),(x-18,y+18),(x,y-h*0.4)], in: &c, width: 8)
                for side in [-1.0,1.0] {var tip=c;tip.translateBy(x: x+side*15,y: y);tip.rotate(by: .degrees(side*51));silhouette(leaf(48,20), in: &tip)}
            }
            curve([(-99,111),(-18,77),(43,136),(111,111)], in: &c, width: 5, color: paper)
        case 15:
            line([(0,-139),(0,138)],in: &c,width: 19)
            for i in 0..<6 {let y = -99.0+Double(i)*41;let w=38.0+Double(i)*15;for side in [-1.0,1.0] {var l=c;l.translateBy(x: side*w/2,y: y);l.rotate(by: .degrees(side*58));silhouette(leaf(w*1.5,29),in: &l)}}
        case 16:
            silhouette(block(-29,-140,58,278,28),in: &c)
            line([(-27,19),(-93,19),(-93,-48)],in: &c,width: 45);line([(28,-33),(94,-33),(94,-101)],in: &c,width: 45)
            line([(0,-100),(0,97)],in: &c,width: 8,color: paper)
        default: assertionFailure("Unregistered botanical form")
        }
    }

    private func creature(_ form: Int, in c: inout GraphicsContext, t: Double) {
        // Species are defined by anatomy and gesture, rather than emoji faces.
        switch form {
        case 1: // Lion: the mane, brow and muzzle read as one heraldic profile.
            silhouette(contour((-102, 130), [(-151,65,-151,-65,-91,-115),(-52,-155,18,-146,58,-108),(76,-88,55,-58,71,-39),(88,-26,127,-30,139,-10),(146,3,121,28,91,29),(90,51,66,74,53,76),(37,102,35,123,58,140),(-5,153,-57,153,-102,130)]), in: &c)
            cut(contour((-48,-83), [(-1,-110,45,-74,44,-36),(17,-30,18,3,66,19),(45,67,-12,95,-36,131),(-83,80,-91,-20,-48,-83)]), in: &c)
            dark(ellipse(51,-46,24,8), in: &c)
            curve([(58,42),(79,44),(87,40),(97,33)], in: &c, width: 5, color: paper)
        case 2: // Tiger: taper the stripes; retain generous muzzle and eye spaces.
            silhouette(contour((0,137), [(-72,133,-124,76,-118,-7),(-116,-49,-99,-79,-82,-100),(-104,-145,-45,-147,-41,-111),(-16,-122,16,-122,41,-111),(45,-147,104,-145,82,-100),(99,-79,116,-49,118,-7),(124,76,72,133,0,137)]), in: &c)
            cut(contour((-70,58), [(-48,13,-14,30,0,50),(14,30,48,13,70,58),(66,97,22,113,0,109),(-22,113,-66,97,-70,58)]), in: &c)
            for side in [-1.0,1.0] {
                dark(polygon([(side*14,-99),(side*30,-91),(side*16,-48)]), in: &c)
                dark(polygon([(side*96,-50),(side*54,-33),(side*111,-22)]), in: &c)
                dark(polygon([(side*114,15),(side*64,24),(side*108,43)]), in: &c)
                dark(ellipse(side*38-15,-9,30,10), in: &c)
            }
            dark(polygon([(-22,46),(22,46),(0,64)]), in: &c)
            line([(0,64),(0,87)], in: &c, width: 5, color: ink)
        case 3: // Fox: a long muzzle and swept cheek, with a single tall ear.
            silhouette(contour((-109,139), [(-110,73,-93,6,-48,-41),(-53,-69,-51,-113,-39,-143),(-17,-118,0,-99,13,-83),(38,-83,47,-63,63,-49),(94,-35,116,-31,144,-19),(142,5,104,23,76,26),(60,73,36,109,15,139),(-23,148,-72,148,-109,139)]), in: &c)
            cut(contour((-75,115), [(-64,67,-20,20,59,10),(43,54,13,98,-19,128),(-40,133,-64,128,-75,115)]), in: &c)
            dark(ellipse(31,-47,20,8), in: &c)
            dark(disc(139,-16,8), in: &c)
        case 4: // Deer: branching antlers have finer optical weight than the neck.
            silhouette(contour((-70,140), [(-54,61,-60,20,-49,-14),(-83,-42,-101,-68,-91,-79),(-68,-82,-48,-60,-35,-51),(-13,-81,27,-72,43,-43),(69,-28,104,-13,136,1),(125,24,90,31,66,29),(48,56,30,100,35,140),(-2,147,-36,147,-70,140)]), in: &c)
            for side in [-1.0,1.0] {
                line([(side*18,-56),(side*37,-95),(side*78,-134)], in: &c, width: 11)
                line([(side*39,-99),(side*28,-143)], in: &c, width: 8)
                line([(side*59,-118),(side*89,-115)], in: &c, width: 8)
            }
            dark(ellipse(28,-30,17,8), in: &c); cut(ellipse(-16,40,22,58), in: &c)
        case 5: // Rabbit: long ears and a compact, rounded haunch.
            silhouette(contour((-117,109), [(-138,52,-87,5,-45,7),(-47,-34,-37,-88,-19,-147),(5,-137,4,-82,4,-35),(18,-77,40,-123,62,-129),(76,-104,46,-40,30,-12),(64,-7,84,15,87,41),(122,53,130,62,124,78),(105,88,87,82,80,85),(68,119,17,143,-42,131),(-80,144,-108,139,-117,109)]), in: &c)
            dark(ellipse(47,28,18,9), in: &c)
            curve([(-19,-115),(-27,-76),(-25,-48),(-16,-24)], in: &c, width: 7, color: paper)
            cut(ellipse(-67,37,57,74), in: &c)
        case 6: // Horse: smooth face, sloping brow and a separate swept mane.
            silhouette(contour((-94,141), [(-103,59,-104,7,-73,-46),(-83,-72,-71,-111,-45,-142),(-28,-111,-14,-99,12,-95),(41,-93,57,-65,73,-36),(94,-2,117,21,126,38),(120,57,104,71,87,73),(57,59,42,43,19,32),(28,64,33,107,48,141),(-2,151,-54,151,-94,141)]), in: &c)
            cut(contour((-74,129), [(-83,57,-91,10,-65,-37),(-58,-61,-48,-81,-37,-95),(-45,-50,-32,-5,-28,27),(-42,49,-49,92,-44,137),(-57,136,-68,133,-74,129)]), in: &c)
            dark(ellipse(30,-40,19,10), in: &c); dark(disc(101,43,6), in: &c)
        case 7: // Elephant: broad ear, tusk and a continuous curling trunk.
            silhouette(contour((-133,109), [(-148,61,-129,-48,-78,-74),(-50,-105,13,-102,43,-73),(100,-84,124,-38,110,4),(106,44,136,102,103,127),(72,150,34,127,35,93),(46,112,65,121,75,100),(83,81,67,43,55,31),(46,72,8,112,-39,119),(-76,144,-116,136,-133,109)]), in: &c)
            cut(contour((-51,-65), [(-2,-96,49,-51,31,6),(17,57,-37,86,-68,54),(-90,21,-88,-38,-51,-65)]), in: &c)
            dark(ellipse(75,-24,17,9), in: &c)
            cut(contour((66,16), [(82,32,85,52,72,71),(79,45,63,40,58,32),(59,25,63,20,66,16)]), in: &c)
        case 8: // Cat: sitting silhouette, lifted ears and a curling tail.
            silhouette(contour((-77,129), [(-116,82,-92,26,-54,5),(-71,-35,-71,-70,-67,-116),(-39,-108,-23,-92,-8,-81),(13,-91,27,-108,52,-119),(59,-77,68,-32,46,1),(77,42,76,102,49,131),(13,142,-46,144,-77,129)]), in: &c)
            curve([(-69,115),(-161,109),(-131,17),(-98,16)], in: &c, width: 23)
            dark(ellipse(-40,-41,21,8), in: &c); dark(ellipse(18,-41,21,8), in: &c)
            cut(polygon([(-13,-15),(4,-15),(-4,-4)]), in: &c)
            curve([(6,35),(30,60),(28,99),(14,121)], in: &c, width: 6, color: paper)
        case 9: // Dog: an ear lies behind the long, calm profile.
            silhouette(contour((-105,140), [(-106,73,-99,27,-80,-16),(-82,-77,-34,-115,20,-93),(54,-81,63,-42,87,-22),(113,-19,126,-12,139,0),(144,24,116,35,82,35),(70,47,51,62,42,84),(30,110,32,126,46,141),(-4,151,-58,150,-105,140)]), in: &c)
            cut(contour((-48,-69), [(-14,-103,35,-60,17,-14),(10,18,-20,43,-39,21),(-61,-9,-68,-43,-48,-69)]), in: &c)
            dark(ellipse(49,-29,18,9), in: &c); dark(ellipse(127,-3,19,14), in: &c)
            curve([(79,30),(77,39),(69,44),(59,45)], in: &c, width: 5, color: paper)
        case 10: // Snake: a loop with a tapered head and a fine forked tongue.
            curve([(-107,110),(140,139),(-100,-19),(39,-61)], in: &c, width: 39)
            silhouette(contour((14,-78), [(34,-108,73,-112,107,-95),(123,-84,132,-69,128,-58),(99,-45,63,-40,33,-54),(21,-60,18,-69,14,-78)]), in: &c)
            dark(ellipse(90,-79,14,7), in: &c)
            line([(128,-64),(145,-52),(148,-42)], in: &c, width: 3, color: paper)
            line([(145,-52),(155,-52)], in: &c, width: 3, color: paper)
        case 11: // Fish: a flowing body, independent fins and a forked tail.
            silhouette(contour((-145,4), [(-108,-77,14,-88,80,-16),(107,-33,125,-60,145,-80),(138,-30,133,10,148,69),(120,48,100,28,81,25),(14,96,-108,76,-145,4)]), in: &c)
            silhouette(contour((-37,-53), [(-6,-92,18,-113,47,-112),(38,-85,37,-69,32,-50),(-2,-60,-18,-60,-37,-53)]), in: &c)
            silhouette(polygon([(-5,57),(38,105),(55,45)]), in: &c)
            dark(disc(-98,-3,9), in: &c)
            curve([(-50,-41),(-30,-20),(-29,17),(-48,44)], in: &c, width: 7, color: paper)
            curve([(-11,2),(11,-19),(34,-18),(54,0)], in: &c, width: 5, color: paper)
        case 12: // Dolphin: a curved back, long rostrum and swept flukes.
            silhouette(contour((-145,66), [(-128,-12,-16,-100,73,-59),(101,-49,124,-17,147,-3),(121,8,102,9,84,7),(49,56,-24,69,-91,75),(-107,98,-119,122,-141,132),(-134,102,-128,81,-145,66)]), in: &c)
            silhouette(contour((3,-51), [(0,-72,-3,-99,3,-124),(24,-107,39,-82,39,-48),(25,-42,16,-43,3,-51)]), in: &c)
            silhouette(contour((-33,40), [(-36,75,-29,93,-4,111),(6,69,7,51,13,39),(-5,38,-18,38,-33,40)]), in: &c)
            dark(disc(92,-17,7), in: &c)
            curve([(-95,58),(-42,55),(5,24),(53,3)], in: &c, width: 5, color: paper)
        case 13: // Whale: calm volume, flukes and three restrained throat pleats.
            silhouette(contour((-145,19), [(-146,-62,-38,-91,48,-42),(80,-23,96,2,108,23),(124,4,145,-12,154,-9),(151,11,141,31,132,42),(146,49,153,65,156,85),(129,90,109,67,94,61),(9,121,-134,110,-145,19)]), in: &c)
            dark(disc(-105,-7,8), in: &c)
            for i in 0..<3 { let dy = Double(i)*12; curve([(-106,39+dy),(-79,60+dy),(-48,73+dy),(-15,65+dy)], in: &c, width: 4, color: paper) }
            silhouette(contour((12,68), [(25,98,44,115,69,119),(63,90,46,68,38,61),(29,61,20,64,12,68)]), in: &c)
            curve([(-71,-75),(-91,-98),(-95,-116),(-85,-134)], in: &c, width: 6, color: paper)
            curve([(-69,-75),(-55,-103),(-37,-114),(-19,-119)], in: &c, width: 6, color: paper)
        case 14: // Swan: long S neck, quiet body, a carved wing.
            silhouette(contour((-129,103), [(-142,57,-86,39,-35,48),(11,55,38,57,45,30),(52,-1,-28,-18,-26,-73),(-25,-115,21,-148,48,-120),(65,-104,53,-82,33,-76),(19,-61,21,-50,48,-25),(94,10,104,57,75,80),(120,88,136,65,148,57),(145,88,117,116,73,128),(-16,147,-102,145,-129,103)]), in: &c)
            cut(contour((-93,76), [(-43,46,4,76,51,84),(20,119,-52,123,-93,76)]), in: &c)
            dark(disc(39,-109,6), in: &c); cut(polygon([(52,-106),(90,-96),(51,-87)]), in: &c)
        case 15: // Eagle: articulate feather tips rather than a plane pictogram.
            silhouette(contour((0,142), [(-19,109,-28,70,-32,36),(-85,41,-132,4,-153,-53),(-143,-60,-131,-41,-115,-31),(-137,-67,-134,-91,-128,-100),(-108,-76,-90,-51,-76,-51),(-87,-87,-78,-106,-67,-113),(-44,-84,-40,-42,-15,-33),(-7,-60,5,-65,14,-46),(25,-39,32,-32,33,-16),(64,-52,67,-90,84,-116),(100,-103,100,-80,89,-57),(107,-57,125,-84,143,-102),(152,-79,142,-49,124,-31),(137,-40,150,-53,157,-47),(130,6,91,35,33,37),(24,72,17,112,0,142)]), in: &c)
            cut(polygon([(12,-39),(38,-24),(13,-17)]), in: &c)
            for side in [-1.0,1.0] { curve([(side*33,13),(side*66,11),(side*94,-8),(side*112,-29)], in: &c, width: 5, color: paper) }
        case 16: // Owl: layered wings, a facial disc and small almond eyes.
            silhouette(contour((0,141), [(-80,145,-116,83,-111,-12),(-113,-49,-110,-98,-102,-132),(-73,-116,-51,-96,-35,-97),(-13,-110,13,-110,35,-97),(51,-96,73,-116,102,-132),(110,-98,113,-49,111,-12),(116,83,80,145,0,141)]), in: &c)
            cut(contour((0,30), [(-35,61,-88,15,-79,-33),(-70,-80,-21,-82,0,-40),(21,-82,70,-80,79,-33),(88,15,35,61,0,30)]), in: &c)
            for side in [-1.0,1.0] { dark(ellipse(side*37-17,-32,34,15), in: &c); curve([(side*77,40),(side*88,62),(side*70,94),(side*46,114)], in: &c, width: 6, color: paper) }
            dark(polygon([(-13,11),(13,11),(0,31)]), in: &c)
        default: assertionFailure("Unregistered creature form")
        }
    }

    private func material(_ form: Int, in c: inout GraphicsContext, t: Double) {
        switch form {
        case 1:
            silhouette(polygon([(-139,134),(-139,-27),(-110,-27),(-110,-58),(-81,-58),(-81,-27),(-53,-27),(-53,37),(53,37),(53,-27),(81,-27),(81,-58),(110,-58),(110,-27),(139,-27),(139,134)]),in: &c)
            silhouette(polygon([(-49,38),(-49,-88),(0,-139),(49,-88),(49,38)]),in: &c);dark(block(-26,63,52,71,26),in: &c)
        case 2:
            for a in [0.0,60,120,180,240,300] {var ice=c;ice.rotate(by: .degrees(a));line([(0,0),(0,-141)],in: &ice,width: 26);line([(-35,-79),(0,-104),(35,-79)],in: &ice,width: 17)}
            cut(disc(0,0,22),in: &c)
        case 3:
            for (x,y,r) in [(-74.0,-79.0,46.0),(64,-86,37),(0,0,54),(-74,82,36),(76,75,47)] {silhouette(polygon([(x-r,y-21),(x-14,y-r),(x+r,y-9),(x+21,y+r),(x-r,y+24)]),in: &c);cut(disc(x+4,y-7,10),in: &c)}
        case 4:
            for (i,y) in [-87.0,-18,55].enumerated() {curve([(-139,y),(-60,y-51),(58,y+62),(139,y-9)],in: &c,width: CGFloat(42-i*4))}
            cut(ellipse(-32,-27,64,27),in: &c)
        case 5:
            // Staggered, tapered fog banks leave actual negative space.
            for (x,y,w) in [(-138.0,-80.0,228.0),(-91,-4,237),(-125,75,204)] {
                silhouette(contour((x,y), [(x+32,y-32,x+w-34,y-29,x+w,y-4),(x+w+10,y+11,x+w-9,y+26,x+w-31,y+22),(x+w*0.5,y+5,x+28,y+31,x,y),]), in: &c)
            }
        case 6:
            silhouette(leaf(286,163),in: &c)
            curve([(-54,-20),(-62,20),(-33,75),(0,91)],in: &c,width: 14,color: paper)
        case 7:
            silhouette(polygon([(0,-157),(25,-43),(112,-90),(64,-8),(157,0),(50,25),(97,107),(17,53),(0,157),(-20,43),(-111,86),(-56,6),(-157,-9),(-50,-31),(-81,-112),(-15,-51)]),in: &c)
            cut(disc(0,0,32),in: &c)
        case 8:
            silhouette(polygon([(-135,77),(-107,-29),(-29,-98),(70,-69),(137,16),(106,115),(-23,137)]),in: &c)
            cut(polygon([(-48,-38),(19,-10),(61,69),(-31,99),(-69,26)]),in: &c);dark(disc(29,38,15),in: &c)
        case 9:
            silhouette(polygon([(-141,127),(-103,70),(-47,57),(-19,22),(16,67),(66,49),(108,85),(144,127)]),in: &c)
            for (x,y,r) in [(-96.0,-77.0,26.0),(15,-119,33),(83,-35,29),(-30,-15,21)] {silhouette(disc(x,y,r),in: &c)}
        case 10:
            silhouette(ellipse(-139,24,278,106),in: &c)
            for (x,y,w,h) in [(-129.0,-54.0,64.0,53.0),(-24,-130,87,63),(91,-49,47,42),(-21,-2,38,33)] {silhouette(block(x,y,w,h,12),in: &c)}
            curve([(-114,83),(-21,44),(14,137),(114,77)],in: &c,width: 12,color: paper)
        case 11:
            silhouette(polygon([(-108,88),(-89,-93),(-22,-151),(74,-91),(117,79),(0,144)]),in: &c)
            line([(-22,-136),(-20,72),(0,126),(74,-78)],in: &c,width: 13,color: paper);line([(-86,-75),(-20,72),(104,68)],in: &c,width: 10,color: paper)
        case 12:
            silhouette(disc(0,0,144),in: &c)
            curve([(-97,-92),(45,-42),(-51,40),(115,79)],in: &c,width: 23,color: paper)
            curve([(-134,2),(-12,-13),(-54,142),(45,122)],in: &c,width: 11,color: paper)
        case 13:
            silhouette(polygon([(-117,-132),(117,-132),(90,122),(-90,122)]),in: &c)
            dark(polygon([(-89,-106),(87,-106),(66,90),(-66,90)]),in: &c)
            line([(-51,26),(43,-68)],in: &c,width: 19,color: paper)
        case 14:
            silhouette(polygon([(-133,-129),(133,-129),(133,-72),(32,-72),(32,72),(133,72),(133,129),(-133,129),(-133,72),(-32,72),(-32,-72),(-133,-72)]),in: &c)
            line([(-101,-102),(103,-102)],in: &c,width: 10,color: paper)
        case 15:
            silhouette(block(-139,-128,278,256,24),in: &c)
            for (x,y,r) in [(-65.0,-54.0,34.0),(53,-70,23),(-12,32,46),(89,69,29)] {dark(disc(x,y,r),in: &c);cut(disc(x+5,y-7,r*0.3),in: &c)}
        case 16:
            silhouette(ellipse(-141,-104,282,240),in: &c)
            for y in [-46.0,4,56] {curve([(-97,y),(-56,y-28),(52,y+35),(104,y-8)],in: &c,width: 11,color: paper)}
        default: assertionFailure("Unregistered material form")
        }
    }

    private func temporal(_ form: Int, in c: inout GraphicsContext, t: Double) {
        switch form {
        case 1:
            silhouette(disc(0,-32,91),in: &c)
            for a in [-70.0,-35,0,35,70] {var r=c;r.rotate(by: .degrees(a));line([(0,-118),(0,-151)],in: &r,width: 15)}
            dark(block(-160,33,320,130,0),in: &c);line([(-142,34),(142,34)],in: &c,width: 17,color: paper)
        case 2:
            silhouette(disc(-28,-23,119),in: &c);dark(disc(36,-62,111),in: &c)
            line([(-141,118),(139,118)],in: &c,width: 26);cut(disc(101,-16,17),in: &c)
        case 3:
            silhouette(disc(0,0,82),in: &c);rayWheel(8,radius: 131,length: 44,breadth: 20,in: &c);cut(disc(0,0,28),in: &c)
        case 4:
            silhouette(block(-130,-102,260,229,20),in: &c)
            cut(polygon([(-111,-93),(111,-93),(80,-27),(47,-58),(0,18),(-40,-51),(-71,-27)]),in: &c)
            for x in [-72.0,0,72] {line([(x,50),(x,93)],in: &c,width: 11,color: paper)}
        case 5:
            line([(0,-27),(0,137)],in: &c,width: 21);var p=c;p.translateBy(x: 0,y: -50);rayWheel(5,radius: 39,length: 138,breadth: 44,in: &p,t: t);cut(disc(0,-50,0),in: &p)
            cut(disc(0,-50,23),in: &c)
        case 6:
            silhouette(disc(0,-31,107),in: &c)
            for y in [29.0,65,101,137] {line([(-128,y),(128,y)],in: &c,width: 17,color: y == 65 ? paper : accent)}
        case 7:
            for (x,y,a) in [(-80.0,-49.0,-40.0),(56,-70,31),(0,65,-16)] {var l=c;l.translateBy(x: x,y: y);l.rotate(by: .degrees(a));silhouette(leaf(148,72),in: &l);line([(0,-49),(0,49)],in: &l,width: 8,color: paper)}
        case 8:
            for i in 0..<4 {var s=c;s.rotate(by: .degrees(Double(i)*90));silhouette(polygon([(13,-13),(13,-139),(139,-139),(139,-13)]),in: &s);cut(disc(77,-77,23),in: &s)}
        case 9:
            silhouette(block(-133,-111,266,250,21),in: &c);dark(block(-116,-54,232,13,4),in: &c)
            for x in [-73.0,73] {line([(x,-143),(x,-90)],in: &c,width: 20,color: paper)}
            for y in [0.0,51,102] {for x in [-68.0,0,68] {cut(block(x-14,y-14,28,28,7),in: &c)}}
        case 10:
            silhouette(block(-142,-95,284,227,26),in: &c);dark(block(-121,-29,242,14,5),in: &c)
            for x in [-62.0,62] {cut(block(x-37,3,74,98,16),in: &c)}
            line([(-84,-127),(-84,-67)],in: &c,width: 20);line([(84,-127),(84,-67)],in: &c,width: 20)
        case 11:
            sweep(114,52,293,in: &c,width: 34);silhouette(polygon([(58,-112),(136,-130),(127,-49)]),in: &c)
            cut(polygon([(-22,-66),(63,0),(-22,66)]),in: &c)
        case 12:
            sweep(114,-110,128,in: &c,width: 34);silhouette(polygon([(-58,-112),(-136,-130),(-127,-49)]),in: &c)
            cut(polygon([(22,-66),(-63,0),(22,66)]),in: &c)
        case 13:
            rim(110,in: &c,width: 30);cut(disc(0,0,57),in: &c)
            for side in [-1.0,1.0] {silhouette(polygon([(side*29,88),(side*112,142),(side*106,61)]),in: &c)}
            dark(polygon([(0,-39),(13,-11),(45,-10),(21,12),(29,43),(0,27),(-29,43),(-21,12),(-45,-10),(-13,-11)]),in: &c)
        case 14:
            silhouette(disc(0,0,139),in: &c);dark(disc(0,0,107),in: &c)
            line([(0,-73),(0,9),(62,41)],in: &c,width: 21,color: paper);line([(-109,82),(104,82)],in: &c,width: 14)
        case 15:
            sweep(133,-90,180-t*35,in: &c,width: 28);rim(81,in: &c,width: 25)
            line([(0,-39),(0,42)],in: &c,width: 24,color: paper);cut(disc(0,62,10),in: &c)
        case 16:
            for (x,h) in [(-96.0,76.0),(-32,132),(32,190),(96,254)] {silhouette(block(x-21,132-h,42,h,12),in: &c)}
            line([(-127,149),(128,149)],in: &c,width: 11,color: paper)
        default: assertionFailure("Unregistered temporal form")
        }
    }

    private func anatomy(_ form: Int, in c: inout GraphicsContext, t: Double) {
        switch form {
        case 1:
            silhouette(contour((-96,138), [(-112,86,-113,33,-96,-20),(-112,-73,-65,-131,-14,-139),(47,-152,84,-99,73,-45),(91,-22,104,-5,119,8),(114,20,94,24,84,25),(96,47,80,62,66,63),(62,92,35,98,21,105),(17,123,26,136,42,141),(-6,148,-55,148,-96,138)]), in: &c)
            curve([(-35,-84),(9,-117),(45,-84),(39,-49)], in: &c, width: 5, color: paper.opacity(0.65))
            dark(ellipse(52,-31,21,7), in: &c)
            curve([(73,46),(64,50),(55,49),(48,48)], in: &c, width: 4, color: paper)
        case 2:
            silhouette(contour((-145,127), [(-143,27,-127,0,-83,-8),(-55,-11,-39,-22,-31,-56),(-12,-58,12,-58,31,-56),(39,-22,55,-11,83,-8),(127,0,143,27,145,127),(-54,142,54,142,-145,127)]), in: &c)
            silhouette(ellipse(-43,-143,86,91), in: &c)
            curve([(-94,18),(-50,32),(-20,18),(0,33)], in: &c, width: 5, color: paper)
            curve([(94,18),(50,32),(20,18),(0,33)], in: &c, width: 5, color: paper)
        case 3:
            c.rotate(by: .degrees(12))
            silhouette(contour((-66,-137), [(-60,-79,-66,-10,-74,48),(-94,66,-105,108,-79,127),(-42,149,90,147,126,113),(133,89,112,66,89,59),(54,43,36,-4,31,-137),(-5,-146,-38,-144,-66,-137)]), in: &c)
            curve([(-46,24),(-40,61),(-15,82),(17,82)], in: &c, width: 6, color: paper)
            for (x,y) in [(66.0,82.0),(86,90),(105,97)] {line([(x,y),(x+5,y+19)], in: &c, width: 4, color: ink)}
        case 4:
            for side in [-1.0,1.0] {var foot=c;foot.translateBy(x: side*63,y: side*27);foot.rotate(by: .degrees(side*12));silhouette(ellipse(-34,-107,68,161),in: &foot);silhouette(ellipse(-40,60,80,52),in: &foot);for x in [-22.0,8,32] {silhouette(disc(x,-122+abs(x)*0.5,13),in: &foot)}}
        case 5:
            silhouette(block(-144,-125,288,250,38),in: &c)
            for i in 0..<4 {let x = -105.0+Double(i)*66;curve([(x,-92),(x+39,-37),(x-34,34),(x+17,97)],in: &c,width: 16,color: paper)}
        case 6: // One rounded drop, distinct from the symmetrical dew lens.
            var drop=Path();drop.move(to: CGPoint(x: 0,y: -146))
            drop.addCurve(to: CGPoint(x: 110,y: 35),control1: CGPoint(x: 34,y: -62),control2: CGPoint(x: 110,y: -32))
            drop.addCurve(to: CGPoint(x: -110,y: 35),control1: CGPoint(x: 110,y: 166),control2: CGPoint(x: -110,y: 166))
            drop.addCurve(to: CGPoint(x: 0,y: -146),control1: CGPoint(x: -110,y: -32),control2: CGPoint(x: -34,y: -62))
            silhouette(drop,in: &c)
            curve([(-57,22),(-63,68),(-23,105),(11,100)],in: &c,width: 15,color: paper)
        case 7:
            for side in [-1.0,1.0] {var lung=c;lung.scaleBy(x: side,y: 1);silhouette(ellipse(9,-86,131,215),in: &lung);curve([(21,-39),(59,-27),(66,49),(104,68)],in: &lung,width: 13,color: paper)}
            line([(0,-143),(0,-41)],in: &c,width: 25)
        case 8:
            var p=Path();p.move(to: CGPoint(x: 0,y: -53));p.addCurve(to: CGPoint(x: 0,y: 137),control1: CGPoint(x: -173,y: -169),control2: CGPoint(x: -180,y: 7));p.addCurve(to: CGPoint(x: 0,y: -53),control1: CGPoint(x: 180,y: 7),control2: CGPoint(x: 173,y: -169));silhouette(p,in: &c)
            line([(-114,7),(-64,7),(-38,-38),(-6,67),(20,-7),(59,7),(114,7)],in: &c,width: 15,color: paper)
        case 9:
            silhouette(block(-144,-94,288,190,41),in: &c)
            dark(block(-133,-37,266,78,12),in: &c)
            line([(-120,0),(-68,0),(-38,-63),(-6,69),(25,-25),(56,0),(120,0)],in: &c,width: 18,color: paper)
        case 10:
            // A calm face, lowered lids and two small blush fields.
            silhouette(contour((0,142), [(-78,121,-118,42,-98,-52),(-85,-139,-40,-150,0,-146),(40,-150,85,-139,98,-52),(118,42,78,121,0,142)]), in: &c)
            for side in [-1.0,1.0] {
                curve([(side*17,-19),(side*34,-10),(side*51,-10),(side*64,-22)], in: &c, width: 6, color: ink)
                cut(ellipse(side*62-22,16,44,19), in: &c)
            }
            curve([(-26,74),(-9,83),(9,83),(26,74)], in: &c, width: 5, color: paper)
        case 11:
            silhouette(ellipse(-126,-147,252,294),in: &c)
            dark(ellipse(-71,-51,142,199),in: &c)
            for x in [-95.0,-49,0,49,95] {curve([(x,-111),(x+29,-59),(x-31,43),(x,97)],in: &c,width: 12,color: paper)}
        case 12:
            for i in 0..<7 {let y = -123.0+Double(i)*41;let w = 72.0-abs(Double(i)-3)*8;silhouette(block(-w/2,y-15,w,29,10),in: &c);line([(-w*0.85,y),(w*0.85,y)],in: &c,width: 15)}
            line([(0,-136),(0,136)],in: &c,width: 7,color: paper)
        case 13:
            c.rotate(by: .degrees(-33));silhouette(block(-29,-104,58,209,26),in: &c)
            for y in [-108.0,108] {for x in [-35.0,35] {silhouette(disc(x,y,43),in: &c)}}
            line([(0,-62),(0,66)],in: &c,width: 10,color: paper)
        case 14:
            silhouette(ellipse(-134,-120,268,248),in: &c)
            line([(-66,-90),(58,87)],in: &c,width: 18,color: ink)
            for i in 0..<5 {let y = -66.0+Double(i)*34;let x = -50.0+Double(i)*23;line([(x-28,y+12),(x+28,y-12)],in: &c,width: 12,color: paper)}
        case 15:
            for r in [136.0,100,64] {sweep(r,-210,38,in: &c,width: 22)}
            curve([(-36,79),(-49,16),(64,-32),(22,86)],in: &c,width: 21)
            curve([(-80,96),(-19,188),(116,92),(117,9)],in: &c,width: 21)
        case 16:
            silhouette(block(-110,-61,220,181,42),in: &c)
            for x in [-90.0,-35,20,75] {silhouette(block(x,-139,49,144,19),in: &c);line([(x+10,-80),(x+32,-80)],in: &c,width: 7,color: paper)}
            silhouette(block(-142,-21,86,82,32),in: &c);line([(-63,54),(81,54)],in: &c,width: 10,color: paper)
        default: assertionFailure("Unregistered anatomy form")
        }
    }

    private func people(_ form: Int, in c: inout GraphicsContext, t: Double) {
        switch form {
        case 1:
            silhouette(disc(0,-94,43), in: &c)
            silhouette(contour((-58,111), [(-65,52,-54,-10,-28,-27),(-10,-40,10,-40,28,-27),(54,-10,65,52,58,111),(-2,124,2,124,-58,111)]), in: &c)
            for side in [-1.0,1.0] {curve([(side*40,5),(side*60,7),(side*68,37),(side*80,46)], in: &c, width: 17);line([(side*24,117),(side*34,142)], in: &c, width: 16)}
        case 2:
            person(-43,0,height: 259,in: &c);person(69,53,height: 146,in: &c)
            curve([(-84,9),(-74,79),(51,120),(101,66)],in: &c,width: 24,color: paper)
        case 3:
            person(-39,0,height: 274,in: &c);person(69,66,height: 131,in: &c)
            line([(-96,28),(-116,91)],in: &c,width: 28);line([(-4,13),(42,47)],in: &c,width: 19,color: paper)
        case 4:
            person(-94,18,height: 218,in: &c);person(94,18,height: 218,in: &c);person(0,65,height: 137,in: &c)
            curve([(-92,99),(-60,143),(61,143),(94,99)],in: &c,width: 14,color: paper)
        case 5:
            person(-70,5,height: 242,in: &c);person(70,5,height: 242,in: &c)
            line([(-22,7),(0,42),(23,7)],in: &c,width: 21,color: paper)
        case 6:
            person(0,3,height: 256,in: &c)
            // An unmarked figure: avoid a blindfold implying criminality.
            cut(ellipse(-24,-103,48,17), in: &c)
        case 7:
            silhouette(polygon([(-11,-59),(88,-31),(131,130),(-131,130),(-64,-33)]),in: &c);person(0,-7,height: 230,in: &c)
            cut(polygon([(0,5),(12,33),(43,33),(20,52),(28,82),(0,64),(-28,82),(-20,52),(-43,33),(-12,33)]),in: &c)
        case 8:
            person(0,5,height: 255,in: &c);silhouette(block(-62,-107,124,58,15),in: &c)
            cut(block(-110,-54,220,20,10),in: &c);line([(-67,47),(64,84)],in: &c,width: 15,color: paper)
        case 9:
            for side in [-1.0,1.0] {var wing=c;wing.scaleBy(x: side,y: 1);silhouette(polygon([(34,7),(145,-104),(138,35),(98,73),(62,68)]),in: &wing);line([(66,31),(116,-27)],in: &wing,width: 10,color: paper)}
            person(0,15,height: 218,in: &c);c.stroke(ellipse(-51,-143,102,29),with: .color(paper),style: StrokeStyle(lineWidth: 12))
        case 10:
            silhouette(contour((0,137), [(-81,115,-106,43,-93,-32),(-99,-69,-88,-102,-77,-139),(-55,-127,-39,-97,-29,-91),(-11,-97,11,-97,29,-91),(39,-97,55,-127,77,-139),(88,-102,99,-69,93,-32),(106,43,81,115,0,137)]), in: &c)
            for side in [-1.0,1.0] {dark(polygon([(side*20,-9),(side*61,-27),(side*53,0)]), in: &c)}
            curve([(-32,69),(-11,79),(11,79),(32,69)], in: &c, width: 7, color: paper)
        case 11:
            silhouette(contour((-117,128), [(-102,80,-112,13,-93,-57),(-70,-156,69,-156,93,-57),(112,13,103,77,117,128),(80,119,62,97,45,122),(23,142,3,106,-18,124),(-48,147,-63,105,-83,124),(-100,137,-108,137,-117,128)]), in: &c)
            for x in [-37.0,37] {dark(ellipse(x-10,-41,20,28), in: &c)}
            dark(ellipse(-13,19,26,34), in: &c)
        case 12:
            silhouette(disc(0,-92,49),in: &c);silhouette(polygon([(-61,-30),(61,-30),(86,82),(-86,82)]),in: &c)
            silhouette(block(-127,87,254,52,9),in: &c);line([(-86,113),(86,113)],in: &c,width: 9,color: paper)
        case 13:
            person(-55,0,height: 249,in: &c);person(55,0,height: 249,in: &c)
            curve([(-33,17),(-9,-16),(13,-16),(34,17)],in: &c,width: 13,color: paper)
            cut(ellipse(-34,73,68,32),in: &c)
        case 14:
            person(-95,-15,height: 166,in: &c);person(0,-42,height: 190,in: &c);person(95,-15,height: 166,in: &c)
            person(-51,65,height: 173,in: &c);person(51,65,height: 173,in: &c)
            line([(-65,123),(64,123)],in: &c,width: 8,color: paper)
        case 15:
            person(-24,1,height: 260,in: &c);line([(102,-139),(102,139)],in: &c,width: 20)
            silhouette(block(-105,1,48,107,19),in: &c);cut(ellipse(82,-134,40,37),in: &c)
        case 16:
            silhouette(polygon([(0,-139),(130,-92),(114,41),(56,115),(0,145),(-56,115),(-114,41),(-130,-92)]),in: &c)
            dark(disc(0,-37,37),in: &c);dark(block(-45,12,90,89,38),in: &c)
            line([(-73,24),(-61,78),(0,115),(61,78),(73,24)],in: &c,width: 10,color: paper)
        default: assertionFailure("Unregistered people form")
        }
    }

    private func architecture(_ form: Int, in c: inout GraphicsContext, t: Double) {
        switch form {
        case 1:
            silhouette(block(-145,-36,290,174,5),in: &c)
            for x in [-119.0,0,119] {silhouette(block(x-24,-125,48,148,5),in: &c);for dx in [-17.0,17] {silhouette(block(x+dx-8,-148,16,40,3),in: &c)}}
            dark(block(-34,48,68,90,32),in: &c)
        case 2:
            silhouette(polygon([(-83,138),(-68,-97),(0,-150),(68,-97),(83,138)]),in: &c)
            for y in [-65.0,3,70] {cut(block(-22,y,44,29,6),in: &c)}
            line([(-105,141),(106,141)],in: &c,width: 18)
        case 3:
            silhouette(polygon([(-155,28),(0,-130),(155,28),(118,70),(0,-51),(-118,70)]),in: &c)
            line([(-99,69),(-99,137),(101,137),(101,69)],in: &c,width: 22)
        case 4:
            silhouette(block(-144,-129,288,258,9),in: &c)
            for y in [-65.0,0,65] {line([(-136,y),(135,y)],in: &c,width: 11,color: paper)}
            for (x,y) in [(-68.0,-125.0),(37,-59),(-68,7),(37,73)] {line([(x,y),(x,y+53)],in: &c,width: 10,color: paper)}
        case 5:
            for x in [-110.0,-55,0,55,110] {silhouette(polygon([(x-16,128),(x-16,-104),(x,-139),(x+16,-104),(x+16,128)]),in: &c)}
            line([(-143,-41),(143,-41)],in: &c,width: 22);line([(-143,69),(143,69)],in: &c,width: 22)
        case 6:
            silhouette(block(-106,-137,212,183,13),in: &c);dark(block(-80,-111,160,152,6),in: &c)
            line([(-143,50),(143,50)],in: &c,width: 23)
            for x in [-120.0,-60,0,60,120] {line([(x,52),(x,131)],in: &c,width: 18)}
            line([(-143,139),(143,139)],in: &c,width: 23)
        case 7:
            silhouette(block(-145,-139,290,277,130),in: &c);dark(block(-99,-89,198,228,94),in: &c)
            line([(-36,45),(-76,139)],in: &c,width: 12,color: paper);line([(36,45),(76,139)],in: &c,width: 12,color: paper)
        case 8:
            var p=Path();p.move(to: CGPoint(x: -123,y: 136));p.addLine(to: CGPoint(x: -123,y: -15));p.addCurve(to: CGPoint(x: 123,y: -15),control1: CGPoint(x: -123,y: -174),control2: CGPoint(x: 123,y: -174));p.addLine(to: CGPoint(x: 123,y: 136));c.stroke(p,with: surface,style: StrokeStyle(lineWidth: 43))
            line([(-151,139),(-91,139)],in: &c,width: 17,color: paper);line([(91,139),(151,139)],in: &c,width: 17,color: paper)
        case 9:
            silhouette(polygon([(-145,134),(145,134),(110,48),(82,48),(65,-15),(46,-15),(0,-143),(-46,-15),(-65,-15),(-82,48),(-110,48)]),in: &c)
            dark(block(-26,70,52,64,25),in: &c);line([(-76,34),(76,34)],in: &c,width: 10,color: paper)
        case 10:
            silhouette(block(-94,-14,188,148,5),in: &c);silhouette(block(-43,-143,86,194,10),in: &c)
            line([(-48,-82),(48,-82)],in: &c,width: 15,color: paper);line([(0,-118),(0,-42)],in: &c,width: 13,color: paper)
            dark(block(-23,68,46,66,23),in: &c)
        case 11:
            // The dome joins the plinth; crescent and arches carry identity.
            silhouette(block(-93,19,186,115,5), in: &c)
            silhouette(contour((-90,21), [(-95,-34,-54,-54,0,-99),(54,-54,95,-34,90,21),(-28,30,28,30,-90,21)]), in: &c)
            for side in [-1.0,1.0] {
                silhouette(block(side*126-13,-87,26,221,7), in: &c)
                silhouette(polygon([(side*126-21,-87),(side*126,-121),(side*126+21,-87)]), in: &c)
            }
            let crescent=disc(5,-127,16).subtracting(disc(13,-132,14));silhouette(crescent, in: &c)
            dark(block(-22,67,44,67,22), in: &c)
            for x in [-60.0,60] {dark(block(x-12,66,24,38,12), in: &c)}
        case 12:
            silhouette(block(-136,-57,272,195,7),in: &c)
            for (x,y,w) in [(-114.0,-99.0,58.0),(-35,-142,70),(56,-99,58)] {silhouette(polygon([(x,y+55),(x+w,y+55),(x+w/2,y)]),in: &c)}
            for x in [-93.0,0,93] {dark(block(x-18,15,36,56,18),in: &c)}
        case 13:
            silhouette(polygon([(-144,-10),(0,-132),(144,-10),(110,13),(110,134),(-110,134),(-110,13)]),in: &c)
            dark(block(-25,48,50,86,6),in: &c);cut(block(-83,36,43,43,5),in: &c);cut(block(41,36,43,43,5),in: &c)
        case 14:
            silhouette(polygon([(-77,139),(-41,-82),(41,-82),(77,139)]),in: &c);silhouette(block(-59,-137,118,62,12),in: &c)
            cut(block(-34,-122,68,30,5),in: &c)
            line([(-43,10),(43,10)],in: &c,width: 17,color: paper);line([(-60,82),(60,82)],in: &c,width: 17,color: paper)
            line([(-113,-99),(-149,-129)],in: &c,width: 16);line([(113,-99),(149,-129)],in: &c,width: 16)
        case 15:
            silhouette(polygon([(-139,135),(-139,-105),(-97,-129),(-90,-33),(-50,-67),(-29,23),(24,-38),(54,-4),(88,-104),(139,-78),(139,135)]),in: &c)
            dark(block(-23,53,46,82,20),in: &c);line([(-120,96),(-61,96)],in: &c,width: 10,color: paper)
        case 16:
            silhouette(block(-144,-129,288,258,9),in: &c);dark(block(-90,-76,180,152,8),in: &c)
            for x in [-114.0,114] {for y in [-80.0,0,80] {cut(block(x-12,y-18,24,36,5),in: &c)}}
            cut(ellipse(-50,-23,100,46),in: &c)
        default: assertionFailure("Unregistered architecture form")
        }
    }

    private func transport(_ form: Int, in c: inout GraphicsContext, t: Double) {
        switch form {
        case 1:
            silhouette(polygon([(-141,137),(-72,-133),(72,-133),(141,137)]),in: &c)
            for y in [-96.0,-33,43,115] {cut(block(-9,y,18,36,6),in: &c)}
        case 2:
            var p=Path();p.move(to: CGPoint(x: -134,y: 139));p.addCurve(to: CGPoint(x: 12,y: -141),control1: CGPoint(x: 130,y: 54),control2: CGPoint(x: -116,y: -45));p.addLine(to: CGPoint(x: 94,y: -141));p.addCurve(to: CGPoint(x: -12,y: 139),control1: CGPoint(x: -33,y: -13),control2: CGPoint(x: 176,y: 21));p.closeSubpath();silhouette(p,in: &c)
            curve([(-68,133),(174,39),(-83,-24),(54,-132)],in: &c,width: 10,color: paper)
        case 3:
            silhouette(block(-52,-146,104,292,6),in: &c);silhouette(block(-146,-52,292,104,6),in: &c)
            for a in [0.0,90,180,270] {var r=c;r.rotate(by: .degrees(a));line([(0,79),(0,127)],in: &r,width: 11,color: paper)}
        case 4:
            line([(-99,139),(-47,-139)],in: &c,width: 21);line([(99,139),(47,-139)],in: &c,width: 21)
            for y in [-113.0,-55,8,73,130] {let w=59+y*0.22;line([(-w,y),(w,y)],in: &c,width: 28)}
        case 5:
            silhouette(block(-139,-108,278,206,35),in: &c)
            dark(block(-122,-78,244,84,9),in: &c);line([(0,-78),(0,7)],in: &c,width: 14)
            for x in [-89.0,89] {silhouette(disc(x,110,31),in: &c);cut(disc(x,60,13),in: &c)}
        case 6:
            for x in [-88.0,88] {var w=c;w.translateBy(x: x,y: 56);rim(59,in: &w,width: 23)}
            line([(-88,56),(-40,-25),(32,56),(-88,56),(-2,-25),(88,56),(52,-73)],in: &c,width: 21)
            line([(-56,-34),(-5,-34)],in: &c,width: 17,color: paper);line([(47,-75),(81,-75)],in: &c,width: 17,color: paper)
        case 7:
            for x in [-93.0,93] {var w=c;w.translateBy(x: x,y: 70);rim(48,in: &w,width: 25)}
            silhouette(polygon([(-101,42),(-55,-15),(35,-15),(69,47),(13,61),(-25,14)]),in: &c)
            line([(58,-16),(95,65)],in: &c,width: 21);line([(58,-18),(79,-59),(116,-59)],in: &c,width: 16,color: paper)
            line([(-57,-28),(4,-28)],in: &c,width: 20,color: paper)
        case 8:
            silhouette(block(-146,-69,176,147,13),in: &c);silhouette(polygon([(40,-31),(101,-31),(146,22),(146,78),(40,78)]),in: &c)
            dark(block(57,-13,49,42,7),in: &c)
            for x in [-92.0,93] {silhouette(disc(x,91,37),in: &c);cut(disc(x,91,17),in: &c)}
        case 9:
            silhouette(block(-147,-29,294,109,53),in: &c);silhouette(block(-36,-83,92,64,13),in: &c)
            line([(11,-86),(11,-127),(63,-127)],in: &c,width: 17)
            for x in [-89.0,-25,39,103] {cut(disc(x,24,14),in: &c)}
            line([(-88,117),(87,117)],in: &c,width: 14,color: paper)
        case 10:
            silhouette(polygon([(-144,134),(-144,-33),(-92,-33),(-92,28),(92,28),(92,-33),(144,-33),(144,134)]),in: &c)
            silhouette(polygon([(-57,13),(-57,-79),(0,-136),(57,-79),(57,13)]),in: &c)
            for y in [63.0,104] {line([(-112,y),(111,y)],in: &c,width: 10,color: paper)}
        case 11:
            silhouette(block(-143,-54,286,62,10),in: &c)
            for x in [-104.0,-35,35,104] {line([(x,-53),(x,117)],in: &c,width: 29)}
            curve([(-142,114),(-54,68),(16,153),(141,103)],in: &c,width: 17,color: paper)
        case 12:
            silhouette(block(-136,-71,272,209,30),in: &c)
            c.stroke(block(-51,-128,102,58,18),with: surface,style: StrokeStyle(lineWidth: 21))
            for x in [-79.0,79] {line([(x,-59),(x,127)],in: &c,width: 11,color: paper)}
        case 13:
            silhouette(polygon([(-142,-102),(-52,-132),(41,-100),(142,-132),(142,105),(49,135),(-49,105),(-142,135)]),in: &c)
            line([(-51,-108),(-51,89)],in: &c,width: 10,color: paper);line([(46,-77),(46,114)],in: &c,width: 10,color: paper)
            curve([(-111,56),(-77,-92),(33,88),(107,-21)],in: &c,width: 12,color: ink)
        case 14:
            silhouette(block(-148,-89,296,178,20),in: &c);dark(disc(-148,0,29),in: &c);dark(disc(148,0,29),in: &c)
            for y in [-56.0,-14,28,65] {cut(block(57,y,11,23,4),in: &c)}
            cut(polygon([(-57,-42),(-43,-15),(-13,-11),(-35,10),(-29,42),(-57,27),(-84,42),(-79,10),(-102,-11),(-71,-15)]),in: &c)
        case 15:
            rim(139,in: &c,width: 34);rim(49,in: &c,width: 24,color: paper)
            for a in [0.0,72,144,216,288] {var s=c;s.rotate(by: .degrees(a));line([(0,-61),(0,-116)],in: &s,width: 20)}
        case 16:
            curve([(-114,132),(99,92),(-116,-68),(70,-124)],in: &c,width: 49)
            for (x,y) in [(-112.0,-78.0),(94,64)] {silhouette(leaf(105,51).offsetBy(dx: x,dy: y),in: &c)}
            cut(disc(67,-119,14),in: &c)
        default: assertionFailure("Unregistered transport form")
        }
    }

    private func keepsake(_ form: Int, in c: inout GraphicsContext, t: Double) {
        switch form {
        case 1:
            c.stroke(block(-78,-133,156,190,75),with: surface,style: StrokeStyle(lineWidth: 31))
            silhouette(block(-117,-22,234,163,27),in: &c);dark(disc(0,37,24),in: &c);dark(block(-12,36,24,54,5),in: &c)
        case 2:
            sweep(123,-150,-30,in: &c,width: 18)
            silhouette(ellipse(-106,-50,212,192),in: &c);cut(ellipse(-77,-22,154,134),in: &c)
            dark(polygon([(0,8),(22,-5),(48,10),(44,43),(0,94),(-44,43),(-48,10),(-22,-5)]),in: &c)
        case 3:
            rim(108,in: &c,width: 42);silhouette(polygon([(-47,-93),(-70,-141),(0,-159),(70,-141),(47,-93)]),in: &c)
            cut(polygon([(-41,-127),(0,-145),(41,-127),(0,-107)]),in: &c)
        case 4:
            c.stroke(ellipse(-139,-86,278,172),with: surface,style: StrokeStyle(lineWidth: 38))
            for a in [25.0,75,125,175,225,275,325] {var bead=c;bead.rotate(by: .degrees(a));cut(disc(106,0,11),in: &bead)}
            silhouette(block(-31,-109,62,52,13),in: &c)
        case 5:
            var p=Path();p.move(to: CGPoint(x: -137,y: -126));p.addCurve(to: CGPoint(x: 0,y: 95),control1: CGPoint(x: -117,y: 26),control2: CGPoint(x: -57,y: 73));p.addCurve(to: CGPoint(x: 137,y: -126),control1: CGPoint(x: 57,y: 73),control2: CGPoint(x: 117,y: 26));c.stroke(p,with: surface,style: StrokeStyle(lineWidth: 28,lineCap: .round))
            silhouette(polygon([(0,66),(45,107),(0,149),(-45,107)]),in: &c);cut(disc(0,107,14),in: &c)
        case 6:
            c.rotate(by: .degrees(-19));silhouette(polygon([(-88,-140),(54,-140),(82,-40),(-18,38),(71,145),(-24,116),(-105,138),(-118,36),(-12,-45)]),in: &c)
            curve([(-45,-111),(99,-14),(-121,-1),(20,106)],in: &c,width: 11,color: paper)
        case 7: // Bow: the Hindi aliases refer to archery, not a ribbon bow.
            curve([(-73,-139),(132,-105),(132,105),(-73,139)],in: &c,width: 33)
            line([(-73,-139),(-34,0),(-73,139)],in: &c,width: 13,color: paper)
            line([(-143,0),(125,0)],in: &c,width: 25)
            silhouette(polygon([(97,-35),(149,0),(97,35)]),in: &c)
            line([(-133,-25),(-107,0),(-133,25)],in: &c,width: 13,color: paper)
        case 8:
            c.rotate(by: .degrees(-23));c.stroke(ellipse(-131,-77,172,154),with: surface,style: StrokeStyle(lineWidth: 33))
            c.stroke(ellipse(-41,-77,172,154),with: surface,style: StrokeStyle(lineWidth: 33))
            line([(-85,21),(78,-21)],in: &c,width: 15,color: paper)
        case 9:
            for side in [-1.0,1.0] {var blade=c;blade.scaleBy(x: side,y: 1);silhouette(polygon([(0,10),(67,-145),(84,-108),(26,28)]),in: &blade);c.stroke(ellipse(side*61-38,53,76,86),with: surface,style: StrokeStyle(lineWidth: 24))}
            cut(disc(0,27,13),in: &c)
        case 10:
            c.rotate(by: .degrees(29));silhouette(block(-30,-138,60,239,11),in: &c);silhouette(polygon([(-30,98),(30,98),(0,152)]),in: &c)
            cut(block(-18,-119,36,27,4),in: &c);line([(-8,-71),(-8,69)],in: &c,width: 8,color: paper)
        case 11:
            silhouette(polygon([(-98,-42),(-57,-81),(-57,-115),(57,-115),(57,-81),(98,-42),(107,131),(-107,131)]),in: &c)
            cut(block(-65,-145,130,42,9),in: &c);dark(block(-64,-10,128,98,13),in: &c)
            cut(leaf(58,30).offsetBy(dx: 0,dy: 34),in: &c)
        case 12:
            silhouette(block(-103,-110,206,221,12),in: &c)
            for (x,y) in [(-103.0,-112.0),(103,111)] {silhouette(ellipse(x-32,y-35,64,70),in: &c);cut(ellipse(x-13,y-22,26,44),in: &c)}
            for y in [-60.0,-8,44] {line([(-62,y),(65,y)],in: &c,width: 10,color: paper)}
        case 13:
            silhouette(block(-111,-139,222,278,14),in: &c);cut(block(-102,-124,31,248,5),in: &c)
            line([(-54,-80),(73,-80)],in: &c,width: 12,color: paper);line([(-54,-39),(39,-39)],in: &c,width: 10,color: paper)
            silhouette(block(51,17,76,63,8),in: &c);dark(disc(87,50,10),in: &c)
        case 14:
            silhouette(block(-125,-147,250,294,5),in: &c)
            for i in 0..<7 {let y = -128.0+Double(i)*42;dark(disc(-125,y,10),in: &c);dark(disc(125,y,10),in: &c)}
            dark(block(-94,-111,188,219,8),in: &c);cut(leaf(133,75),in: &c)
        case 15:
            silhouette(block(-54,-136,108,63,27),in: &c);silhouette(block(-26,-86,52,121,12),in: &c)
            silhouette(block(-111,26,222,77,18),in: &c);line([(-129,139),(129,139)],in: &c,width: 18,color: paper)
        case 16:
            silhouette(polygon([(-68,-143),(0,-74),(68,-143),(102,-119),(28,-38),(-28,-38),(-102,-119)]),in: &c)
            silhouette(disc(0,44,95),in: &c);cut(disc(0,44,65),in: &c)
            dark(polygon([(0,0),(15,29),(48,34),(23,56),(29,89),(0,73),(-29,89),(-23,56),(-48,34),(-15,29)]),in: &c)
        default: assertionFailure("Unregistered keepsake form")
        }
    }

    private func interior(_ form: Int, in c: inout GraphicsContext, t: Double) {
        switch form {
        case 1:
            silhouette(block(-79,-140,158,176,28),in: &c);silhouette(block(-115,20,230,47,12),in: &c)
            line([(-87,67),(-100,143)],in: &c,width: 22);line([(87,67),(100,143)],in: &c,width: 22)
            line([(-56,-102),(56,-102)],in: &c,width: 11,color: paper)
        case 2:
            silhouette(ellipse(-147,-87,294,77),in: &c);silhouette(block(-132,-49,264,42,6),in: &c)
            for x in [-110.0,110] {line([(x,-7),(x,137)],in: &c,width: 29)}
            line([(-107,-63),(107,-63)],in: &c,width: 10,color: paper)
        case 3:
            silhouette(block(-145,-36,290,145,25),in: &c);silhouette(block(-145,-113,290,101,15),in: &c)
            for x in [-67.0,67] {cut(block(x-48,-94,96,49,16),in: &c)}
            line([(-121,99),(-121,140)],in: &c,width: 22);line([(121,99),(121,140)],in: &c,width: 22)
        case 4:
            var p=Path();p.move(to: CGPoint(x: -139,y: -100));p.addQuadCurve(to: CGPoint(x: 139,y: -100),control: CGPoint(x: 0,y: -66));p.addQuadCurve(to: CGPoint(x: 139,y: 100),control: CGPoint(x: 108,y: 0));p.addQuadCurve(to: CGPoint(x: -139,y: 100),control: CGPoint(x: 0,y: 68));p.addQuadCurve(to: CGPoint(x: -139,y: -100),control: CGPoint(x: -108,y: 0));silhouette(p,in: &c)
            curve([(-91,-55),(-61,-33),(55,-44),(90,-61)],in: &c,width: 11,color: paper)
        case 5:
            silhouette(block(-128,-141,256,282,12),in: &c)
            for x in [-84.0,-28,28,84] {line([(x,-124),(x,126)],in: &c,width: 10,color: paper)}
            for y in [-81.0,-15,51,113] {line([(-114,y),(113,y)],in: &c,width: 10,color: paper)}
            silhouette(block(16,-141,112,58,7),in: &c)
        case 6:
            for side in [-1.0,1.0] {var curtain=c;curtain.scaleBy(x: side,y: 1);silhouette(polygon([(18,-140),(137,-140),(137,139),(65,139),(108,24),(18,-82)]),in: &curtain);curve([(64,-116),(92,-30),(115,18),(88,91)],in: &curtain,width: 11,color: paper)}
            line([(-150,-148),(150,-148)],in: &c,width: 14)
        case 7:
            silhouette(block(-110,-108,220,169,34),in: &c)
            for x in [-124.0,124] {silhouette(block(x-25,-16,50,113,22),in: &c)}
            silhouette(block(-134,41,268,68,17),in: &c);line([(-48,-82),(-48,28)],in: &c,width: 9,color: paper)
            line([(48,-82),(48,28)],in: &c,width: 9,color: paper)
        case 8:
            silhouette(polygon([(-130,-15),(-75,-143),(75,-143),(130,-15)]),in: &c)
            line([(0,-12),(0,133)],in: &c,width: 24);line([(-80,139),(80,139)],in: &c,width: 22)
            line([(-91,-43),(91,-43)],in: &c,width: 13,color: paper)
        case 9:
            line([(0,-147),(0,-22)],in: &c,width: 22)
            for side in [-1.0,1.0] {var arm=c;arm.scaleBy(x: side,y: 1);curve([(0,-25),(67,110),(139,90),(120,-27)],in: &arm,width: 24);silhouette(polygon([(91,-29),(101,-84),(138,-84),(150,-29)]),in: &arm)}
            silhouette(polygon([(-24,67),(0,35),(24,67),(0,121)]),in: &c)
        case 10:
            silhouette(block(-131,-85,215,194,39),in: &c)
            c.stroke(ellipse(48,-68,104,115),with: surface,style: StrokeStyle(lineWidth: 26))
            cut(ellipse(-103,-95,164,32),in: &c);line([(-127,135),(114,135)],in: &c,width: 16,color: paper)
        case 11:
            silhouette(ellipse(-92,-36,191,172),in: &c)
            silhouette(polygon([(-70,21),(-146,-57),(-126,-72),(-39,-12)]),in: &c)
            c.stroke(ellipse(48,-40,102,122),with: surface,style: StrokeStyle(lineWidth: 24))
            silhouette(block(-73,-58,147,36,13),in: &c);silhouette(disc(0,-77,22),in: &c)
            cut(ellipse(-40,22,79,55),in: &c)
        case 12:
            silhouette(disc(0,0,143),in: &c);dark(disc(0,0,106),in: &c);rim(74,in: &c,width: 12,color: paper)
        case 13:
            c.rotate(by: .degrees(-29));silhouette(ellipse(-60,-143,120,151),in: &c);silhouette(block(-16,-11,32,154,16),in: &c)
            cut(ellipse(-35,-118,70,91),in: &c)
        case 14:
            c.rotate(by: .degrees(23));silhouette(block(-37,-99,74,83,17),in: &c);silhouette(block(-15,-26,30,168,15),in: &c)
            for x in [-29.0,0,29] {line([(x,-141),(x,-80)],in: &c,width: 15)}
            line([(0,42),(0,109)],in: &c,width: 7,color: paper)
        case 15:
            var p=Path();p.move(to: CGPoint(x: -144,y: -29));p.addQuadCurve(to: CGPoint(x: 144,y: -29),control: CGPoint(x: 0,y: 191));p.closeSubpath();silhouette(p,in: &c)
            cut(ellipse(-143,-55,286,55),in: &c);silhouette(block(-73,111,146,26,10),in: &c)
        case 16:
            silhouette(polygon([(-63,-133),(63,-133),(39,-45),(108,39),(89,117),(55,140),(-55,140),(-89,117),(-108,39),(-39,-45)]),in: &c)
            curve([(-29,-75),(70,3),(-68,25),(18,103)],in: &c,width: 13,color: paper)
        default: assertionFailure("Unregistered interior form")
        }
    }

    private func instrument(_ form: Int, in c: inout GraphicsContext, t: Double) {
        switch form {
        case 1:
            silhouette(block(-143,-99,286,216,16),in: &c);cut(block(-126,-78,252,176,6),in: &c)
            for i in 1..<7 {let x = -126.0+Double(i)*36;line([(x,-73),(x,92)],in: &c,width: 5,color: ink)}
            for i in [1,2,4,5,6] {dark(block(-139+Double(i)*36,-77,26,103,3),in: &c)}
        case 2:
            c.rotate(by: .degrees(24));silhouette(ellipse(-69,-6,138,151),in: &c);silhouette(ellipse(-51,-75,102,120),in: &c)
            silhouette(block(-13,-147,26,146,7),in: &c);dark(disc(-70,11,27),in: &c);dark(disc(70,11,27),in: &c)
            line([(0,-121),(0,103)],in: &c,width: 6,color: paper);line([(93,-124),(93,139)],in: &c,width: 10,color: paper)
        case 3:
            silhouette(ellipse(-90,-1,180,144),in: &c);silhouette(ellipse(-70,-71,140,139),in: &c)
            silhouette(block(-16,-146,32,128,7),in: &c)
            for side in [-1.0,1.0] {dark(disc(side*89,5,27),in: &c);curve([(side*39,-13),(side*60,17),(side*23,34),(side*42,72)],in: &c,width: 10,color: paper)}
            line([(0,113),(0,155)],in: &c,width: 10)
        case 4:
            silhouette(block(-122,-38,201,86,25),in: &c);silhouette(polygon([(47,-23),(147,-81),(147,96),(47,33)]),in: &c)
            c.stroke(block(-124,8,173,78,27),with: surface,style: StrokeStyle(lineWidth: 20))
            for x in [-74.0,-24,25] {line([(x,-66),(x,-30)],in: &c,width: 15,color: paper)}
            cut(ellipse(117,-57,32,123),in: &c)
        case 5:
            curve([(29,-120),(107,-42),(85,143),(-35,95)],in: &c,width: 56)
            silhouette(polygon([(-71,4),(-112,100),(-29,118),(11,24)]),in: &c)
            line([(39,-120),(4,-147)],in: &c,width: 21,color: paper)
            for y in [-59.0,-10,39] {cut(disc(66,y,10),in: &c)}
        case 6:
            silhouette(block(-140,-81,280,174,10),in: &c);cut(ellipse(-139,-111,278,61),in: &c)
            for x in [-107.0,-35,35,107] {line([(x,-36),(x,79)],in: &c,width: 12,color: paper)}
            line([(-99,-127),(89,-99)],in: &c,width: 11)
        case 7:
            c.rotate(by: .degrees(-34));silhouette(block(-23,-149,46,298,19),in: &c)
            for y in [-93.0,-42,9,60,111] {cut(disc(0,y,8),in: &c)}
            silhouette(block(-40,-122,80,33,12),in: &c)
        case 8:
            silhouette(polygon([(-119,-142),(122,-94),(93,135),(-17,135),(-89,22)]),in: &c)
            dark(polygon([(-80,-103),(86,-67),(65,97),(-3,97),(-52,6)]),in: &c)
            for i in 0..<5 {let x = -43.0+Double(i)*24;line([(x,-75+Double(i)*6),(x,87)],in: &c,width: 7,color: paper)}
        case 9:
            c.rotate(by: .degrees(24));silhouette(block(-67,-142,134,177,64),in: &c)
            for y in [-106.0,-65,-24] {line([(-37,y),(37,y)],in: &c,width: 9,color: paper)}
            line([(0,30),(0,145)],in: &c,width: 26);cut(block(-20,51,40,40,7),in: &c)
        case 10:
            sweep(124,-181,1,in: &c,width: 34)
            for side in [-1.0,1.0] {silhouette(block(side*115-30,-14,60,127,28),in: &c);cut(block(side*115-10,12,20,71,10),in: &c)}
            line([(-70,-110),(70,-110)],in: &c,width: 10,color: paper)
        case 11:
            silhouette(block(-106,-146,212,292,18),in: &c)
            dark(disc(0,-72,39),in: &c);dark(disc(0,54,71),in: &c);cut(disc(0,54,27),in: &c)
        case 12:
            silhouette(block(-147,-81,294,219,25),in: &c);line([(62,-87),(113,-142)],in: &c,width: 13)
            dark(disc(-67,29,57),in: &c)
            for x in [20.0,53,86,119] {line([(x,-18),(x,70)],in: &c,width: 10,color: paper)}
            cut(disc(104,102,11),in: &c)
        case 13:
            silhouette(block(-145,-100,290,201,23),in: &c)
            dark(block(-124,-69,248,90,15),in: &c)
            for x in [-76.0,76] {cut(disc(x,-23,32),in: &c);dark(disc(x,-23,12),in: &c)}
            cut(polygon([(-66,86),(-45,37),(45,37),(66,86)]),in: &c)
        case 14:
            for (i,h) in [107.0,185,271,197,122].enumerated() {let x = -116.0+Double(i)*58;silhouette(block(x-19,135-h,38,h,13),in: &c);cut(block(x-12,87-h,24,11,5),in: &c)}
        case 15:
            silhouette(polygon([(-121,137),(-54,-141),(54,-141),(121,137)]),in: &c)
            dark(polygon([(-82,99),(-35,-101),(35,-101),(82,99)]),in: &c)
            line([(0,84),(68,-56)],in: &c,width: 14,color: paper);cut(block(43,-67,50,29,6),in: &c)
        case 16:
            silhouette(polygon([(-145,137),(-145,-13),(-87,-139),(87,-139),(145,-13),(145,137)]),in: &c)
            dark(block(-101,-78,202,181,10),in: &c)
            for x in [-60.0,0,60] {cut(block(x-17,18,34,69,15),in: &c);cut(disc(x,-7,17),in: &c)}
            line([(-128,119),(128,119)],in: &c,width: 9,color: paper)
        default: assertionFailure("Unregistered instrument form")
        }
    }

    private func relationship(_ form: Int, in c: inout GraphicsContext, t: Double) {
        switch form {
        case 1: // Resilience: a bent stem returning upright.
            curve([(-103,111),(134,159),(-129,-38),(44,-128)],in: &c,width: 44)
            silhouette(leaf(112,61).offsetBy(dx: 74,dy: -65),in: &c);line([(-134,132),(95,132)],in: &c,width: 12,color: paper)
        case 2:
            // Ascending folds carry ambition without a dashboard chart.
            for i in 0..<3 {
                let x = -124.0+Double(i)*83, y = 61.0-Double(i)*76
                silhouette(contour((x,132), [(x-15,63,x+1,y-38,x+53,y-37),(x+82,y-26,x+77,y-5,x+57,y+3),(x+28,y+15,x+31,67,x+43,132),(x+25,140,x+12,141,x,132)]), in: &c)
                curve([(x+15,93),(x+3,y+3),(x+21,y-23),(x+47,y-19)], in: &c, width: 4, color: paper)
            }
        case 3:
            silhouette(contour((-122,134), [(-118,41,-89,-60,-72,-86),(-53,-49,-47,9,-38,34),(-26,-33,-22,-101,0,-142),(22,-101,26,-33,38,34),(47,9,53,-49,72,-86),(89,-60,118,41,122,134),(-41,147,41,147,-122,134)]), in: &c)
            cut(contour((-69,108), [(-49,66,-28,63,0,49),(28,63,49,66,69,108),(21,120,-21,120,-69,108)]), in: &c)
        case 4:
            // A protective inward fold, with no cartoon face.
            silhouette(contour((-135,38), [(-156,-54,-76,-145,14,-127),(113,-105,145,-36,127,44),(109,122,-21,158,-82,114),(-103,94,-120,71,-135,38)]), in: &c)
            dark(contour((-99,17), [(-98,-54,-38,-88,27,-71),(69,-65,86,-35,86,-7),(57,-36,14,-40,-20,-11),(-52,15,-66,54,-64,88),(-91,66,-102,45,-99,17)]), in: &c)
            curve([(96,24),(95,69),(34,103),(-12,97)], in: &c, width: 5, color: paper)
        case 5:
            // Unequal vessels lean toward the same warm centre.
            for (x,y,w,h,a) in [(-68.0,19.0,119.0,201.0,-18.0),(65,-15,152,275,18)] {
                var vessel=c;vessel.translateBy(x: x,y: y);vessel.rotate(by: .degrees(a))
                silhouette(ellipse(-w/2,-h/2,w,h).subtracting(ellipse(-w*0.27,-h*0.29,w*0.54,h*0.58)), in: &vessel)
            }
            cut(disc(0,8,14), in: &c)
        case 6:
            for side in [-1.0,1.0] {
                var clasp=c;clasp.scaleBy(x: side,y: 1)
                silhouette(contour((0,-134), [(-83,-142,-146,-50,-119,47),(-106,101,-72,129,-22,139),(-13,110,-20,71,-18,47),(-60,40,-82,0,-69,-36),(-56,-81,-26,-81,0,-89),(-7,-107,-5,-121,0,-134)]), in: &clasp)
            }
            cut(leaf(100,50).offsetBy(dx: 0,dy: 26), in: &c)
        case 7:
            sweep(132,-143,151,in: &c,width: 19)
            curve([(-56,97),(-20,32),(5,-26),(46,-85)], in: &c, width: 9)
            for (x,y,a) in [(-31.0,59.0,-43.0),(13,19,41),(-2,-16,-43),(47,-57,41)] {
                var leafLayer=c;leafLayer.translateBy(x: x,y: y);leafLayer.rotate(by: .degrees(a));silhouette(leaf(82,32), in: &leafLayer)
            }
        case 8:
            for (x,y,a) in [(-75.0,-59.0,-27.0),(66,-80,38),(-45,82,17),(97,62,-24)] {var shard=c;shard.translateBy(x: x,y: y);shard.rotate(by: .degrees(a));silhouette(polygon([(-52,-43),(44,-67),(58,41),(-24,63)]),in: &shard)}
            line([(-75,-72),(71,72)],in: &c,width: 13,color: paper)
        case 9:
            sweep(122,18,343,in: &c,width: 39);silhouette(polygon([(-31,-14),(31,-14),(0,113)]),in: &c)
            cut(ellipse(-53,-68,106,23),in: &c)
        case 10:
            silhouette(contour((-135,-22), [(-94,-58,-43,-91,0,-53),(43,-91,94,-58,135,-22),(138,65,87,127,0,141),(-87,127,-138,65,-135,-22)]), in: &c)
            dark(contour((-108,-7), [(-72,24,-29,43,0,77),(29,43,72,24,108,-7),(98,53,59,95,0,110),(-59,95,-98,53,-108,-7)]), in: &c)
            cut(disc(0,-68,27), in: &c)
        case 11:
            for side in [-1.0,1.0] {var link=c;link.translateBy(x: side*54,y: 0);sweep(81,side < 0 ? 70 : -110,side < 0 ? 310 : 130,in: &link,width: 37)}
            cut(leaf(138,81),in: &c)
        case 12:
            silhouette(ellipse(-111,-115,222,235),in: &c)
            cut(disc(71,-109,54),in: &c);dark(disc(66,-116,39),in: &c)
            silhouette(leaf(90,50).offsetBy(dx: 0,dy: -122),in: &c)
            curve([(-58,-32),(-81,14),(-42,66),(-5,80)],in: &c,width: 13,color: paper)
        case 13:
            for r in [138.0,96,54] {rim(r,in: &c,width: 28)}
            c.rotate(by: .degrees(t*12));line([(0,-129),(0,-69)],in: &c,width: 14,color: paper);cut(disc(0,0,18),in: &c)
        case 14:
            // A shared shelter with a continuous arch and two equal occupants.
            var arch=Path();arch.move(to: CGPoint(x: -126,y: 135));arch.addLine(to: CGPoint(x: -126,y: -3));arch.addCurve(to: CGPoint(x: 126,y: -3),control1: CGPoint(x: -126,y: -174),control2: CGPoint(x: 126,y: -174));arch.addLine(to: CGPoint(x: 126,y: 135));silhouette(arch.strokedPath(StrokeStyle(lineWidth: 26,lineCap: .round)), in: &c)
            person(-43,45,height: 160,in: &c);person(43,45,height: 160,in: &c)
            curve([(-36,69),(-13,90),(13,90),(36,69)], in: &c, width: 8, color: paper)
        case 15:
            sweep(115,-159,101,in: &c,width: 23)
            silhouette(contour((-59,128), [(-46,53,-24,-9,10,-62),(36,-51,55,-24,63,5),(80,-2,110,6,145,25),(126,39,96,50,67,48),(62,93,33,126,-4,139),(-21,141,-40,135,-59,128)]), in: &c)
            curve([(-12,72),(15,44),(33,31),(63,30)], in: &c, width: 5, color: paper)
        case 16:
            for side in [-1.0,1.0] {var link=c;link.translateBy(x: side*(73-12*t),y: side*22);rim(77,in: &link,width: 34)}
            cut(disc(0,0,20),in: &c)
        default: assertionFailure("Unregistered relationship form")
        }
    }

    private func formal(_ form: Int, in c: inout GraphicsContext, t: Double) {
        switch form {
        case 1: // Crescent Weave
            for side in [-1.0,1.0] {var arc=c;arc.translateBy(x: side*38,y: 0);sweep(106,side < 0 ? 75 : -105,side < 0 ? 285 : 105,in: &arc,width: 38)}
            cut(disc(0,0,21),in: &c)
        case 2: // Eclipse Gate
            silhouette(disc(0,0,144),in: &c);dark(block(-57,-155,114,311,54),in: &c)
            cut(block(-12,-108,24,216,12),in: &c)
        case 3: // Folded Halo
            rim(129,in: &c,width: 37);silhouette(polygon([(-93,-96),(96,-96),(19,125),(-28,81)]),in: &c)
            line([(-53,-62),(15,74)],in: &c,width: 13,color: paper)
        case 4: // Loop Knot
            c.rotate(by: .degrees(-27));c.stroke(ellipse(-136,-71,272,142),with: surface,style: StrokeStyle(lineWidth: 37))
            c.stroke(ellipse(-71,-136,142,272),with: surface,style: StrokeStyle(lineWidth: 37))
            line([(-53,0),(53,0)],in: &c,width: 13,color: paper)
        case 5: // Lantern Fold
            silhouette(polygon([(0,-149),(110,-71),(110,73),(0,149),(-110,73),(-110,-71)]),in: &c)
            dark(polygon([(0,-114),(54,-48),(54,54),(0,115),(-54,54),(-54,-48)]),in: &c)
            line([(0,-80),(0,80)],in: &c,width: 14,color: paper)
        case 6: // Rosette Crown
            for i in 0..<7 {var petal=c;petal.rotate(by: .degrees(Double(i)*360/7));petal.translateBy(x: 0,y: -81);silhouette(polygon([(0,-70),(44,-11),(25,70),(-25,70),(-44,-11)]),in: &petal)}
            cut(disc(0,0,49),in: &c);dark(disc(0,0,22),in: &c)
        case 7: // Split Disc
            for side in [-1.0,1.0] {var half=c;half.translateBy(x: side*(8+11*t),y: side*14);half.clip(to: Path(CGRect(x: side<0 ? -180 : 0,y: -180,width: 180,height: 360)));silhouette(disc(0,0,137),in: &half);dark(disc(0,0,63),in: &half)}
            cut(block(-8,-97,16,194,8),in: &c)
        case 8: // Offset Arches
            for (i,x) in [-53.0,39].enumerated() {var arch=c;arch.translateBy(x: x,y: Double(i)*46-23);sweep(81,-181,1,in: &arch,width: 32);line([(-81,0),(-81,78)],in: &arch,width: 32);line([(81,0),(81,78)],in: &arch,width: 32)}
        case 9: // Woven Bands
            for y in [-83.0,0,83] {curve([(-140,y),(-34,y-71),(34,y+71),(140,y)],in: &c,width: 30)}
            for x in [-74.0,74] {curve([(x,-132),(x+72,-46),(x-72,46),(x,132)],in: &c,width: 14,color: paper)}
        case 10: // Cantilever
            silhouette(block(-127,83,91,58,7),in: &c);silhouette(block(-105,-121,60,208,7),in: &c)
            silhouette(polygon([(-48,-108),(141,-59),(141,-7),(-48,-54)]),in: &c)
            cut(disc(84,-43,14),in: &c)
        case 11: // Crown Fold
            silhouette(polygon([(-142,-86),(-65,-22),(0,-140),(65,-22),(142,-86),(100,137),(-100,137)]),in: &c)
            dark(polygon([(-85,37),(0,1),(85,37),(63,99),(-63,99)]),in: &c);line([(-91,116),(91,116)],in: &c,width: 9,color: paper)
        case 12: // Tessellation
            for y in [-71.0,71] {for x in [-71.0,71] {var tile=c;tile.translateBy(x: x,y: y);silhouette(polygon([(0,-63),(63,0),(0,63),(-63,0)]),in: &tile);dark(polygon([(0,-25),(25,0),(0,25),(-25,0)]),in: &tile)}}
        case 13: // Cut Paper
            silhouette(block(-134,-133,268,266,8),in: &c)
            for i in 0..<4 {var slit=c;slit.rotate(by: .degrees(Double(i)*45));dark(block(-14,-112,28,224,14),in: &slit)}
            cut(disc(0,0,28),in: &c)
        case 14: // Bloom Fan
            for i in 0..<7 {var fold=c;fold.translateBy(x: 0,y: 87);fold.rotate(by: .degrees(-78+Double(i)*26));silhouette(leaf(207,49).offsetBy(dx: 0,dy: -96),in: &fold)}
            cut(disc(0,96,20),in: &c)
        case 15: // Stone Stack
            for (x,y,w,h,a) in [(-12.0,96.0,265.0,61.0,-4.0),(21,24,231,64,8),(-23,-49,190,63,-11),(10,-115,141,53,5)] {var stone=c;stone.translateBy(x: x,y: y);stone.rotate(by: .degrees(a));silhouette(ellipse(-w/2,-h/2,w,h),in: &stone)}
        case 16: // Sail Fold
            silhouette(polygon([(-130,138),(-15,-149),(-15,108)]),in: &c)
            silhouette(polygon([(10,-141),(140,100),(10,135)]),in: &c)
            line([(13,-64),(93,89)],in: &c,width: 12,color: paper)
        case 17: // Mobius: a loop with a continuous twisted interior band.
            c.rotate(by: .degrees(-18))
            var loop=Path();loop.move(to: CGPoint(x: -126,y: 0))
            loop.addCurve(to: CGPoint(x: 126,y: 0),control1: CGPoint(x: -126,y: -118),control2: CGPoint(x: 126,y: -118))
            loop.addCurve(to: CGPoint(x: -126,y: 0),control1: CGPoint(x: 126,y: 118),control2: CGPoint(x: -126,y: 118))
            c.stroke(loop,with: surface,style: StrokeStyle(lineWidth: 40))
            curve([(-103,48),(-28,-64),(28,64),(103,-48)],in: &c,width: 35)
            line([(-21,14),(21,-14)],in: &c,width: 12,color: paper)
        case 18: // Double Spiral
            for side in [-1.0,1.0] {var spiral=c;spiral.translateBy(x: side*58,y: side*42);spiral.rotate(by: .degrees(side<0 ? 180 : 0));sweep(75,0,290,in: &spiral,width: 31);sweep(34,70,315,in: &spiral,width: 23)}
        case 19: // Lens Stack
            for (y,w,h) in [(-88.0,194.0,83.0),(0,284,112),(101,176,76)] {silhouette(ellipse(-w/2,y-h/2,w,h),in: &c);cut(ellipse(-w*0.28,y-h*0.2,w*0.56,h*0.4),in: &c)}
        case 20: // Origami
            silhouette(polygon([(-145,33),(-65,-136),(0,-45),(118,-145),(86,14),(145,105),(13,74),(-76,142)]),in: &c)
            line([(-109,24),(2,20),(86,-97)],in: &c,width: 13,color: paper)
            line([(1,22),(-52,110)],in: &c,width: 11,color: paper)
        case 21: // Orbital Gate
            c.stroke(ellipse(-138,-72,276,144),with: surface,style: StrokeStyle(lineWidth: 34))
            silhouette(block(-56,-139,112,278,55),in: &c);dark(block(-23,-99,46,198,23),in: &c)
        case 22: // Ripple Vessel
            silhouette(polygon([(-145,-109),(145,-109),(100,130),(-100,130)]),in: &c)
            for y in [-49.0,15,79] {curve([(-94,y),(-35,y-40),(32,y+42),(95,y)],in: &c,width: 14,color: paper)}
        case 23: // Petal Wheel
            rayWheel(8,radius: 93,length: 119,breadth: 41,in: &c,t: t)
            dark(disc(0,0,64),in: &c);rim(33,in: &c,width: 15,color: paper)
        case 24: // Ribbon Spool
            silhouette(block(-123,-122,246,51,17),in: &c);silhouette(block(-123,71,246,51,17),in: &c)
            silhouette(block(-84,-83,168,166,15),in: &c)
            for y in [-47.0,-5,37] {line([(-75,y),(74,y)],in: &c,width: 9,color: paper)}
            silhouette(polygon([(66,71),(148,113),(141,43),(91,-11)]),in: &c)
        case 25: // Prism Stack
            for (i,y) in [-91.0,0,91].enumerated() {var prism=c;prism.translateBy(x: Double(i-1)*14,y: y);silhouette(polygon([(-123,0),(0,-48),(123,0),(0,48)]),in: &prism);line([(-90,0),(0,31),(90,0)],in: &prism,width: 10,color: paper)}
        case 26: // Diamond Weave
            for side in [-1.0,1.0] {var weave=c;weave.translateBy(x: side*40,y: 0);c.stroke(polygon([(side*40,-138),(side*40+94,0),(side*40,138),(side*40-94,0)]),with: surface,style: StrokeStyle(lineWidth: 29,lineJoin: .round))}
            line([(-58,0),(58,0)],in: &c,width: 13,color: paper)
        case 27: // Sine Sculpture
            for i in 0..<3 {let y = -80.0+Double(i)*80;curve([(-141,y),(-35,y-126),(35,y+126),(141,y)],in: &c,width: 37)}
            cut(disc(0,0,14),in: &c)
        case 28: // Arched Fold
            silhouette(block(-130,-139,260,278,124),in: &c);dark(block(-77,-87,154,227,75),in: &c)
            silhouette(polygon([(-77,77),(77,-69),(77,12),(-77,139)]),in: &c);line([(-49,102),(51,13)],in: &c,width: 11,color: paper)
        case 29: // Nested Vessels
            for (y,w,h) in [(-102.0,275.0,82.0),(1,217,79),(101,139,68)] {var vessel=Path();vessel.move(to: CGPoint(x: -w/2,y: y-h/2));vessel.addQuadCurve(to: CGPoint(x: w/2,y: y-h/2),control: CGPoint(x: 0,y: y+h));vessel.closeSubpath();silhouette(vessel,in: &c);line([(-w*0.33,y-h*0.25),(w*0.33,y-h*0.25)],in: &c,width: 11,color: paper)}
        case 30: // Sunburst Fold
            rayWheel(10,radius: 93,length: 117,breadth: 29,in: &c,t: t)
            silhouette(polygon([(-75,-75),(75,-75),(75,75),(-75,75)]),in: &c);dark(polygon([(0,-64),(64,0),(0,64),(-64,0)]),in: &c);cut(disc(0,0,22),in: &c)
        case 31: // Angular Wave
            for y in [-86.0,0,86] {line([(-139,y+39),(-70,y-39),(0,y+39),(70,y-39),(139,y+39)],in: &c,width: 30)}
            cut(disc(0,0,13),in: &c)
        case 32: // Thread Orbit
            rim(129,in: &c,width: 24);curve([(-128,-30),(-22,-151),(13,147),(128,30)],in: &c,width: 35)
            curve([(-104,80),(-14,-149),(15,138),(104,-80)],in: &c,width: 13,color: paper);silhouette(disc(0,0,28),in: &c)
        default: assertionFailure("Unregistered formal sculpture")
        }
    }
}
