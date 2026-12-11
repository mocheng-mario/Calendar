import SwiftUI

struct CalendarHandDrawnArtwork {
    enum Subject: String, Decodable {
        case newYearsDay, springFestival, springFestivalEve, lanternFestival, qingmingFestival
        case laborDay, dragonBoatFestival, midAutumnFestival, nationalDay
        case minorCold, majorCold, startOfSpring, rainWater, awakeningOfInsects, springEquinox, qingming, grainRain
        case startOfSummer, grainFull, grainInEar, summerSolstice, minorHeat, majorHeat
        case startOfAutumn, endOfHeat, whiteDew, autumnEquinox, coldDew, frostDescent
        case startOfWinter, xiaoxue, majorSnow, winterSolstice
    }

    private typealias Point = (x: CGFloat, y: CGFloat)

    private struct Paint {
        let sky: Color
        let ink: Color
        let ground: Color
        let cloth: Color
        let accent: Color
        let light: Color

        init(_ colors: [Color]) {
            sky = colors[0]
            ink = colors[1]
            ground = colors[2]
            cloth = colors[3]
            accent = colors[4]
            light = colors[5]
        }
    }

    private let context: GraphicsContext
    private let paint: Paint
    private let progress: CGFloat
    private var skin: Color { Color(red: 0.96, green: 0.76, blue: 0.62) }
    private var red: Color { Color(red: 0.84, green: 0.25, blue: 0.22) }
    private var gold: Color { Color(red: 1, green: 0.73, blue: 0.35) }

    static func draw(_ subject: Subject, in context: GraphicsContext, size: CGSize, progress: CGFloat, colors: [Color]) {
        guard colors.count == 6, size.width > 0, size.height > 0 else { return }
        let paint = Paint(colors)
        let panel = Path(CGRect(origin: .zero, size: size))
        var drawing = context
        drawing.clip(to: panel)
        drawing.fill(panel, with: .color(paint.sky))
        let scale = min(size.width / 400, size.height / 300)
        drawing.translateBy(x: (size.width - 400 * scale) / 2, y: size.height - 300 * scale)
        drawing.scaleBy(x: scale, y: scale)
        let scene = Self(context: drawing, paint: paint, progress: progress)
        switch subject {
        case .newYearsDay: scene.newYearsDay()
        case .springFestival: scene.lionDance()
        case .springFestivalEve: scene.dumplingFolding()
        case .lanternFestival: scene.rabbitLantern()
        case .qingmingFestival: scene.chrysanthemums()
        case .laborDay: scene.bikeRepair()
        case .dragonBoatFestival: scene.dragonBoat()
        case .midAutumnFestival: scene.mooncakes()
        case .nationalDay: scene.parade()
        case .minorCold: scene.cyclist()
        case .majorCold: scene.stove()
        case .startOfSpring: scene.firstSprout()
        case .rainWater: scene.puddleJump()
        case .awakeningOfInsects: scene.ladybug()
        case .springEquinox: scene.balanceEgg()
        case .qingming: scene.kite()
        case .grainRain: scene.teaHarvest()
        case .startOfSummer: scene.openWindow()
        case .grainFull: scene.wheatEar()
        case .grainInEar: scene.grainBundle()
        case .summerSolstice: scene.watermelon()
        case .minorHeat: scene.tableFan()
        case .majorHeat: scene.icedDrink()
        case .startOfAutumn: scene.persimmon()
        case .endOfHeat: scene.lotusPod()
        case .whiteDew: scene.dewdrop()
        case .autumnEquinox: scene.chestnuts()
        case .coldDew: scene.scarfAtDoor()
        case .frostDescent: scene.frostedGlass()
        case .startOfWinter: scene.teaAtDoor()
        case .xiaoxue: scene.firstFlakes()
        case .majorSnow: scene.snowman()
        case .winterSolstice: scene.tangyuan()
        }
    }

    private func phase(_ from: CGFloat = 0.10, _ to: CGFloat = 0.81) -> CGFloat {
        let t = min(1, max(0, (progress - from) / (to - from)))
        return t * t * (3 - 2 * t)
    }

    private func at(_ x: CGFloat, _ y: CGFloat, scale: CGFloat = 1, facing: CGFloat = 1,
                    rotation: CGFloat = 0) -> Self {
        var local = context
        local.translateBy(x: x, y: y)
        local.rotate(by: .radians(Double(rotation)))
        local.scaleBy(x: scale * facing, y: scale)
        return Self(context: local, paint: paint, progress: progress)
    }

    private func point(_ pair: Point) -> CGPoint {
        CGPoint(x: pair.x, y: pair.y)
    }

