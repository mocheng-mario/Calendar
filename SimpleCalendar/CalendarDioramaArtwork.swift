import SwiftUI

struct CalendarDioramaArtwork {
    enum Subject: String, Decodable {
        case newYearClock, springLion, eveTable, lanternArch, qingmingPath, laborBench, dragonCanal, moonTea, nationalSquare
        case seedPot, rainGauge, insectLog, equinoxScale, grainRainBeds
        case summerKites, grainFullWheat, harvestShed, solsticeDial, minorHeatFan, majorHeatIce
        case autumnLeafPress, endHeatCurtain, whiteDewGlass, autumnEquinoxBasket, coldDewReeds, frostTiles
        case winterCoatRack, lightSnowCabin, heavySnowPlow, winterSolsticeDumplings, minorColdBrazier, majorColdIceCliffs

        var placement: CGFloat {
            switch self {
            case .equinoxScale, .eveTable, .dragonCanal, .grainRainBeds, .nationalSquare, .heavySnowPlow:
                return 0.52
            case .qingmingPath, .newYearClock, .seedPot, .summerKites, .solsticeDial, .whiteDewGlass,
                 .autumnLeafPress, .minorColdBrazier, .lightSnowCabin:
                return 0.34
            default:
                return 0.66
            }
        }
    }

    private let context: GraphicsContext
    private let origin: CGPoint
    private let scale: CGFloat
    private let surface: Color
    private let wood: Color
    private let pigment: Color
    private let accent: Color
    private let progress: CGFloat
    private var ease: CGFloat { 1 - (1 - progress) * (1 - progress) }

    static func draw(_ subject: Subject, in context: GraphicsContext, size: CGSize, colors: [Color], progress: CGFloat) {
        guard size.width > 0, size.height > 0, colors.count == 4, progress > 0 else { return }
        var drawing = context
        drawing.opacity *= Double(min(1, progress * 9))
        let artwork = Self(context: drawing, origin: CGPoint(x: size.width * subject.placement, y: size.height * 0.68),
                           scale: min(size.width, size.height) * 0.31,
                           surface: colors[0], wood: colors[1], pigment: colors[2], accent: colors[3], progress: progress)
        artwork.tray()
        switch subject {
        case .newYearClock: artwork.newYearClock()
        case .springLion: artwork.springLion()
        case .eveTable: artwork.eveTable()
        case .lanternArch: artwork.lanternArch()
        case .qingmingPath: artwork.qingmingPath()
        case .laborBench: artwork.laborBench()
        case .dragonCanal: artwork.dragonCanal()
        case .moonTea: artwork.moonTea()
        case .nationalSquare: artwork.nationalSquare()
        case .seedPot: artwork.seedPot()
        case .rainGauge: artwork.rainGauge()
        case .insectLog: artwork.insectLog()
        case .equinoxScale: artwork.equinoxScale()
        case .grainRainBeds: artwork.grainRainBeds()
        case .summerKites: artwork.summerKites()
        case .grainFullWheat: artwork.grainFullWheat()
        case .harvestShed: artwork.harvestShed()
        case .solsticeDial: artwork.solsticeDial()
        case .minorHeatFan: artwork.minorHeatFan()
        case .majorHeatIce: artwork.majorHeatIce()
        case .autumnLeafPress: artwork.autumnLeafPress()
        case .endHeatCurtain: artwork.endHeatCurtain()
        case .whiteDewGlass: artwork.whiteDewGlass()
        case .autumnEquinoxBasket: artwork.autumnEquinoxBasket()
        case .coldDewReeds: artwork.coldDewReeds()
        case .frostTiles: artwork.frostTiles()
        case .winterCoatRack: artwork.winterCoatRack()
        case .lightSnowCabin: artwork.lightSnowCabin()
        case .heavySnowPlow: artwork.heavySnowPlow()
        case .winterSolsticeDumplings: artwork.winterSolsticeDumplings()
        case .minorColdBrazier: artwork.minorColdBrazier()
        case .majorColdIceCliffs: artwork.majorColdIceCliffs()
        }
    }

    private func point(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat = 0) -> CGPoint {
        CGPoint(x: origin.x + (x - y) * scale, y: origin.y + ((x + y) * 0.46 - z) * scale)
    }

    private func offset(_ point: CGPoint, x: CGFloat = 0, y: CGFloat = 0) -> CGPoint {
        CGPoint(x: point.x + x * scale, y: point.y + y * scale)
    }

    private func face(_ vertices: [CGPoint], _ color: Color, alpha: Double = 0.74) {
        guard let first = vertices.first else { return }
        var path = Path()
        path.move(to: first)
        path.addLines(vertices)
        path.closeSubpath()
        context.fill(path, with: .color(color.opacity(alpha)))
    }

    private func line(_ vertices: [CGPoint], _ color: Color, width: CGFloat = 0.013, alpha: Double = 0.77) {
        guard let first = vertices.first else { return }
        var path = Path()
        path.move(to: first)
        path.addLines(vertices)
        context.stroke(path, with: .color(color.opacity(alpha)),
                       style: StrokeStyle(lineWidth: max(0.7, scale * width), lineCap: .round, lineJoin: .round))
    }

    private func arc(_ start: CGPoint, _ end: CGPoint, control: CGPoint, color: Color,
                     width: CGFloat = 0.013, alpha: Double = 0.73) {
        var path = Path()
        path.move(to: start)
        path.addQuadCurve(to: end, control: control)
        context.stroke(path, with: .color(color.opacity(alpha)),
                       style: StrokeStyle(lineWidth: max(0.7, scale * width), lineCap: .round))
    }

    private func disc(_ center: CGPoint, _ radius: CGFloat, _ color: Color, height: CGFloat = 1, alpha: Double = 0.75) {
        let width = scale * radius
        let depth = width * height
        let rect = CGRect(x: center.x - width, y: center.y - depth, width: width * 2, height: depth * 2)
        context.fill(Path(ellipseIn: rect), with: .color(color.opacity(alpha)))
    }

    private func block(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat = 0, width: CGFloat, depth: CGFloat, height: CGFloat,
                       color: Color, alpha: Double = 0.73) {
        let a = point(x, y, z + height)
        let b = point(x + width, y, z + height)
        let c = point(x + width, y + depth, z + height)
        let d = point(x, y + depth, z + height)
        let foot = point(x + width, y + depth, z)
        face([b, c, foot, point(x + width, y, z)], color, alpha: alpha * 0.77)
        face([c, d, point(x, y + depth, z), foot], color, alpha: alpha * 0.59)
        face([a, b, c, d], color, alpha: alpha)
        line([d, a, b], .white, width: 0.007, alpha: 0.25 * alpha)
    }

    private func tray() {
        disc(offset(origin, y: 0.24), 1.19, .black, height: 0.19, alpha: 0.095)
        block(-0.57, -0.48, -0.12, width: 1.14, depth: 0.96, height: 0.12, color: wood, alpha: 0.64)
        face([point(-0.55, -0.46), point(0.55, -0.46), point(0.55, 0.46), point(-0.55, 0.46)], surface, alpha: 0.77)
        for index in 0..<4 {
            let grain = -0.35 + 0.21 * CGFloat(index)
            line([point(-0.51, grain), point(0.49, grain)], wood, width: 0.006, alpha: 0.22)
        }
    }

    private func steam(from center: CGPoint, strands: Int) {
        for index in 0..<strands {
            let x = (CGFloat(index) - CGFloat(strands - 1) / 2) * 0.057
            let height = (0.11 + 0.09 * ease) * (1 - 0.10 * CGFloat(index % 2))
            let drift = 0.036 * sin(.pi * (ease + CGFloat(index) * 0.38))
            arc(offset(center, x: x), offset(center, x: x + drift, y: -height),
                control: offset(center, x: x - 0.051 - drift, y: -height * 0.55),
                color: accent, width: 0.012, alpha: 0.51)
        }
    }
}

private extension CalendarDioramaArtwork {
    func newYearClock() {
        block(-0.34, -0.21, width: 0.67, depth: 0.34, height: 0.076, color: wood)
        let center = point(-0.03, 0, 0.37)
        let radius: CGFloat = 0.277
        disc(offset(center, x: 0.024, y: 0.023), radius, wood)
        disc(center, radius, pigment)
        disc(center, 0.234, surface)
        for hour in 0..<12 {
            let angle = CGFloat(hour) * .pi / 6
            let mark = offset(center, x: cos(angle) * 0.192, y: sin(angle) * 0.192)
            disc(mark, hour.isMultiple(of: 3) ? 0.015 : 0.009, wood)
        }
        let sweep = -(.pi / 2 + .pi * 1.48 * (1 - ease))
        line([center, offset(center, x: cos(sweep) * 0.169, y: sin(sweep) * 0.169)], accent, width: 0.018)
        line([center, offset(center, x: 0.006, y: -0.116)], wood, width: 0.025)
        disc(center, 0.025, accent)
        block(0.24, -0.28, width: 0.18, depth: 0.14, height: 0.09 * ease, color: accent)
    }

    func springLion() {
        let x = -0.32 + ease * 0.36
        let step = 0.08 + 0.10 * abs(sin(progress * .pi * 3))
        block(-0.39, -0.17, width: 0.73, depth: 0.37, height: 0.08, color: wood)
        for index in 0..<3 {
            let part = CGFloat(index)
            let cloth = point(x + part * 0.11, 0.05, 0.22 + step + part * 0.027)
            disc(cloth, (0.12 + part * 0.014), index.isMultiple(of: 2) ? pigment : accent, height: 0.84)
        }
        let head = point(x + 0.32, 0.025, 0.35 + step)
        disc(head, 0.174, pigment, height: 0.79)
        for direction in [-1, 1] {
            let sign = CGFloat(direction)
            disc(offset(head, x: sign * 0.122, y: -0.097), 0.053, accent)
            let eye = offset(head, x: sign * 0.068, y: -0.016)
            disc(eye, 0.039, surface)
            disc(offset(eye, x: 0.011, y: 0.006), 0.019, wood)
        }
        disc(offset(head, y: 0.072), 0.089, accent, height: 0.43)
        disc(offset(head, y: 0.041), 0.037, wood, height: 0.53)
        block(0.31, -0.34, width: 0.15, depth: 0.15, height: 0.14, color: accent)
        disc(point(0.385, -0.265, 0.151), 0.109, surface, height: 0.42)
    }