    private func line(_ vertices: [Point], color: Color? = nil, width: CGFloat = 1.8) {
        guard let first = vertices.first else { return }
        let path = Path { path in
            path.move(to: point(first))
            for vertex in vertices.dropFirst() { path.addLine(to: point(vertex)) }
        }
        context.stroke(path, with: .color(color ?? paint.ink),
                       style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private func outline(_ path: Path, fill: Color, width: CGFloat) {
        context.fill(path, with: .color(fill))
        if width > 0 {
            context.stroke(path, with: .color(paint.ink),
                           style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
    }

    private func polygon(_ vertices: [Point], _ color: Color, width: CGFloat = 1.8) {
        guard let first = vertices.first else { return }
        let path = Path { path in
            path.move(to: point(first))
            for vertex in vertices.dropFirst() { path.addLine(to: point(vertex)) }
            path.closeSubpath()
        }
        outline(path, fill: color, width: width)
    }

    private func shape(_ color: Color, width: CGFloat = 1.8, _ draw: (inout Path) -> Void) {
        outline(Path(draw), fill: color, width: width)
    }

    private func curve(_ start: Point, _ control1: Point, _ control2: Point, _ end: Point,
                       color: Color? = nil, width: CGFloat = 1.8) {
        let path = Path { path in
            path.move(to: point(start))
            path.addCurve(to: point(end), control1: point(control1), control2: point(control2))
        }
        context.stroke(path, with: .color(color ?? paint.ink),
                       style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color,
                      radius: CGFloat = 0, width: CGFloat = 1.8) {
        let frame = CGRect(x: x, y: y, width: w, height: h)
        outline(Path(roundedRect: frame, cornerRadius: radius), fill: color, width: width)
    }

    private func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ color: Color,
                      width: CGFloat = 1.8) {
        let bounds = CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry)
        outline(Path(ellipseIn: bounds), fill: color, width: width)
    }

    private func limb(_ vertices: [Point], _ color: Color, width: CGFloat) {
        line(vertices, width: width + 3)
        line(vertices, color: color, width: width)
    }

    private func leaf(from a: Point, to b: Point, width w: CGFloat, color: Color) {
        let length = max(1, hypot(b.x - a.x, b.y - a.y))
        let x = (a.x + b.x) / 2
        let y = (a.y + b.y) / 2
        let dx = -(b.y - a.y) * w / length
        let dy = (b.x - a.x) * w / length
        shape(color, width: 1.2) { path in
            path.move(to: point(a))
            path.addQuadCurve(to: point(b), control: CGPoint(x: x + dx, y: y + dy))
            path.addQuadCurve(to: point(a), control: CGPoint(x: x - dx, y: y - dy))
            path.closeSubpath()
        }
        line([a, ((a.x + b.x * 2) / 3, (a.y + b.y * 2) / 3)], color: paint.ink.opacity(0.62), width: 0.85)
    }

    // Location is measured at the character's feet and the leading hand is posed for each shot.
    private func person(_ x: CGFloat, _ foot: CGFloat, scale: CGFloat = 1, facing: CGFloat = 1,
                        coat: Color, hand: Point = (26, -45), stride: CGFloat = 0, cap: Bool = false) {
        let d = at(x, foot, scale: scale, facing: facing)
        d.oval(0, 0, 18, 4, paint.ink.opacity(0.19), width: 0)
        d.limb([(-7, -31), (-10 - stride * 0.42, -16), (-11 - stride, -3)], paint.ink.opacity(0.76), width: 8)
        d.limb([(6, -31), (9 + stride * 0.30, -17), (8 + stride, -3)], paint.ink, width: 8)
        d.oval(-7 - stride, -3, 7, 3.4, paint.ink, width: 0)
        d.oval(12 + stride, -3, 7, 3.4, paint.ink, width: 0)
        d.limb([(-8, -57), (-17, -47), (-16, -35)], coat.opacity(0.72), width: 8)
        d.polygon([(-11, -62), (10, -62), (16, -32), (-15, -30)], coat)
        d.polygon([(-11, -56), (-4, -52), (-3, -31), (-14, -31)], paint.ink.opacity(0.20), width: 0)
        d.line([(-10, -33), (13, -35)], color: paint.light.opacity(0.55), width: 1)
        d.limb([(7, -56), ((11 + hand.x) / 2, (hand.y - 51) / 2 + 4), hand], coat, width: 9)
        d.oval(hand.x, hand.y, 4.5, 4, skin, width: 1.1)
        d.rect(-3, -69, 8, 10, skin, radius: 3, width: 1)
        d.oval(1, -75, 12, 14, skin)
        d.shape(paint.ink, width: 0) { path in
            path.move(to: CGPoint(x: -12, y: -70))
            path.addQuadCurve(to: CGPoint(x: 12, y: -82), control: CGPoint(x: -18, y: -98))
            path.addQuadCurve(to: CGPoint(x: -5, y: -78), control: CGPoint(x: 4, y: -79))
            path.addQuadCurve(to: CGPoint(x: -9, y: -68), control: CGPoint(x: -7, y: -75))
            path.closeSubpath()
        }
        d.oval(7, -75, 1.3, 1.7, paint.ink, width: 0)
        d.oval(11, -72, 2.3, 1.7, skin, width: 0)
        d.line([(6, -68), (10, -68.5)], width: 1)
        if cap {
            d.shape(coat) { path in
                path.move(to: CGPoint(x: -13, y: -81))
                path.addQuadCurve(to: CGPoint(x: 14, y: -81), control: CGPoint(x: -3, y: -106))
                path.closeSubpath()
            }
            d.rect(-14, -83, 29, 5, paint.accent, radius: 2, width: 1)
        }
    }

    private func sleeve(from arm: Point, to fingers: Point, color: Color, width: CGFloat = 23) {
        limb([arm, ((arm.x + fingers.x) / 2, (arm.y + fingers.y) / 2 + 2), fingers], color, width: width)
        oval(fingers.x, fingers.y, width * 0.34, width * 0.30, skin)
        line([(fingers.x - width * 0.14, fingers.y + 2), (fingers.x + width * 0.18, fingers.y + 4)], width: 0.9)
    }

    private func cloud(_ x: CGFloat, _ y: CGFloat, scale: CGFloat = 1) {
        let d = at(x, y, scale: scale)
        d.shape(paint.light.opacity(0.54), width: 0) { path in
            path.move(to: CGPoint(x: -52, y: 10))
            path.addQuadCurve(to: CGPoint(x: -18, y: -1), control: CGPoint(x: -43, y: -3))
            path.addQuadCurve(to: CGPoint(x: 24, y: -3), control: CGPoint(x: 1, y: -24))
            path.addQuadCurve(to: CGPoint(x: 59, y: 10), control: CGPoint(x: 53, y: -8))
            path.closeSubpath()
        }
    }

    private func hills() {
        cloud(84, 67, scale: 1.25)
        cloud(327, 92)
        polygon([(-430, 191), (-430, 122), (8, 117), (78, 150), (138, 118),
                 (218, 158), (294, 108), (384, 137), (810, 145), (810, 210)],
                paint.ground.opacity(0.49), width: 0)
        polygon([(-430, 300), (-430, 184), (42, 157), (106, 188), (190, 174),
                 (250, 201), (347, 160), (468, 188), (810, 182), (810, 300)],
                paint.ground, width: 0)
        curve((-160, 242), (40, 196), (280, 226), (510, 200), color: paint.light.opacity(0.51), width: 1.2)
    }

    private func yard() {
        rect(-430, 174, 1260, 126, paint.ground, width: 0)
        rect(-430, 106, 1260, 75, paint.light.opacity(0.59), width: 0)
        line([(-430, 181), (830, 181)], color: paint.ink.opacity(0.37), width: 2)
        rect(18, 113, 55, 66, paint.ink.opacity(0.61), radius: 2, width: 1)
        rect(28, 118, 36, 58, paint.ground, width: 1)
        line([(46, 117), (46, 177)], color: paint.ink.opacity(0.54), width: 1.5)
        polygon([(-30, 108), (16, 74), (145, 73), (175, 106), (130, 106), (109, 99), (-18, 108)],
                paint.ink.opacity(0.76), width: 1.3)
        for tile in 0..<9 {
            let x = CGFloat(tile) * 16 + 8
            line([(x + 6, 83), (x, 99)], color: paint.light.opacity(0.38), width: 1.3)
        }
        polygon([(0, 230), (120, 210), (400, 240), (400, 259), (100, 232), (0, 252)],
                paint.ink.opacity(0.09), width: 0)
        line([(-80, 280), (285, 265), (480, 271)], color: paint.ink.opacity(0.23), width: 1.4)
    }

    private func room(window x: CGFloat = 28, table y: CGFloat = 232) {
        rect(-430, 0, 1260, 300, paint.sky, width: 0)
        polygon([(-430, 214), (124, 194), (405, 206), (830, 216), (830, 300), (-430, 300)],
                paint.ground, width: 0)
        rect(x, 73, 116, 103, paint.ink.opacity(0.65), radius: 4, width: 1.4)
        rect(x + 7, 80, 102, 89, paint.light.opacity(0.71), radius: 2, width: 1.4)
        line([(x + 7, 123), (x + 109, 123)], color: paint.ink.opacity(0.70), width: 2)
        line([(x + 58, 80), (x + 58, 169)], color: paint.ink.opacity(0.70), width: 2)
        polygon([(x + 9, 149), (x + 27, 141), (x + 68, 167), (x + 9, 167)], paint.ground.opacity(0.36), width: 0)
        rect(x - 3, 170, 122, 5, paint.ground, radius: 1, width: 1.2)
        if y < 300 {
            polygon([(-430, y + 15), (113, y - 19), (420, y - 4), (830, y + 16), (830, 300), (-430, 300)],
                    paint.ground, width: 1.3)
            curve((28, y + 22), (133, y + 16), (288, y + 18), (392, y + 31), color: paint.ink.opacity(0.31), width: 1.2)
        }
    }

    private func river() {
        hills()
        polygon([(-440, 154), (-2, 174), (112, 155), (210, 173), (355, 144),
                 (840, 172), (840, 300), (-440, 300)], paint.cloth, width: 0)
        polygon([(-20, 178), (115, 169), (207, 184), (343, 164), (435, 174),
                 (317, 192), (185, 193), (102, 185), (-30, 202)], paint.ground.opacity(0.51), width: 0)
        for streak in 0..<10 {
            let x = CGFloat((streak * 89) % 350)
            let y = 192 + CGFloat(streak * 10)
            curve((x, y), (x + 12, y - 3), (x + 34, y + 2), (x + 59, y - 1),
                  color: paint.light.opacity(0.46), width: streak.isMultiple(of: 3) ? 2 : 1)
        }
    }

    private func snowYard() {
        yard()
        shape(paint.light, width: 0) { path in
            path.move(to: CGPoint(x: -450, y: 218))
            path.addQuadCurve(to: CGPoint(x: 400, y: 211), control: CGPoint(x: 43, y: 255))
            path.addLine(to: CGPoint(x: 850, y: 225))
            path.addLine(to: CGPoint(x: 850, y: 300))
            path.addLine(to: CGPoint(x: -450, y: 300))
            path.closeSubpath()
        }
        curve((0, 273), (106, 258), (264, 284), (410, 248), color: paint.ground.opacity(0.45), width: 2)
        rect(55, 144, 4, 98, paint.ink, width: 0)
        rect(48, 132, 19, 17, gold.opacity(0.91), radius: 2, width: 1.4)
        polygon([(44, 132), (57, 122), (71, 132)], paint.ink, width: 0)
    }

    private func lionDance() {
        yard()
        let move = phase(0.17, 0.72)
        let leap = 4 * move * (1 - move)
        person(81, 206, scale: 0.66, coat: paint.cloth, hand: (25, -66))
        person(112, 201, scale: 0.49, coat: paint.accent)
        person(338, 253, scale: 1.02, facing: -1, coat: paint.cloth, hand: (27, -64 - 12 * leap))
        oval(306, 210, 21, 8, paint.light)
        rect(285, 210, 42, 29, red, radius: 4)
        oval(306, 210, 21, 7, gold)
        line([(310, 190 - 12 * leap), (292, 206 - 21 * leap)], color: gold, width: 4)

        oval(220, 273, 69, 8, paint.ink.opacity(0.21), width: 0)
        polygon([(180, 227), (271, 227), (284, 238), (169, 238)], paint.accent)
        rect(174, 237, 10, 31, paint.ink, radius: 2)
        rect(268, 237, 10, 31, paint.ink, radius: 2)
        line([(174, 240), (277, 240)], color: paint.light, width: 2)
        let lion = at(132 + 103 * move, 224 - 5 * move - 47 * leap, scale: 0.87)
        lionCostume(lion, leap: leap, move: move)
    }

    private func lionCostume(_ d: Self, leap: CGFloat, move: CGFloat) {
        let paw = min(1, move * 1.3)
        d.limb([(-56, -23), (-64, -4), (-72 - leap * 6, 17)], red, width: 12)
        d.limb([(-33, -26), (-25 - 14 * leap, -5), (-45, 20)], gold, width: 10)
        d.limb([(12, -22), (6 + 17 * leap, -7), (19, 21 - 13 * paw)], red, width: 14)
        d.limb([(35, -23), (42 + 12 * leap, -8), (46, 22 - 14 * paw)], gold, width: 12)
        d.oval(21, 22 - 13 * paw, 9, 5, paint.ink, width: 0)
        d.oval(49, 22 - 14 * paw, 9, 5, paint.ink, width: 0)
        d.shape(red) { path in
            path.move(to: CGPoint(x: -82, y: -11))
            path.addCurve(to: CGPoint(x: -33, y: -55), control1: CGPoint(x: -92, y: -41), control2: CGPoint(x: -65, y: -59))
            path.addQuadCurve(to: CGPoint(x: 39, y: -56), control: CGPoint(x: 13, y: -47))
            path.addCurve(to: CGPoint(x: 35, y: -15), control1: CGPoint(x: 48, y: -41), control2: CGPoint(x: 53, y: -25))
            path.addQuadCurve(to: CGPoint(x: -82, y: -11), control: CGPoint(x: -26, y: -5))
            path.closeSubpath()
        }
        for band in 0..<5 {
            let x = CGFloat(band) * 18 - 64
            d.curve((x, -49), (x + 17, -39), (x + 9, -28), (x + 2, -16), color: gold, width: 5)
            d.curve((x + 4, -44), (x + 14, -37), (x + 11, -33), (x + 8, -28), color: paint.light, width: 1.6)
        }
        d.curve((-75, -24), (-107, -31 + leap * 12), (-100, -49 - leap * 4), (-117, -48),
                color: gold, width: 5)
        d.oval(24, -68, 11, 15, paint.accent)
        d.oval(50, -67, 10, 15, red)
        d.oval(43, -48, 33, 26, gold, width: 2.6)
        d.oval(39, -49, 26, 20, red, width: 0)
        d.oval(28, -53, 11, 12, paint.light)
        d.oval(54, -52, 12, 12, paint.light)
        d.oval(32, -52, 4.2, 6, paint.ink, width: 0)
        d.oval(57, -51, 4.4, 6, paint.ink, width: 0)
        d.oval(33, -54, 1.4, 1.4, paint.light, width: 0)
        d.oval(59, -53, 1.4, 1.4, paint.light, width: 0)
        d.oval(42, -70, 6.5, 7, gold, width: 1.5)
        d.oval(54, -32, 20, 10, paint.light)
        d.oval(56, -37, 8, 4.5, paint.ink)
        d.curve((30, -26), (40, -17), (59, -15 - 8 * leap), (67, -26), color: red, width: 4)
        d.line([(33, -28), (26, -23), (23, -18)], color: paint.light, width: 2)
        d.line([(66, -30), (75, -29), (81, -26)], color: paint.light, width: 2)
    }

    private func dragonBoat() {
        river()
        let sweep = phase(0.12, 0.71)
        let boat = at(22 + 28 * sweep, 0)
        for row in 0..<3 {
            let x = 67 + CGFloat(row) * 50
            boat.person(x - 9 * sweep, 241, scale: 0.75, coat: row == 1 ? red : paint.light,
                        hand: (29 + 11 * sweep, -38 + 9 * sweep))
        }
        boat.shape(red, width: 2.6) { path in
            path.move(to: CGPoint(x: 1, y: 221))
            path.addQuadCurve(to: CGPoint(x: 219, y: 214), control: CGPoint(x: 96, y: 244))
            path.addQuadCurve(to: CGPoint(x: 286, y: 174), control: CGPoint(x: 261, y: 199))
            path.addQuadCurve(to: CGPoint(x: 238, y: 238), control: CGPoint(x: 275, y: 223))
            path.addQuadCurve(to: CGPoint(x: 24, y: 255), control: CGPoint(x: 181, y: 270))
            path.closeSubpath()
        }
        boat.curve((13, 230), (90, 252), (235, 248), (272, 195), color: gold, width: 5)
        for scale in 0..<11 {
            let x = CGFloat(scale) * 16 + 31
            boat.curve((x - 6, 244), (x - 2, 239), (x + 3, 239), (x + 8, 245), color: gold.opacity(0.84), width: 1.4)
        }
        boat.dragonHead()
        for row in 0..<3 {
            let x = 78 + CGFloat(row) * 50
            let blade = (x + 39 - 75 * sweep, 220 + 38 * phase(0.22, 0.61))
            boat.limb([(x, 205), blade], gold, width: 4.5)
            let paddle = boat.at(blade.0, blade.1, rotation: 0.57 - 1.25 * sweep)
            paddle.rect(-5, -1, 10, 23, paint.accent, radius: 3, width: 1.3)
            boat.waterSpray(at: blade, power: sin(.pi * phase(0.24, 0.87)))
        }
        boat.curve((3 - 18 * sweep, 258), (75, 269), (214, 279), (264, 249), color: paint.light, width: 3)
    }

    private func dragonHead() {
        polygon([(248, 195), (257, 159), (280, 148), (299, 161), (297, 181), (276, 198)], gold, width: 2.1)
        polygon([(262, 160), (253, 145), (258, 129), (265, 146), (276, 150)], red, width: 1.6)
        polygon([(278, 151), (282, 137), (297, 131), (289, 148), (295, 155)], gold, width: 1.6)
        oval(283, 161, 9, 9, paint.light)
        oval(286, 161, 3.2, 4, paint.ink, width: 0)
        polygon([(295, 158), (312, 160), (321, 171), (310, 180), (293, 178), (284, 172)], red, width: 2)
        oval(311, 169, 3, 2, paint.ink, width: 0)
        line([(286, 181), (303, 190), (316, 183)], width: 2)
        line([(300, 180), (303, 184), (306, 181)], color: paint.light, width: 2)
        curve((291, 174), (310, 172), (318, 149), (338, 151), color: gold, width: 2.3)
        curve((297, 181), (310, 186), (328, 190), (340, 178), color: gold, width: 2.0)
    }

    private func waterSpray(at start: Point, power: CGFloat) {
        guard power > 0 else { return }
        for droplet in 0..<6 {
            let dx = CGFloat(droplet - 2) * 7
            let dy = CGFloat(7 + (droplet * 11) % 26)
            let end = (start.x + dx * power, start.y - dy * power)
            curve(start, (start.x + dx * 0.44, start.y - dy), (end.0, end.1 - 6), end,
                  color: paint.light.opacity(Double(power) * 0.90), width: droplet.isMultiple(of: 2) ? 2.7 : 1.3)
        }
    }

    private func snowman() {
        snowYard()
        let wrap = phase(0.20, 0.79)
        oval(223, 269, 78, 12, paint.ground.opacity(0.45), width: 0)
        oval(230, 229, 48, 42, paint.light, width: 2.3)
        oval(231, 188, 33, 34, paint.light, width: 2.2)
        oval(233, 149, 25, 25, paint.light, width: 2.1)
        curve((199, 245), (220, 259), (248, 258), (263, 247), color: paint.ground.opacity(0.77), width: 3)
        curve((221, 146), (217, 142), (219, 138), (225, 132), color: paint.sky.opacity(0.83), width: 3)
        oval(224, 146, 2.8, 3.0, paint.ink, width: 0)
        oval(238, 145, 2.8, 3.0, paint.ink, width: 0)
        polygon([(235, 152), (250, 152), (235, 157)], gold, width: 1.1)
        for dot in 0..<4 {
            oval(226 + CGFloat(dot) * 4, 160 + (dot == 1 || dot == 2 ? 1 : 0), 1.1, 1.1, paint.ink, width: 0)
        }
        let buttons: [CGFloat] = [193, 214, 236]
        for y in buttons { oval(230, y, 3.8, 4.1, paint.ink, width: 0) }
        line([(203, 188), (182, 178), (166, 157)], width: 3)
        line([(259, 183), (276, 171), (285, 162), (295, 154)], width: 3)
        line([(285, 161), (288, 151)], width: 1.6)
        rect(212, 113, 42, 21, paint.cloth, radius: 5)
        oval(233, 132, 32, 4.6, paint.ink, width: 1.1)

        person(134 + 23 * wrap, 264, scale: 1.05, coat: paint.accent,
               hand: (33 + 5 * wrap, -65 - 14 * wrap), stride: 6 * (1 - wrap), cap: true)
        person(323 - 28 * wrap, 271, scale: 1.10, facing: -1, coat: paint.cloth,
               hand: (34 - 5 * wrap, -59 - 17 * wrap), stride: -6 * (1 - wrap), cap: true)
        let start = (172 + 26 * wrap, 196 - 17 * wrap)
        let end = (283 - 19 * wrap, 205 - 18 * wrap)
        curve(start, (193, 222 - 37 * wrap), (259, 207 - 19 * wrap), end, color: paint.ink, width: 14)
        curve(start, (193, 222 - 37 * wrap), (259, 207 - 19 * wrap), end, color: red, width: 10)
        let flutter = sin(progress * 8) * 8 * (1 - phase(0.83, 1))
        let tip = (278 + 12 * wrap, 210 + 20 * wrap + flutter)
        curve(end, (256, 206), (274, 222 + flutter), tip, color: paint.ink, width: 11)
        curve(end, (256, 206), (274, 222 + flutter), tip, color: red, width: 8)
        if wrap > 0.6 {
            let knot = (wrap - 0.6) / 0.4
            oval(end.0 - 5, end.1 + 1, 7 * knot, 5 * knot, red, width: 1.4)
        }
        curve((211, 173), (227, 181), (242, 179), (251, 174), color: gold.opacity(Double(wrap)), width: 1.4)
        snowflakes(count: 18)
    }

    private func snowflakes(count: Int) {
        for index in 0..<count {
            let x = CGFloat((index * 79 + 11) % 397)
            let y = CGFloat((index * 43 + 17) % 219) + 40 * phase()
            oval(x + sin(CGFloat(index) + progress * 4) * 9, y, index.isMultiple(of: 5) ? 2.1 : 1.1, 1.3,
                 paint.light.opacity(0.79), width: 0)
        }
    }

    private func cup(_ x: CGFloat, _ y: CGFloat, color: Color, rotation: CGFloat = 0) {
        let d = at(x, y, rotation: rotation)
        d.oval(17, 8, 9, 11, color)
        d.oval(17, 8, 5, 6, paint.ink.opacity(0.76), width: 0)
        d.shape(color) { path in
            path.move(to: CGPoint(x: -15, y: -7))
            path.addLine(to: CGPoint(x: -12, y: 19))
            path.addQuadCurve(to: CGPoint(x: 13, y: 19), control: CGPoint(x: 1, y: 25))
            path.addLine(to: CGPoint(x: 15, y: -7))
            path.closeSubpath()
        }
        d.oval(0, -7, 15, 5, paint.light)
        d.oval(0, -6, 11, 2.8, paint.accent, width: 0)
        d.line([(-11, 1), (-9, 15)], color: paint.light.opacity(0.76), width: 2)
    }

    private func steam(_ x: CGFloat, _ y: CGFloat) {
        for strand in 0..<3 {
            let shift = CGFloat(strand - 1) * 9
            let drift = 11 * sin(progress * 3 + CGFloat(strand))
            curve((x + shift, y), (x + shift - 12, y - 12), (x + shift + drift + 9, y - 20),
                  (x + shift + drift, y - 34 - 8 * phase()), color: paint.light.opacity(0.72), width: 2.0)
        }
    }

    private func newYearsDay() {
        hills()
        oval(291, 108, 32, 32, gold.opacity(0.68), width: 0)
        for house in 0..<7 {
            let x = CGFloat(house) * 48
            let height = CGFloat(20 + (house * 17) % 35)
            rect(x, 198 - height, 41, height, paint.ink.opacity(0.43), width: 0)
            rect(x + 9, 205 - height, 7, 8, paint.light.opacity(0.60), width: 0)
        }
        rect(-430, 222, 1260, 78, paint.ground, width: 0)
        line([(-30, 222), (435, 222)], width: 3)
        let toast = phase(0.15, 0.58)
        let left = (148 + 30 * toast, 190 - 16 * toast)
        let right = (256 - 43 * toast, 200 - 25 * toast)
        person(105, 290, scale: 1.45, coat: paint.cloth, hand: (29 + 20 * toast, -62 - 10 * toast))
        person(297, 284, scale: 1.25, facing: -1, coat: paint.accent, hand: (32 + 30 * toast, -63 - 19 * toast))
        cup(left.0, left.1, color: paint.accent, rotation: -0.16 + 0.15 * toast)
        cup(right.0, right.1, color: paint.cloth, rotation: 0.20 - 0.17 * toast)
        steam((left.0 + right.0) / 2, min(left.1, right.1) - 8)
    }

    private func dumpling(_ x: CGFloat, _ y: CGFloat, scale: CGFloat = 1, pinch: CGFloat = 1) {
        let d = at(x, y, scale: scale)
        let top = -12 - 8 * pinch
        d.shape(paint.light) { path in
            path.move(to: CGPoint(x: -24, y: 6))
            path.addQuadCurve(to: CGPoint(x: 1, y: top), control: CGPoint(x: -12, y: -19))
            path.addQuadCurve(to: CGPoint(x: 25, y: 6), control: CGPoint(x: 12, y: -13))
            path.addQuadCurve(to: CGPoint(x: -24, y: 6), control: CGPoint(x: 0, y: 16))
            path.closeSubpath()
        }
        for fold in 0..<6 {
            let x = CGFloat(fold) * 6 - 15
            d.curve((x, top + abs(x) * 0.59 + 2), (x + 2, -10), (x + 5, -5), (x + 5, 0),
                    color: paint.ink.opacity(0.63), width: 1.0)
        }
    }

    private func dumplingFolding() {
        room(window: 264, table: 204)
        let fold = phase(0.20, 0.73)
        let slide = phase(0.59, 0.91)
        oval(208, 236, 100, 52, paint.accent.opacity(0.82))
        oval(210, 234, 92, 45, paint.light.opacity(0.73), width: 1)
        for index in 0..<4 {
            dumpling(133 + 37 * CGFloat(index), 254 + CGFloat(index % 2) * 6, scale: 0.67)
        }
        sleeve(from: (77, 117), to: (191 + 24 * slide, 206 + 7 * fold), color: paint.cloth, width: 34)
        sleeve(from: (318, 115), to: (225 + 25 * slide, 204 + 8 * fold), color: paint.accent, width: 27)
        dumpling(207 + 27 * slide, 220 + 12 * slide, pinch: fold)
        for speck in 0..<16 {
            let x = CGFloat((speck * 73) % 174) + 122
            let y = CGFloat((speck * 23) % 31) + 225
            oval(x, y, 1.2, 0.8, paint.light, width: 0)
        }
    }

    private func rabbitLantern() {
        yard()
        let lift = phase(0.08, 0.67)
        let swing = sin(progress * 13) * (1 - phase(0.73, 1)) * 0.13 * lift
        rect(222, 88, 148, 10, paint.ink, radius: 2)
        curve((269, 96), (264, 106), (270, 113), (275, 103), color: paint.ink, width: 2.6)
        person(214, 279, scale: 1.33, coat: paint.cloth, hand: (39, -47 - 54 * lift))
        person(158, 268, scale: 1.02, coat: paint.accent, hand: (25, -60))
        let y = 199 - 60 * lift
        let lamp = at(272, y, rotation: swing)
        lamp.line([(0, -36), (0, -11)], color: gold, width: 2.2)
        lamp.oval(-10, -15, 6, 18, paint.accent)
        lamp.oval(4, -19, 6, 18, red)
        lamp.oval(0, 7, 25, 19, red, width: 2.0)
        lamp.oval(0, 6, 19, 14, gold, width: 1.4)
        lamp.oval(-7, 5, 2.6, 3.1, paint.ink, width: 0)
        lamp.oval(7, 5, 2.6, 3.1, paint.ink, width: 0)
        lamp.oval(0, 11, 3.2, 2.2, red, width: 0)
        lamp.line([(-3, 25), (-4, 39)], color: gold, width: 2.6)
        lamp.line([(4, 25), (5, 37)], color: gold, width: 2.6)
    }

    private func chrysanthemums() {
        hills()
        let bow = phase(0.16, 0.75)
        rect(225, 177, 95, 73, paint.ground, radius: 11, width: 2.1)
        rect(220, 239, 111, 10, paint.ink.opacity(0.43), radius: 2, width: 1.2)
        person(157 + 11 * bow, 264, scale: 1.38, coat: paint.cloth, hand: (37, -56 + 21 * bow))
        let center = (224 + 10 * bow, 184 + 32 * bow)
        for flower in 0..<3 {
            let x = center.0 + CGFloat(flower - 1) * 10
            let y = center.1 - CGFloat(flower % 2) * 8
            line([(center.0 + 11, center.1 + 18), (x, y)], color: paint.cloth, width: 1.8)
            for petal in 0..<7 {
                let angle = CGFloat(petal) * 2 * .pi / 7
                oval(x + cos(angle) * 5, y + sin(angle) * 5, 3.5, 3.3, paint.light, width: 0.9)
            }
            oval(x, y, 2.8, 2.8, gold, width: 0.9)
        }
        shape(paint.accent) { path in
            path.move(to: CGPoint(x: 89, y: 140))
            path.addQuadCurve(to: CGPoint(x: 222, y: 128), control: CGPoint(x: 143, y: 62))
            path.addQuadCurve(to: CGPoint(x: 89, y: 140), control: CGPoint(x: 150, y: 126))
            path.closeSubpath()
        }
        line([(159, 100), (168, 171)], color: paint.ink, width: 2)
        curve((159, 100), (141, 113), (127, 133), (131, 134), color: paint.light.opacity(0.75), width: 1.1)
        let rain = (progress * 3.2).truncatingRemainder(dividingBy: 1)
        oval(222, 133 + 33 * rain, 1.8, 3.1, paint.light, width: 1)
    }

    private func wheel(_ x: CGFloat, _ y: CGFloat, radius: CGFloat, angle: CGFloat) {
        let d = at(x, y, rotation: angle)
        d.oval(0, 0, radius, radius, paint.ink, width: 2.1)
        d.oval(0, 0, radius - 5, radius - 5, paint.light.opacity(0.58), width: 1.2)
        for spoke in 0..<10 {
            let turn = CGFloat(spoke) * 2 * .pi / 10
            d.line([(0, 0), (cos(turn) * (radius - 6), sin(turn) * (radius - 6))], width: 0.9)
        }
        d.oval(0, 0, 4, 4, gold, width: 1.25)
        d.line([(-4, -radius + 1), (3, -radius + 1)], color: paint.accent, width: 2.2)
    }

    private func bikeRepair() {
        room(window: 255, table: 300)
        let turn = phase(0.42, 0.92) * 4
        wheel(246, 238, radius: 46, angle: turn)
        wheel(326, 238, radius: 31, angle: turn)
        limb([(246, 238), (264, 189), (302, 205), (282, 238), (246, 238)], paint.accent, width: 5.5)
        limb([(282, 238), (326, 238), (307, 179), (320, 173)], paint.accent, width: 5.5)
        line([(247, 185), (273, 185)], width: 5.0)
        person(131, 273, scale: 1.42, coat: paint.cloth, hand: (47 + 16 * phase(), -46 + 6 * phase()))
        let wrench = at(204 + 11 * phase(), 203 - 4 * phase(), rotation: -0.7 + 1.7 * phase(0.17, 0.53))
        wrench.limb([(0, 0), (0, -24), (8, -34)], paint.light, width: 7)
        wrench.line([(-4, -30), (-7, -36)], color: paint.light, width: 3)
    }

    private func mooncakes() {
        room(window: 252, table: 233)
        oval(325, 111, 20, 20, gold.opacity(0.91), width: 0)
        person(132, 275, scale: 1.34, coat: paint.cloth, hand: (39, -36))
        let reach = phase(0.12, 0.52)
        let point = phase(0.62, 0.91)
        person(275, 260, scale: 1.06, facing: -1, coat: paint.accent, hand: (23 + 20 * reach - 24 * point, -26 - 45 * point))
        oval(196, 237, 42, 15, paint.light)
        let cake = at(184 + 37 * reach, 226 - 13 * reach)
        cake.rect(-14, -7, 29, 15, paint.accent, radius: 4)
        cake.oval(0, -7, 15, 6, gold)
        cake.oval(0, -7, 6, 2.2, paint.ink.opacity(0.48), width: 0)
        for mark in 0..<5 {
            let x = CGFloat(mark - 2) * 5
            cake.line([(x, -1), (x, 5)], width: 0.8)
        }
    }

    private func parade() {
        yard()
        let lift = phase(0.13, 0.69)
        person(112, 249, scale: 0.79, coat: paint.cloth)
        person(152, 263, scale: 0.99, coat: paint.accent)
        person(226, 287, scale: 1.53, coat: paint.cloth, hand: (7, -74))
        person(223, 221 - 48 * lift, scale: 0.95, coat: paint.accent, hand: (31, -81))
        let banner = at(252, 144 - 48 * lift, rotation: sin(progress * 15) * 0.15)
        banner.line([(0, 11), (0, -51)], width: 2.5)
        banner.shape(red) { path in
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: 0, y: -49))
            path.addQuadCurve(to: CGPoint(x: 81, y: -49), control: CGPoint(x: 41, y: -59))
            path.addLine(to: CGPoint(x: 81, y: -5))
            path.addQuadCurve(to: .zero, control: CGPoint(x: 46, y: -15))
            path.closeSubpath()
        }
        banner.star(15, -39, radius: 6.9)
        banner.star(28, -46, radius: 2.1)
        banner.star(34, -41, radius: 2.1)
        banner.star(34, -34, radius: 2.1)
        banner.star(28, -29, radius: 2.1)
    }

    private func star(_ x: CGFloat, _ y: CGFloat, radius: CGFloat) {
        let vertices: [Point] = (0..<10).map { index in
            let angle = CGFloat(index) * .pi / 5 - .pi / 2
            let r = index.isMultiple(of: 2) ? radius : radius * 0.42
            return (x + cos(angle) * r, y + sin(angle) * r)
        }
        polygon(vertices, gold, width: 0)
    }

    private func cyclist() {
        yard()
        let ride = phase(0.14, 0.93)
        let d = at(65 + 130 * ride, 0)
        d.wheel(35, 247, radius: 25, angle: ride * 8)
        d.wheel(116, 247, radius: 25, angle: ride * 8)
        d.limb([(35, 247), (57, 202), (72, 245), (35, 247), (101, 206), (116, 247)],
               paint.accent, width: 3.9)
        d.line([(46, 199), (63, 199), (68, 203)], width: 4.0)
        d.line([(101, 208), (96, 192), (102, 188)], width: 2.2)
        d.person(62, 249, scale: 0.96, coat: paint.cloth, hand: (40, -60), stride: 6 * sin(ride * .pi * 2), cap: true)
        d.curve((61, 184), (30, 173 - 17 * ride), (16, 193), (2, 186), color: red, width: 5)
        d.oval(78 + ride * 14, 178 - ride * 13, 3 + ride * 8, 2 + ride * 3,
               paint.light.opacity(Double(1 - ride) * 0.58), width: 0)
    }

    private func stove() {
        room(window: 246, table: 300)
        let push = phase(0.15, 0.73)
        rect(122, 173, 132, 99, paint.ink, radius: 11, width: 3)
        rect(155, 80, 24, 104, paint.ink, radius: 2, width: 2)
        rect(132, 189, 72, 55, paint.accent, radius: 6, width: 2)
        rect(138, 194, 61, 43, paint.ground, radius: 4, width: 2)
        rect(207, 206, 39, 33, paint.ground, radius: 4, width: 2)
        let heat = 18 + 13 * push + 4 * sin(progress * 14)
        shape(red, width: 0) { path in
            path.move(to: CGPoint(x: 144, y: 232))
            path.addQuadCurve(to: CGPoint(x: 178, y: 231 - heat), control: CGPoint(x: 158, y: 221))
            path.addQuadCurve(to: CGPoint(x: 193, y: 231), control: CGPoint(x: 183, y: 225))
            path.closeSubpath()
        }
        oval(169, 228, 16, 5, gold, width: 0)
        person(291, 273, scale: 1.40, facing: -1, coat: paint.cloth, hand: (35 + 9 * push, -38), cap: true)
        limb([(245 - 14 * push, 219), (185 - 18 * push, 225)], paint.light, width: 4)
        limb([(190 - 9 * push, 227), (157 - 7 * push, 230)], paint.accent, width: 8)
    }

    private func firstSprout() {
        room(window: 175, table: 239)
        let lift = phase(0.11, 0.72)
        oval(228, 258, 52, 11, paint.ink.opacity(0.22), width: 0)
        polygon([(189, 212), (268, 212), (256, 257), (201, 257)], paint.accent)
        oval(229, 212, 40, 12, paint.ink)
        line([(228, 212), (230, 180)], color: paint.cloth, width: 4.4)
        leaf(from: (229, 193), to: (206 - 7 * lift, 178), width: 12, color: paint.cloth)
        leaf(from: (231, 191), to: (253 + 5 * lift, 173 - 4 * lift), width: 14, color: gold)
        let cover = at(227 + 62 * lift, 204 - 69 * lift, rotation: 0.31 * lift)
        cover.shape(paint.light) { path in
            path.move(to: CGPoint(x: -39, y: 2))
            path.addQuadCurve(to: CGPoint(x: 39, y: 2), control: CGPoint(x: 0, y: -82))
            path.addQuadCurve(to: CGPoint(x: -39, y: 2), control: CGPoint(x: 0, y: 15))
            path.closeSubpath()
        }
        cover.oval(0, -41, 8, 5, paint.accent)
        sleeve(from: (363, 126), to: (231 + 62 * lift, 164 - 69 * lift), color: paint.cloth, width: 22)
    }

    private func puddleJump() {
        yard()
        let jump = phase(0.10, 0.77)
        let lift = sin(jump * .pi) * 63
        let landing = sin(phase(0.56, 0.96) * .pi)
        oval(204, 249, 127, 33, paint.cloth, width: 1.3)
        oval(208, 248, 76 + 18 * landing, 18 + 8 * landing, paint.light.opacity(0.34), width: 0)
        curve((109, 253), (173, 270), (279, 270), (312, 246), color: paint.light, width: 1.5)
        let boots = at(156 + 28 * jump, 242 - lift)
        for side in [CGFloat(-22), 39] {
            boots.polygon([(side, -119), (side + 31, -121), (side + 23, -48), (side - 3, -46)], paint.ink)
            boots.shape(paint.accent, width: 2.0) { path in
                path.move(to: CGPoint(x: side - 5, y: -60))
                path.addLine(to: CGPoint(x: side + 23, y: -60))
                path.addLine(to: CGPoint(x: side + 26, y: -11))
                path.addQuadCurve(to: CGPoint(x: side + 47, y: 3), control: CGPoint(x: side + 48, y: -11))
                path.addLine(to: CGPoint(x: side - 4, y: 5))
                path.closeSubpath()
            }
            boots.line([(side - 3, 2), (side + 45, 2)], width: 3.5)
        }
        waterSpray(at: (160, 254), power: landing)
        waterSpray(at: (260, 249), power: landing)
    }

    private func ladybug() {
        hills()
        person(92, 257, scale: 1.69, coat: paint.accent, hand: (47, -51))
        curve((401, 267), (320, 245), (298, 181), (284, 140), color: paint.ink, width: 9)
        curve((401, 267), (320, 245), (298, 181), (284, 140), color: paint.cloth, width: 6)
        leaf(from: (321, 219), to: (192, 174), width: 69, color: paint.cloth)
        let crawl = phase(0.08, 0.68)
        let spread = phase(0.63, 0.88)
        let bug = at(291 - 66 * crawl, 199 - 25 * crawl, rotation: -0.22)
        for leg in 0..<3 {
            let x = CGFloat(leg - 1) * 6
            bug.line([(x, 2), (x - 2 + sin(progress * 19 + x), 12)], width: 1.3)
        }
        bug.oval(-9, -4, 7, 7.5, paint.ink)
        bug.oval(2, 0, 15, 11, paint.ink)
        bug.oval(3, -6 - 8 * spread, 13, 6, red)
        bug.oval(4, 5 + 4 * spread, 13, 6, red)
        let spots: [CGFloat] = [-3, 5, 11]
        for x in spots {
            bug.oval(x, -6 - 8 * spread, 2, 1.8, paint.ink, width: 0)
            bug.oval(x, 5 + 4 * spread, 2, 1.8, paint.ink, width: 0)
        }
    }

    private func balanceEgg() {
        room(window: 260, table: 211)
        let stand = phase(0.19, 0.80)
        let wiggle = sin(12 * progress) * 0.31 * (1 - stand)
        let egg = at(213, 239, rotation: wiggle)
        oval(213, 242, 37, 10, paint.ink.opacity(0.20), width: 0)
        egg.shape(paint.light) { path in
            path.move(to: CGPoint(x: 0, y: -56))
            path.addCurve(to: CGPoint(x: 0, y: 1), control1: CGPoint(x: 19, y: -56), control2: CGPoint(x: 40, y: 1))
            path.addCurve(to: CGPoint(x: 0, y: -56), control1: CGPoint(x: -34, y: 1), control2: CGPoint(x: -19, y: -56))
            path.closeSubpath()
        }
        sleeve(from: (93, 263), to: (192 - 52 * stand, 210 + 12 * stand), color: paint.cloth, width: 25)
        sleeve(from: (343, 270), to: (231 + 58 * stand, 207 + 14 * stand), color: paint.accent, width: 31)
    }

    private func kite() {
        hills()
        let fly = phase(0.10, 0.84)
        person(100 + 68 * fly, 272, scale: 1.25, coat: paint.accent,
               hand: (34, -64), stride: sin(progress * 18) * 13 * (1 - phase(0.76, 1)))
        let x = 248 + 37 * fly
        let y = 157 - 55 * fly
        curve((143 + 68 * fly, 192), (193 + 28 * fly, 153), (x - 38, y + 45), (x, y), width: 1.3)
        let bird = at(x, y, rotation: 0.27 - 0.55 * fly)
        bird.polygon([(0, -24), (-54, -9), (-30, 12), (0, 5), (28, 17), (49, -11)], paint.accent)
        bird.polygon([(-23, 31), (0, 5), (22, 31), (0, 22)], paint.cloth)
        bird.line([(-50, -8), (0, -6), (47, -10)], width: 1)
        bird.curve((-7, 23), (-19, 36), (-19, 48), (-33, 61), color: red, width: 3.4)
        bird.curve((9, 23), (3, 39), (12, 50), (4, 64), color: gold, width: 3.4)
    }

    private func teaHarvest() {
        hills()
        for row in 0..<6 {
            let x = CGFloat(row) * 48 - 16
            curve((x, 271), (x + 31, 218), (x + 24, 205), (x + 62, 172), color: paint.cloth, width: 7)
            leaf(from: (x + 23, 237), to: (x + 42, 188), width: 16, color: paint.cloth)
            leaf(from: (x + 28, 226), to: (x - 15, 207), width: 14, color: paint.accent)
        }
        let pick = phase(0.18, 0.76)
        oval(291, 262, 59, 26, paint.accent)
        oval(291, 250, 52, 17, paint.ink, width: 1.4)
        curve((244, 253), (236, 181), (349, 176), (339, 251), color: gold, width: 5.6)
        for stem in 0..<7 {
            let x = 252 + CGFloat(stem) * 13
            leaf(from: (x, 254), to: (x + 15, 239 + CGFloat(stem % 3) * 4), width: 8, color: paint.cloth)
        }
        let tip = (168 + 95 * pick, 199 + 39 * pick)
        sleeve(from: (97, 112), to: tip, color: paint.light, width: 27)
        leaf(from: tip, to: (tip.0 + 25, tip.1 - 18), width: 11, color: paint.cloth)
    }

    private func openWindow() {
        room(window: 153, table: 267)
        let open = phase(0.08, 0.82)
        rect(141, 57, 152, 147, paint.ink, radius: 3, width: 3)
        rect(148, 65, 138, 130, paint.light, width: 2)
        polygon([(148, 149), (192, 120), (223, 138), (245, 105), (286, 128), (286, 195), (148, 195)],
                paint.cloth, width: 0)
        polygon([(148, 65), (216 - 57 * open, 65 - 14 * open), (216 - 57 * open, 194 + 15 * open), (148, 194)],
                paint.accent, width: 1.8)
        polygon([(286, 65), (217 + 57 * open, 65 - 14 * open), (217 + 57 * open, 194 + 15 * open), (286, 194)],
                paint.ground, width: 1.8)
        curve((289, 57), (298 + 28 * open, 87), (279 + 41 * open, 134), (291 + 47 * open, 162),
              color: paint.light, width: 12)
        person(114, 268, scale: 1.32, coat: paint.cloth, hand: (72 - 42 * open, -102 - 7 * open))
        rect(133, 199, 167, 7, paint.ground, radius: 2, width: 1.6)
    }

    private func stalk(_ x: CGFloat, _ y: CGFloat, scale: CGFloat = 1, lean: CGFloat = 0) {
        let d = at(x, y, scale: scale, rotation: lean)
        d.curve((0, 21), (11, 3), (8, -27), (0, -67), color: paint.ink, width: 2.4)
        for grain in 0..<6 {
            let y = -64 + CGFloat(grain) * 7
            d.leaf(from: (3, y + 6), to: (-13, y - 6), width: 8, color: gold)
            d.leaf(from: (3, y + 9), to: (19, y - 5), width: 8, color: paint.accent)
        }
        d.leaf(from: (3, -9), to: (31, -31), width: 11, color: paint.cloth)
    }

    private func wheatEar() {
        hills()
        let inspect = phase(0.19, 0.80)
        stalk(213, 275, scale: 2.04, lean: 0.28 - 0.39 * inspect)
        sleeve(from: (334, 248), to: (224 - 13 * inspect, 199 - 18 * inspect), color: paint.cloth, width: 36)
        sleeve(from: (76, 223), to: (190 - 16 * inspect, 155 + 14 * inspect), color: paint.accent, width: 28)
    }

    private func grainBundle() {
        hills()
        let lift = phase(0.16, 0.74)
        for row in 0..<8 {
            stalk(25 + CGFloat(row) * 48, 275, scale: 0.68, lean: CGFloat(row % 3 - 1) * 0.21)
        }
        person(205, 280, scale: 1.65, coat: paint.cloth, hand: (26, -31 - 19 * lift))
        let bundle = at(247, 230 - 36 * lift, rotation: 0.59 - 0.39 * lift)
        for grain in 0..<6 {
            let x = CGFloat(grain - 2) * 10
            bundle.stalk(x, 19, scale: 0.91, lean: x / 250)
        }
        bundle.curve((-18, 3), (-7, 14), (22, 11), (30, 0), color: red, width: 4)
        bundle.curve((3, 8), (8, 17), (4, 23), (18, 29), color: red, width: 2.4)
    }

    private func watermelon() {
        yard()
        rect(-430, 235, 1260, 65, paint.ground, width: 0)
        rect(74, 231, 249, 41, paint.cloth, radius: 7, width: 1.4)
        let split = phase(0.16, 0.73)
        for direction in [-1, 1] {
            let dx = CGFloat(direction)
            let wedge = at(192 + dx * 41 * split, 226 - 9 * split, rotation: dx * 0.24 * split)
            wedge.shape(paint.accent, width: 2.1) { path in
                path.move(to: CGPoint(x: 0, y: -62))
                path.addLine(to: CGPoint(x: dx * 68, y: -17))
                path.addQuadCurve(to: CGPoint(x: 0, y: 17), control: CGPoint(x: dx * 50, y: 13))
                path.closeSubpath()
            }
            wedge.curve((dx * 67, -17), (dx * 58, -1), (dx * 26, 10), (0, 17), color: paint.cloth, width: 6.4)
            for dot in 0..<5 {
                let x = dx * CGFloat(8 + dot * 10)
                wedge.oval(x, -19 + CGFloat(dot % 2) * 8, 1.9, 3.4, paint.ink, width: 0)
            }
        }
        sleeve(from: (98, 113), to: (173 - 35 * split, 172 + 18 * split), color: paint.cloth, width: 26)
        sleeve(from: (321, 289), to: (269 - 36 * split, 252 - 28 * split), color: paint.light, width: 23)
    }

    private func tableFan() {
        room(window: 271, table: 238)
        let run = phase(0.23, 0.91)
        let d = at(221, 168)
        d.limb([(0, 40), (0, 74)], paint.cloth, width: 11)
        d.oval(1, 76, 36, 9, paint.accent, width: 2)
        d.oval(0, 0, 50, 50, paint.light.opacity(0.84), width: 2)
        for blade in 0..<5 {
            let angle = CGFloat(blade) * 2 * .pi / 5 + 17 * run
            let petal = d.at(0, 0, rotation: angle)
            petal.shape(paint.cloth, width: 1.2) { path in
                path.move(to: .zero)
                path.addQuadCurve(to: CGPoint(x: 42, y: -12), control: CGPoint(x: 23, y: -35))
                path.addQuadCurve(to: .zero, control: CGPoint(x: 33, y: 12))
                path.closeSubpath()
            }
        }
        d.oval(0, 0, 11, 11, gold)
        d.oval(0, 0, 38, 38, Color.clear, width: 1.3)
        for ray in 0..<12 {
            let angle = CGFloat(ray) * .pi / 6
            d.line([(cos(angle) * 39, sin(angle) * 39), (cos(angle) * 50, sin(angle) * 50)], width: 1.15)
        }
        sleeve(from: (111, 277), to: (170 + 41 * phase(0.05, 0.27), 250), color: paint.accent, width: 23)
        curve((364, 99), (333 + 30 * run, 128), (348 + 13 * run, 161), (371 + 16 * run, 177),
              color: paint.light, width: 15)
    }

    private func icedDrink() {
        room(window: 29, table: 235)
        let pour = phase(0.09, 0.82)
        let fill = 254 - 37 * pour
        polygon([(190, 192), (255, 192), (247, 265), (199, 265)], paint.light.opacity(0.40), width: 2.1)
        polygon([(197, fill), (249, fill), (245, 260), (202, 260)], paint.accent, width: 0)
        oval(222, fill, 26, 4, red.opacity(0.73), width: 0)
        for ice in 0..<3 {
            let x = 201 + CGFloat(ice) * 15 + CGFloat(ice % 2) * 3
            let y = 238 - 25 * pour + CGFloat(ice % 2) * 6
            rect(x, y, 13, 12, paint.light.opacity(0.88), radius: 2, width: 0.9)
        }
        oval(222, 193, 32, 6, paint.light.opacity(0.38), width: 1.6)
        let pitcher = at(279, 141, rotation: 0.25 + 0.58 * pour)
        pitcher.rect(-24, -51, 48, 49, paint.cloth, radius: 7, width: 2)
        pitcher.oval(27, -28, 12, 13, paint.cloth)
        pitcher.oval(28, -28, 6, 7, paint.ink, width: 0)
        pitcher.polygon([(-23, -20), (-42, -13), (-25, -37)], paint.cloth, width: 1.5)
        sleeve(from: (370, 96), to: (296, 130), color: paint.light, width: 24)
        let flow = Double(sin(pour * .pi))
        curve((246, 127), (245, 163), (221, 177), (225, fill), color: red.opacity(flow), width: 5.5)
    }

    private func persimmon() {
        hills()
        let pick = phase(0.17, 0.79)
        curve((398, 91), (344, 113), (244, 99 + 19 * pick), (142, 147), color: paint.ink, width: 10)
        for twig in 0..<5 {
            let x = 181 + 40 * CGFloat(twig)
            let y = 140 - CGFloat(twig) * 9
            leaf(from: (x, y), to: (x - 40, y - 26), width: 23, color: paint.cloth)
            leaf(from: (x + 4, y + 1), to: (x + 28, y + 25), width: 18, color: paint.accent)
        }
        person(161, 270, scale: 1.48, coat: paint.cloth, hand: (45 + 3 * pick, -75 + 24 * pick))
        let y = 152 + 51 * pick
        oval(237, y, 20, 17, gold, width: 2)
        oval(243, y + 5, 12, 9, red.opacity(0.53), width: 0)
        polygon([(229, y - 14), (236, y - 20), (241, y - 15), (250, y - 17), (240, y - 10)], paint.cloth, width: 1)
    }

    private func lotusPod() {
        river()
        leaf(from: (122, 236), to: (49, 212), width: 37, color: paint.ground)
        leaf(from: (302, 263), to: (376, 243), width: 46, color: paint.ground)
        polygon([(326, 173), (458, 190), (458, 300), (346, 300), (318, 245)], paint.accent, width: 2)
        for plank in 0..<5 {
            let y = 184 + CGFloat(plank) * 22
            line([(333, y), (416, y + 10)], color: paint.ink.opacity(0.59), width: 1.3)
        }
        let pull = phase(0.16, 0.75)
        let grip = (274 - 20 * pull, 227 - 57 * pull)
        sleeve(from: (374, 143), to: grip, color: paint.light, width: 28)
        curve(grip, (255, 223 - 61 * pull), (224, 216 - 64 * pull), (205, 194 - 55 * pull),
              color: paint.ink, width: 5)
        let pod = at(204, 193 - 55 * pull, rotation: -0.24 - 0.32 * pull)
        pod.polygon([(-29, -7), (26, -7), (16, 16), (-12, 19)], paint.ground)
        pod.oval(-1, -7, 28, 12, paint.light, width: 1.5)
        for hole in 0..<6 {
            pod.oval(-19 + CGFloat(hole) * 7, -8 + CGFloat(hole % 2) * 5, 2.5, 1.8, paint.ink, width: 0)
        }
        oval(216, 201 + 56 * pull, 1.8, 3.7, paint.light, width: 1.1)
    }

    private func dewdrop() {
        hills()
        let tip = (279.0 + 16 * phase(), 186.0 - 22 * phase())
        leaf(from: (91, 254), to: tip, width: 54, color: paint.cloth)
        curve((94, 253), (197, 252), (250, 189), tip, color: paint.light.opacity(0.76), width: 1.5)
        let fall = phase(0.27, 0.76)
        sleeve(from: (359, 271), to: (282 + 14 * phase(), 221 + 9 * fall), color: paint.accent, width: 33)
        let x = tip.0 - 37 * (1 - fall)
        let y = tip.1 + 54 * fall
        oval(x, y, 7, 10, paint.sky, width: 1.6)
        oval(x - 2.4, y - 3.9, 2.3, 2.7, paint.light, width: 0)
    }

    private func chestnuts() {
        room(window: 31, table: 174)
        let spill = phase(0.26, 0.86)
        oval(241, 252, 91, 38, paint.accent)
        oval(240, 247, 85, 32, paint.light, width: 1)
        curve((159, 257), (193, 274), (290, 279), (323, 255), color: paint.ink.opacity(0.45), width: 1.1)
        let basket = at(137 + 21 * spill, 179 + 10 * spill, rotation: 0.49 * spill)
        basket.oval(0, 7, 58, 37, paint.cloth)
        basket.oval(0, 0, 53, 26, paint.ground)
        for nut in 0..<10 {
            let sx = CGFloat((nut * 23) % 71) - 33
            let sy = CGFloat((nut * 31) % 28) - 14
            let x = 138 + sx + CGFloat(nut + 4) * 9 * spill
            let y = 179 + sy + CGFloat(45 + 3 * nut) * spill
            oval(x, y, 8.5, 6.6, paint.accent, width: 1.5)
            oval(x - 1, y + 4, 5.8, 2.9, gold, width: 0)
        }
        sleeve(from: (64, 116), to: (93 + 20 * spill, 184 + 14 * spill), color: paint.cloth, width: 27)
        sleeve(from: (381, 255), to: (321, 255), color: paint.light, width: 27)
    }

    private func scarfAtDoor() {
        room(window: 32, table: 300)
        rect(231, 81, 96, 167, paint.ink, radius: 3)
        rect(237, 87, 83, 154, paint.sky, radius: 2)
        let open = phase(0.43, 0.83)
        polygon([(320, 87), (244 + 67 * open, 88 + 13 * open), (244 + 67 * open, 241), (320, 241)],
                paint.accent, width: 1.9)
        oval(256 + 58 * open, 172, 4, 4, gold)
        let tie = phase(0.12, 0.59)
        person(208, 276, scale: 1.46, coat: paint.cloth, hand: (33, -64 + 10 * open), cap: true)
        curve((188, 184), (184, 171 - 11 * tie), (225, 173 + 4 * tie), (228, 184), color: red, width: 9)
        curve((222, 182), (233, 192 + 19 * tie), (212, 207), (235 + 24 * open, 221 - 8 * open),
              color: red, width: 7)
    }

    private func frostedGlass() {
        room(window: 27, table: 300)
        rect(128, 76, 235, 172, paint.ink, radius: 4, width: 2)
        rect(138, 85, 215, 152, paint.light, radius: 2, width: 1.8)
        let wipe = phase(0.16, 0.83)
        let opening: CGFloat = 12 + 49 * wipe
        var glass = context
        var frost = Path(CGRect(x: 139, y: 86, width: 213, height: 150))
        frost.addEllipse(in: CGRect(x: 234 - opening, y: 165 - opening * 0.75,
                                    width: opening * 2, height: opening * 1.50))
        glass.clip(to: frost, style: FillStyle(eoFill: true))
        glass.fill(Path(CGRect(x: 139, y: 86, width: 213, height: 150)), with: .color(paint.sky))
        let crystals = Self(context: glass, paint: paint, progress: progress)
        for mark in 0..<24 {
            let x = CGFloat(mark * 53 % 199) + 146
            let y = CGFloat(mark * 71 % 136) + 91
            crystals.line([(x - 4, y - 6), (x, y), (x + 4, y + 5)], color: paint.light, width: 1.2)
            crystals.line([(x - 6, y + 3), (x + 5, y - 3)], color: paint.light.opacity(0.78), width: 1.0)
        }
        line([(245, 85), (245, 235)], color: paint.ink.opacity(0.37), width: 2.5)
        sleeve(from: (73, 285), to: (198 + 80 * wipe, 172 - 11 * sin(wipe * .pi)), color: paint.cloth, width: 42)
        oval(198 + 80 * wipe, 172 - 11 * sin(wipe * .pi), 16, 14, paint.accent, width: 1.8)
    }

    private func teaAtDoor() {
        room(window: 251, table: 300)
        rect(0, 100, 89, 175, paint.ink.opacity(0.52), width: 0)
        rect(82, 106, 12, 159, paint.accent)
        let pass = phase(0.12, 0.74)
        let x = 157 + 70 * pass
        sleeve(from: (57, 212), to: (139 + 70 * pass, 221), color: paint.accent, width: 37)
        sleeve(from: (330, 257), to: (284 - 42 * pass, 238 - 11 * pass), color: paint.cloth, width: 40)
        cup(x, 205, color: paint.light)
        steam(x, 195)
    }

    private func firstFlakes() {
        snowYard()
        person(157, 275, scale: 1.65, coat: paint.cloth, hand: (46, -53), cap: true)
        oval(230, 188, 12, 6, red, width: 1.5)
        snowflakes(count: 11)
        let fall = phase(0.08, 0.82)
        let x = 255 - 26 * fall
        let y = 125 + 59 * fall
        line([(x - 4, y), (x + 4, y)], color: paint.light, width: 1.6)
        line([(x, y - 4), (x, y + 4)], color: paint.light, width: 1.6)
        line([(x - 3, y - 3), (x + 3, y + 3)], color: paint.light, width: 1.4)
    }

    private func tangyuan() {
        room(window: 30, table: 245)
        let lift = phase(0.12, 0.76)
        oval(189, 267, 49, 11, paint.ink.opacity(0.20), width: 0)
        shape(paint.cloth) { path in
            path.move(to: CGPoint(x: 146, y: 236))
            path.addQuadCurve(to: CGPoint(x: 230, y: 236), control: CGPoint(x: 189, y: 219))
            path.addQuadCurve(to: CGPoint(x: 146, y: 236), control: CGPoint(x: 190, y: 298))
            path.closeSubpath()
        }
        oval(188, 234, 42, 12, paint.light)
        oval(188, 234, 35, 8.2, paint.accent, width: 0)
        for ball in 0..<4 {
            oval(163 + CGFloat(ball) * 15, 233 + CGFloat(ball % 2) * 3, 6.5, 5.3, paint.light, width: 1)
        }
        person(301, 276, scale: 1.23, facing: -1, coat: paint.accent, hand: (20, -29))
        let spoon = (191 + 63 * lift, 229 - 43 * lift)
        sleeve(from: (76, 170), to: (spoon.0 - 47, spoon.1 + 6), color: paint.cloth, width: 25)
        limb([(spoon.0 - 45, spoon.1 + 5), spoon], paint.light, width: 4.1)
        oval(spoon.0, spoon.1, 12, 5.2, paint.cloth, width: 1.2)
        oval(spoon.0, spoon.1 - 6, 7.1, 6.1, paint.light, width: 1.2)
        steam(spoon.0, spoon.1 - 14)
    }
}