    func eveTable() {
        let chairs: [(CGFloat, CGFloat)] = [(-0.35, -0.02), (-0.02, -0.33), (0.31, 0.06), (0.02, 0.31)]
        for (x, y) in chairs {
            block(x - 0.063, y - 0.06, width: 0.126, depth: 0.12, height: 0.09, color: wood)
        }
        block(-0.062, -0.062, width: 0.125, depth: 0.125, height: 0.23, color: wood)
        let table = point(0, 0, 0.248)
        disc(offset(table, y: 0.036), 0.376, wood, height: 0.49)
        disc(table, 0.376, pigment, height: 0.49)
        dish(table, radius: 0.115, color: accent)
        for index in 0..<4 {
            let angle = .pi * (CGFloat(index) * 0.5 + 0.14)
            let place = offset(table, x: cos(angle) * 0.247, y: sin(angle) * 0.10)
            dish(place, radius: 0.063, color: surface)
            line([offset(place, x: 0.075, y: -0.025), offset(place, x: 0.075, y: 0.025)], accent, width: 0.009)
        }
        steam(from: offset(table, y: -0.095), strands: 3)
    }

    func lanternArch() {
        let left = point(-0.38, -0.20)
        let right = point(0.35, -0.20)
        let topLeft = point(-0.38, -0.20, 0.52)
        let topRight = point(0.35, -0.20, 0.61)
        line([left, topLeft, topRight, right], wood, width: 0.043)
        line([offset(topLeft, x: -0.07), offset(topRight, x: 0.07)], pigment, width: 0.038)
        for index in 0..<4 {
            let x = -0.29 + CGFloat(index) * 0.18
            let fall = 0.07 + ease * (0.06 + CGFloat(index % 2) * 0.044)
            let hook = point(x, -0.20, 0.54)
            let lantern = offset(hook, x: 0.018 * sin(.pi * (ease + CGFloat(index) * 0.3)), y: fall)
            line([hook, lantern, offset(lantern, y: 0.12)], wood, width: 0.011)
            disc(lantern, 0.066, pigment, height: 1.08)
            disc(lantern, 0.028, accent, height: 1.75)
        }
        for index in 0..<3 {
            block(-0.21 + CGFloat(index) * 0.15, 0.20, width: 0.12, depth: 0.10, height: 0.027, color: accent)
        }
    }

    func qingmingPath() {
        face([point(-0.45, -0.11), point(0.46, -0.11), point(0.46, 0.16), point(-0.45, 0.16)], accent, alpha: 0.49)
        for index in 0..<5 {
            let y = -0.28 + CGFloat(index) * 0.14
            let rise = 0.09 - 0.02 * CGFloat(abs(2 - index))
            block(-0.08, y, width: 0.23, depth: 0.138, height: rise, color: surface)
        }
        let trunk = point(-0.30, -0.27)
        let apex = point(-0.30, -0.27, 0.57)
        arc(trunk, apex, control: offset(trunk, x: 0.083, y: -0.37), color: wood, width: 0.034)
        for branch in 0..<6 {
            let x = -0.25 + CGFloat(branch) * 0.092
            let sway = 0.033 * sin(ease * .pi + CGFloat(branch))
            arc(apex, offset(apex, x: x + sway, y: 0.32), control: offset(apex, x: x, y: -0.12),
                color: pigment, width: 0.014, alpha: 0.66)
        }
    }

    func laborBench() {
        for x: CGFloat in [-0.31, 0.25] {
            block(x, 0.12, width: 0.083, depth: 0.089, height: 0.28, color: wood)
        }
        block(-0.38, -0.18, 0.28, width: 0.76, depth: 0.40, height: 0.06, color: wood)
        block(-0.29, -0.10, 0.35, width: 0.25, depth: 0.20, height: 0.15, color: pigment)
        let bolt = point(-0.03, -0.013, 0.42)
        line([bolt, offset(bolt, x: 0.09 + 0.055 * ease)], accent, width: 0.034)
        let handle = offset(bolt, x: 0.09 + ease * 0.055)
        line([offset(handle, x: 0.10 * cos(progress * .pi), y: -0.09),
              offset(handle, x: -0.10 * cos(progress * .pi), y: 0.09)], wood, width: 0.024)
        block(0.15, -0.10, 0.34, width: 0.19, depth: 0.20, height: 0.038, color: surface)
    }

    func dragonCanal() {
        face([point(-0.5, -0.24), point(0.50, -0.24), point(0.50, 0.24), point(-0.5, 0.24)], pigment, alpha: 0.55)
        for y: CGFloat in [-0.29, 0.24] {
            block(-0.51, y, width: 1.02, depth: 0.065, height: 0.054, color: wood)
        }
        let x = -0.30 + 0.47 * ease
        let front = point(x + 0.33, 0.03, 0.16)
        let stern = point(x - 0.28, 0.02, 0.073)
        let belly = point(x + 0.13, 0.11, 0.031)
        face([stern, point(x + 0.12, -0.12, 0.11), front, belly], accent)
        line([belly, front, offset(front, y: -0.097), offset(front, x: 0.053, y: -0.104)], wood, width: 0.026)
        disc(offset(front, x: 0.034, y: -0.105), 0.024, accent)
        for index in 0..<4 {
            let rider = x - 0.15 + CGFloat(index) * 0.105
            disc(point(rider, -0.034, 0.17), 0.039, surface)
            let sweep = 0.03 + 0.045 * sin(progress * .pi * 4 + CGFloat(index) * 0.25)
            line([point(rider, -0.03, 0.11), point(rider - sweep, 0.22, 0.024)], wood, width: 0.016)
        }
        arc(point(x - 0.44, 0.13), point(x - 0.19, 0.10), control: point(x - 0.37, 0.19), color: surface, alpha: 0.62)
    }

    func moonTea() {
        let moon = point(0.12, -0.31, 0.52 + ease * 0.27)
        disc(moon, 0.221, accent, alpha: 0.54)
        disc(offset(moon, x: -0.056, y: -0.043), 0.057, surface, alpha: 0.27)
        block(-0.37, -0.12, width: 0.69, depth: 0.38, height: 0.09, color: wood)
        let teapot = point(-0.16, -0.015, 0.251)
        disc(teapot, 0.142, pigment, height: 0.76)
        arc(offset(teapot, x: -0.10, y: -0.048), offset(teapot, x: -0.10, y: 0.053),
            control: offset(teapot, x: -0.29, y: 0.012), color: pigment, width: 0.024)
        face([offset(teapot, x: 0.094), offset(teapot, x: 0.20, y: -0.077), offset(teapot, x: 0.139, y: 0.045)], pigment)
        disc(offset(teapot, y: -0.11), 0.031, accent)
        let cake = point(0.17, 0.06, 0.158)
        dish(cake, radius: 0.11, color: accent)
        for index in 0..<4 {
            let angle = CGFloat(index) * .pi * 0.5
            disc(offset(cake, x: cos(angle) * 0.036, y: sin(angle) * 0.016), 0.018, wood, height: 0.5, alpha: 0.57)
        }
    }

    func nationalSquare() {
        for index in 0..<3 {
            let inset = CGFloat(index) * 0.08
            block(-0.35 + inset, -0.24 + inset, CGFloat(index) * 0.044,
                  width: 0.70 - 2 * inset, depth: 0.48 - 2 * inset, height: 0.044, color: wood)
        }
        for (index, x) in [CGFloat(-0.23), 0, 0.23].enumerated() {
            let height = index == 1 ? 0.73 : 0.53
            line([point(x, -0.11, 0.13), point(x, -0.11, height)], wood, width: 0.022)
            let raised = point(x, -0.11, 0.23 + (height - 0.23) * ease)
            let span = index == 1 ? CGFloat(0.23) : 0.16
            face([raised, offset(raised, x: span, y: -0.034), offset(raised, x: span * 0.83, y: 0.08),
                  offset(raised, y: 0.101)], index == 1 ? pigment : accent)
        }
    }

    func dish(_ center: CGPoint, radius: CGFloat, color: Color) {
        disc(offset(center, y: 0.018), radius, wood, height: 0.48)
        disc(center, radius, color, height: 0.48)
        disc(center, radius * 0.66, surface, height: 0.39, alpha: 0.63)
    }
}

private extension CalendarDioramaArtwork {
    func seedPot() {
        let rim = point(-0.09, 0.04, 0.22)
        let foot = offset(rim, y: 0.18)
        face([offset(rim, x: -0.238), offset(rim, x: 0.238), offset(foot, x: 0.156), offset(foot, x: -0.156)], wood)
        disc(rim, 0.257, pigment, height: 0.44)
        disc(rim, 0.193, wood, height: 0.35)
        shoot(from: rim, height: 0.38 * ease)
        block(0.26, -0.24, width: 0.11, depth: 0.14, height: 0.073, color: accent)
    }

    func rainGauge() {
        let foot = point(-0.03, -0.03, 0.038)
        let cap = offset(foot, y: -0.57)
        disc(foot, 0.24, wood, height: 0.40)
        face([offset(foot, x: -0.15), offset(foot, x: 0.15), offset(cap, x: 0.15), offset(cap, x: -0.15)], surface, alpha: 0.34)
        let water = offset(foot, y: -(0.09 + ease * 0.30))
        face([offset(foot, x: -0.144), offset(foot, x: 0.144), offset(water, x: 0.144), offset(water, x: -0.144)], pigment, alpha: 0.52)
        disc(water, 0.143, accent, height: 0.26, alpha: 0.67)
        line([offset(cap, x: -0.15), offset(foot, x: -0.15), offset(foot, x: 0.15), offset(cap, x: 0.15)], wood)
        disc(cap, 0.15, pigment, height: 0.23, alpha: 0.69)
        for measure in 0..<4 {
            let mark = offset(foot, x: 0.081, y: -0.107 - 0.105 * CGFloat(measure))
            line([mark, offset(mark, x: 0.064)], wood, width: 0.009)
        }
        for index in 0..<3 {
            let drop = offset(cap, x: CGFloat(index - 1) * 0.092, y: -0.27 + 0.20 * ease + CGFloat(index) * 0.037)
            disc(drop, 0.017, accent, height: 1.7)
        }
    }

    func insectLog() {
        let left = point(-0.35, 0.08, 0.12)
        let right = point(0.30, 0.08, 0.12)
        face([offset(left, y: -0.125), offset(right, y: -0.125), offset(right, y: 0.125), offset(left, y: 0.125)], wood)
        disc(left, 0.126, pigment, height: 0.92)
        disc(right, 0.127, accent, height: 0.92)
        disc(right, 0.082, wood, height: 0.87)
        disc(right, 0.048, surface, height: 0.86)
        let bug = point(-0.20 + 0.38 * ease, -0.07, 0.34)
        disc(bug, 0.073, pigment, height: 0.62)
        disc(offset(bug, x: 0.075, y: -0.021), 0.041, wood)
        for index in 0..<3 {
            let leg = offset(bug, x: -0.045 + CGFloat(index) * 0.034)
            let step = 0.026 * sin(progress * .pi * 4 + CGFloat(index))
            line([offset(leg, x: -0.028, y: -0.07 - step), leg, offset(leg, x: 0.027, y: 0.068 + step)], wood, width: 0.012)
        }
    }

    func equinoxScale() {
        block(-0.13, -0.13, width: 0.26, depth: 0.26, height: 0.075, color: wood)
        let center = point(0, 0, 0.48)
        line([point(0, 0, 0.07), center], wood, width: 0.043)
        let tilt = 0.16 * (1 - ease)
        let left = offset(center, x: -0.37, y: tilt)
        let right = offset(center, x: 0.37, y: -tilt)
        line([left, right], accent, width: 0.029)
        disc(center, 0.033, pigment)
        for (tip, color) in [(left, pigment), (right, accent)] {
            let pan = offset(tip, y: 0.22)
            line([offset(pan, x: -0.13), tip, offset(pan, x: 0.13)], wood, width: 0.011)
            dish(pan, radius: 0.135, color: color)
            disc(offset(pan, y: -0.032), 0.044, color)
        }
    }

    func grainRainBeds() {
        for row in 0..<3 {
            let x = -0.45 + CGFloat(row) * 0.29
            block(x, -0.31, width: 0.21, depth: 0.66, height: 0.052, color: wood)
            for seed in 0..<3 {
                let y = -0.20 + CGFloat(seed) * 0.22
                shoot(from: point(x + 0.105, y, 0.060), height: (0.09 + 0.028 * CGFloat(seed)) * ease)
            }
        }
        let shower = point(0.40, -0.26, 0.40)
        for index in 0..<5 {
            let drop = offset(shower, x: -0.24 + CGFloat(index) * 0.049, y: 0.01 + ease * 0.23 + CGFloat(index) * 0.011)
            line([offset(drop, x: 0.016, y: -0.062), drop], accent, width: 0.011, alpha: 0.62)
        }
    }

    func summerKites() {
        for index in 0..<2 {
            let x = -0.25 + CGFloat(index) * 0.45
            let spool = point(x, 0.14, 0.045)
            disc(spool, 0.065, wood, height: 0.41)
            let center = offset(spool, x: 0.10 + 0.13 * ease, y: -0.23 - 0.44 * ease + 0.10 * CGFloat(index))
            arc(spool, center, control: offset(spool, x: 0.26, y: -0.26), color: wood, width: 0.008)
            let left = offset(center, x: -0.111, y: -0.023)
            let top = offset(center, x: 0.027, y: -0.126)
            let right = offset(center, x: 0.105, y: -0.005)
            let foot = offset(center, x: -0.021, y: 0.112)
            face([left, top, right, foot], index == 0 ? pigment : accent)
            line([left, right], surface, width: 0.012)
            line([top, foot, offset(foot, x: 0.09 * ease, y: 0.12), offset(foot, x: 0.025, y: 0.19)], accent, width: 0.013)
        }
    }

    func grainFullWheat() {
        block(-0.40, -0.22, width: 0.77, depth: 0.49, height: 0.055, color: wood)
        for index in 0..<7 {
            let base = point(-0.34 + CGFloat(index) * 0.10, -0.09 + 0.14 * CGFloat(index % 2), 0.06)
            let height = (0.20 + CGFloat(index % 3) * 0.058) * ease
            let tip = offset(base, x: 0.07 * sin(.pi * ease + CGFloat(index) * 0.44), y: -height)
            arc(base, tip, control: offset(base, y: -height * 0.63), color: pigment, width: 0.012)
            for seed in 0..<3 {
                let grain = offset(tip, x: seed.isMultiple(of: 2) ? -0.020 : 0.020, y: CGFloat(seed) * 0.035)
                disc(grain, 0.023 * ease, accent, height: 1.36)
            }
        }
    }

    func harvestShed() {
        shed(at: 0.12, y: -0.24, tint: pigment)
        block(-0.35, 0.14, width: 0.42, depth: 0.24, height: 0.041, color: wood)
        for index in 0..<3 {
            let x = -0.40 + CGFloat(index) * 0.17 + ease * 0.13
            block(x, 0.14, 0.045, width: 0.14, depth: 0.16, height: 0.095, color: accent)
            let strap = point(x + 0.074, 0.14, 0.146)
            line([strap, point(x + 0.074, 0.30, 0.146), point(x + 0.074, 0.30, 0.048)], wood, width: 0.012)
        }
    }

    func solsticeDial() {
        let center = point(0, 0, 0.057)
        disc(offset(center, y: 0.033), 0.385, wood, height: 0.50)
        disc(center, 0.385, surface, height: 0.50)
        for index in 0..<9 {
            let angle = CGFloat(index) * .pi / 4
            let start = offset(center, x: cos(angle) * 0.31, y: sin(angle) * 0.153)
            line([start, offset(center, x: cos(angle) * 0.34, y: sin(angle) * 0.167)], pigment, width: 0.011)
        }
        let position = -.pi * (0.74 - 0.72 * ease)
        let shadow = offset(center, x: cos(position) * 0.33, y: sin(position) * 0.16)
        face([offset(center, x: -0.04), shadow, offset(center, y: 0.039)], wood, alpha: 0.59)
        face([offset(center, x: -0.039), offset(center, x: 0.16), offset(center, x: 0.015, y: -0.27)], pigment)
        disc(point(-0.29, -0.23, 0.46), 0.101, accent, alpha: 0.69)
    }

    func minorHeatFan() {
        let foot = point(0.02, 0.02, 0.062)
        let center = point(0.02, 0.02, 0.41)
        disc(foot, 0.221, wood, height: 0.42)
        line([foot, center], wood, width: 0.043)
        disc(center, 0.254, pigment, alpha: 0.50)
        disc(center, 0.217, surface, alpha: 0.73)
        for index in 0..<3 {
            let angle = CGFloat(index) * 2 * .pi / 3 + progress * 4 * .pi
            let tip = offset(center, x: cos(angle) * 0.17, y: sin(angle) * 0.17)
            disc(tip, 0.057, accent)
            line([center, tip], accent, width: 0.052)
        }
        disc(center, 0.049, pigment)
    }

    func majorHeatIce() {
        let center = point(-0.02, 0.04, 0.127)
        disc(offset(center, y: 0.079), 0.244, wood, height: 0.51)
        disc(center, 0.307, pigment, height: 0.54)
        disc(center, 0.260, accent, height: 0.44)
        for index in 0..<4 {
            let x = -0.18 + CGFloat(index % 2) * 0.16
            let y = -0.13 + CGFloat(index / 2) * 0.12
            block(x, y, 0.10 + (1 - ease) * 0.28 + CGFloat(index % 2) * (1 - ease) * 0.065,
                  width: 0.15, depth: 0.13, height: 0.105, color: surface)
        }
        let straw = offset(center, x: 0.213, y: -0.14)
        line([offset(center, x: 0.085), straw, offset(straw, x: 0.088, y: -0.010)], wood, width: 0.017)
    }

    func shoot(from origin: CGPoint, height: CGFloat) {
        let tip = offset(origin, y: -height)
        line([origin, tip], pigment, width: 0.019)
        let left = offset(tip, x: -0.37 * height, y: -0.14 * height)
        let right = offset(tip, x: 0.38 * height, y: -0.29 * height)
        face([offset(tip, y: 0.29 * height), left, offset(left, x: 0.31 * height, y: -0.07 * height), tip], pigment)
        face([offset(tip, y: 0.10 * height), right, offset(right, y: 0.18 * height), tip], accent)
    }

    func shed(at x: CGFloat, y: CGFloat, tint: Color) {
        block(x - 0.20, y - 0.13, width: 0.40, depth: 0.28, height: 0.24, color: wood)
        let back = point(x - 0.24, y - 0.15, 0.235)
        let ridge = point(x, y - 0.15, 0.405)
        let edge = point(x + 0.24, y - 0.15, 0.235)
        let frontRidge = point(x, y + 0.19, 0.405)
        let front = point(x + 0.24, y + 0.19, 0.235)
        face([ridge, edge, front, frontRidge], tint)
        face([back, ridge, frontRidge, point(x - 0.24, y + 0.19, 0.235)], tint, alpha: 0.51)
        face([frontRidge, front, point(x - 0.24, y + 0.19, 0.235)], tint, alpha: 0.64)
        block(x - 0.06, y + 0.145, width: 0.12, depth: 0.023, height: 0.139, color: accent)
    }
}

private extension CalendarDioramaArtwork {
    func autumnLeafPress() {
        block(-0.32, -0.23, width: 0.65, depth: 0.44, height: 0.056, color: wood)
        block(-0.27, -0.19, 0.056, width: 0.56, depth: 0.35, height: 0.041, color: surface)
        let leaf = point(-0.04, -0.02, 0.106)
        autumnLeaf(at: leaf, radius: 0.17, color: pigment)
        for x: CGFloat in [-0.29, 0.29] {
            line([point(x, -0.20), point(x, -0.20, 0.51)], wood, width: 0.024)
        }
        let lowered = 0.13 + (1 - ease) * 0.32
        block(-0.34, -0.25, lowered, width: 0.68, depth: 0.14, height: 0.063, color: accent)
        line([point(0, -0.18, lowered + 0.067), point(0, -0.18, 0.56)], wood, width: 0.023)
        line([point(-0.113, -0.18, 0.56), point(0.114, -0.18, 0.56)], pigment, width: 0.032)
    }

    func endHeatCurtain() {
        let x: CGFloat = -0.19
        line([point(x, -0.22), point(x, -0.22, 0.62), point(x, 0.32, 0.62), point(x, 0.32)], wood, width: 0.039)
        for index in 0..<8 {
            let y = -0.194 + CGFloat(index) * 0.068
            let top = point(x, y, 0.604)
            let lift = 0.13 * ease * (0.64 + 0.34 * sin(CGFloat(index) * 0.71 + progress * .pi))
            let bottom = point(x + lift, y + 0.065 * ease, 0.20 + lift)
            line([top, bottom], index.isMultiple(of: 2) ? pigment : accent, width: 0.032)
        }
        let breeze = point(0.16, -0.24, 0.29)
        arc(breeze, offset(breeze, x: 0.29 * ease, y: -0.02), control: offset(breeze, x: 0.16 * ease, y: -0.08),
            color: accent, width: 0.010, alpha: 0.57)
    }

    func whiteDewGlass() {
        block(-0.38, -0.22, width: 0.76, depth: 0.43, height: 0.038, color: pigment, alpha: 0.42)
        let foliage = point(0.02, 0.04, 0.079)
        face([offset(foliage, x: -0.30, y: 0.023), offset(foliage, x: -0.06, y: -0.15),
              offset(foliage, x: 0.275, y: -0.053), offset(foliage, x: 0.10, y: 0.107)], pigment)
        line([offset(foliage, x: -0.26), offset(foliage, x: 0.22, y: -0.05)], surface, width: 0.012)
        for index in 0..<4 {
            let location = offset(foliage, x: CGFloat(index) * 0.10 - 0.14, y: -0.04 - 0.021 * CGFloat(index % 2))
            let radius = (0.028 + 0.013 * CGFloat(index % 3)) * ease
            disc(location, radius, accent, alpha: 0.63)
            disc(offset(location, x: -0.23 * radius, y: -0.23 * radius), radius * 0.32, surface)
        }
        let bead = offset(foliage, x: 0.25, y: 0.087 + 0.04 * ease)
        disc(bead, 0.023 * ease, accent, height: 1.13)
    }

    func autumnEquinoxBasket() {
        for index in 0..<2 {
            let x = -0.24 + 0.45 * CGFloat(index)
            let basket = point(x, 0.03, 0.12)
            disc(offset(basket, y: 0.044), 0.185, wood, height: 0.50)
            disc(basket, 0.201, pigment, height: 0.46)
            arc(offset(basket, x: -0.156), offset(basket, x: 0.155),
                control: offset(basket, y: -0.28), color: wood, width: 0.017)
            for fruit in 0..<3 {
                let fraction = min(1, ease * 1.35 - 0.13 * CGFloat(fruit))
                let fall = max(0, 1 - fraction) * 0.27
                let position = offset(basket, x: (CGFloat(fruit) - 1) * 0.090, y: -0.037 - fall)
                disc(position, 0.054, index == 0 ? accent : surface)
                line([offset(position, y: -0.058), offset(position, x: 0.020, y: -0.081)], wood, width: 0.008)
            }
        }
    }

    func coldDewReeds() {
        face([point(-0.45, -0.31), point(0.29, -0.31), point(0.37, 0.37), point(-0.48, 0.37)], pigment, alpha: 0.33)
        for index in 0..<6 {
            let x = -0.30 + CGFloat(index) * 0.111
            let base = point(x, -0.08 + CGFloat(index % 2) * 0.16)
            let height = 0.24 + 0.061 * CGFloat(index % 4)
            let drift = 0.08 + 0.09 * ease
            let tip = offset(base, x: drift, y: -height)
            arc(base, tip, control: offset(base, x: -0.048, y: -height * 0.57), color: wood, width: 0.015)
            disc(tip, 0.023, accent, height: 2.0)
            let droplet = offset(tip, x: -0.023, y: 0.07 + 0.037 * ease)
            disc(droplet, 0.015 * ease, surface, height: 1.6)
        }
    }

    func frostTiles() {
        for row in 0..<3 {
            for column in 0..<3 {
                let x = -0.36 + CGFloat(column) * 0.244
                let y = -0.29 + CGFloat(row) * 0.20
                block(x, y, width: 0.223, depth: 0.183, height: 0.038, color: wood, alpha: 0.58)
                let spread = max(0, (ease - CGFloat(row + column) * 0.10) / 0.60)
                let center = point(x + 0.10, y + 0.085, 0.045)
                let radius = 0.068 * min(1, spread)
                if radius > 0 {
                    disc(center, radius, surface, height: 0.53, alpha: 0.62)
                    crystal(at: center, radius: radius * 0.80, color: accent)
                }
            }
        }
    }

    func winterCoatRack() {
        let post = point(-0.25, -0.18)
        let tip = point(-0.25, -0.18, 0.68)
        let end = point(0.26, -0.18, 0.62)
        line([post, tip, end, point(0.26, -0.18)], wood, width: 0.041)
        for index in 0..<2 {
            let hook = point(-0.12 + CGFloat(index) * 0.24, -0.18, 0.66 - CGFloat(index) * 0.028)
            let shoulder = offset(hook, x: 0.032 * sin(progress * .pi) * CGFloat(index + 1), y: 0.132)
            let hem = offset(shoulder, y: 0.17 + ease * 0.16)
            line([hook, shoulder], wood, width: 0.011)
            face([offset(shoulder, x: -0.104), offset(shoulder, x: 0.10), offset(hem, x: 0.13),
                  offset(hem, x: -0.124)], index == 0 ? pigment : accent)
            line([offset(shoulder, y: 0.01), hem], surface, width: 0.009)
        }
        block(-0.19, 0.19, width: 0.25, depth: 0.15, height: 0.065, color: pigment)
    }

    func lightSnowCabin() {
        shed(at: 0.01, y: -0.26, tint: pigment)
        let ridge = point(0.01, -0.40, 0.419)
        line([ridge, point(0.01, -0.078, 0.419)], surface, width: 0.034)
        line([point(0.01, -0.085, 0.414), point(0.23, -0.085, 0.256)], surface, width: 0.032)
        for index in 0..<7 {
            let x = CGFloat(index % 4) * 0.14 - 0.27
            let y = 0.05 + CGFloat(index / 4) * 0.19
            let fall = (1 - ease) * (0.31 + CGFloat(index % 3) * 0.07)
            disc(point(x, y, fall + 0.013), 0.024, surface, height: 0.67, alpha: 0.66)
        }
        block(-0.32, 0.18, width: 0.13, depth: 0.12, height: 0.068, color: accent)
    }

    func heavySnowPlow() {
        face([point(-0.54, -0.17), point(0.54, -0.17), point(0.54, 0.17), point(-0.54, 0.17)], surface, alpha: 0.62)
        let x = -0.42 + 0.69 * ease
        face([point(-0.54, -0.139, 0.014), point(x, -0.139, 0.014), point(x, 0.135, 0.014), point(-0.54, 0.135, 0.014)], wood, alpha: 0.56)
        block(x - 0.17, -0.105, width: 0.24, depth: 0.20, height: 0.098, color: pigment)
        block(x - 0.143, -0.096, 0.097, width: 0.135, depth: 0.16, height: 0.115, color: accent)
        let blade = point(x + 0.096, 0, 0.073)
        face([offset(blade, x: -0.07, y: -0.04), offset(blade, x: 0.096, y: -0.056),
              offset(blade, x: 0.073, y: 0.052)], pigment)
        for index in 0..<5 {
            let y = 0.21 + CGFloat(index % 2) * 0.088
            disc(point(x - 0.16 + CGFloat(index) * 0.07, y), 0.049, surface, height: 0.59, alpha: 0.61)
        }
    }

    func winterSolsticeDumplings() {
        let center = point(0.04, -0.03, 0.15)
        disc(offset(center, y: 0.065), 0.38, wood, height: 0.48)
        disc(center, 0.376, accent, height: 0.47)
        disc(center, 0.318, pigment, height: 0.43)
        for index in 0..<5 {
            let angle = CGFloat(index) * (.pi * 2 / 5) + .pi / 9
            let pos = offset(center, x: cos(angle) * 0.216, y: sin(angle) * 0.095)
            disc(pos, 0.077, surface, height: 0.56)
            arc(offset(pos, x: -0.061, y: 0.006), offset(pos, x: 0.060, y: 0.008),
                control: offset(pos, y: -0.099), color: wood, width: 0.008, alpha: 0.55)
        }
        steam(from: offset(center, y: -0.065), strands: 4)
    }

    func minorColdBrazier() {
        let center = point(-0.01, 0, 0.16)
        disc(offset(center, y: 0.073), 0.24, wood, height: 0.51)
        disc(center, 0.284, pigment, height: 0.44)
        disc(center, 0.215, wood, height: 0.38)
        for index in 0..<5 {
            let angle = 2 * .pi * CGFloat(index) / 5
            let coal = offset(center, x: cos(angle) * 0.126, y: sin(angle) * 0.047)
            let heat = 0.26 + 0.63 * ease
            disc(coal, 0.053, accent, height: 0.58, alpha: Double(heat))
            disc(coal, 0.022 * ease, surface, height: 0.59, alpha: Double(heat))
        }
        steam(from: offset(center, y: -0.026), strands: 2)
        line([point(0.32, -0.19, 0.042), point(0.41, 0.16, 0.035)], pigment, width: 0.018)
    }

    func majorColdIceCliffs() {
        for index in 0..<5 {
            let x = -0.44 + CGFloat(index) * 0.188
            let y = -0.17 + (index.isMultiple(of: 2) ? -0.055 : 0.092)
            let height = (0.23 + 0.082 * CGFloat(index % 3)) * ease
            let peak = point(x + 0.026, y + 0.028, height)
            let left = point(x - 0.091, y + 0.13)
            let right = point(x + 0.093, y + 0.13)
            let rear = point(x + 0.087, y - 0.095)
            face([peak, left, right], pigment)
            face([peak, right, rear], accent, alpha: 0.62)
            line([left, peak, rear], surface, width: 0.011, alpha: 0.71)
        }
        line([point(-0.43, 0.26), point(-0.28, 0.16), point(-0.03, 0.25), point(0.13, 0.13), point(0.37, 0.22)],
             accent, width: 0.014, alpha: 0.60)
    }

    func autumnLeaf(at center: CGPoint, radius: CGFloat, color: Color) {
        let leaf: [(CGFloat, CGFloat)] = [(0, -1), (0.23, -0.27), (0.94, -0.35), (0.50, 0.16),
                                        (0.72, 0.47), (0.14, 0.47), (0, 0.79), (-0.14, 0.47),
                                        (-0.72, 0.47), (-0.50, 0.16), (-0.94, -0.35), (-0.23, -0.27)]
        face(leaf.map { offset(center, x: $0.0 * radius, y: $0.1 * radius) }, color)
        line([offset(center, y: -radius * 0.8), offset(center, y: radius)], wood, width: 0.011)
    }

    func crystal(at center: CGPoint, radius: CGFloat, color: Color) {
        for axis in 0..<3 {
            let angle = CGFloat(axis) * .pi / 3
            let dx = cos(angle) * radius
            let dy = sin(angle) * radius
            line([offset(center, x: -dx, y: -dy), offset(center, x: dx, y: dy)], color, width: 0.011)
        }
    }
}
