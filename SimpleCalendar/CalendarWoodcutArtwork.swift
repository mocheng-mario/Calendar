import SwiftUI

struct CalendarWoodcutArtwork {
    enum Motif: String, Decodable {
        case reunion, windowFlower, lanterns, dragonBoat, moon, sun, ribbons
        case rain, dew, sprouts, blossoms, wheat, waves, leaves, snow
        case lionHead, dumplings, rabbitLantern, kite, mooncake, cityGate, lotus, persimmon, tangyuan
    }

    private let context: GraphicsContext
    private let size: CGSize
    private let ink: Color
    private let overprint: Color
    private let carving: Color
    private let progress: CGFloat
    private let printProgress: CGFloat?
    private var unit: CGFloat { min(size.width, size.height) }

    static func draw(_ motif: Motif, in context: GraphicsContext, size: CGSize, colors: [Color],
                     progress: CGFloat, count: Int, printInPlace: Bool = false) {
        guard colors.count == 3, size.width > 0, size.height > 0, progress > 0 else { return }
        let eased = 1 - (1 - progress) * (1 - progress)
        var drawing = context
        if printInPlace {
            let reveal = min(1, progress / 0.52)
            // The date grid sits in front of the print.
            drawing.opacity *= Double(0.72 * reveal * reveal * (3 - 2 * reveal))
        }
        let artwork = Self(context: drawing, size: size, ink: colors[0], overprint: colors[1], carving: colors[2],
                           progress: printInPlace ? 1 : eased, printProgress: printInPlace ? progress : nil)
        artwork.paperGrain()
        switch motif {
        case .reunion: artwork.reunion()
        case .windowFlower: artwork.windowFlowers(petals: count)
        case .lanterns: artwork.lanternPrints(count: count)
        case .dragonBoat: artwork.boat(oars: count)
        case .moon, .sun: artwork.disc(isMoon: motif == .moon, rays: count)
        case .ribbons: artwork.ribbonPrints(count: count)
        case .rain, .dew, .leaves, .snow: artwork.weather(motif, count: count)
        case .sprouts, .blossoms, .wheat: artwork.botanical(motif, count: count)
        case .waves: artwork.wavePrint(rows: count)
        case .lionHead: artwork.lionHeadPrint()
        case .dumplings, .tangyuan: artwork.bowlPrint(tangyuan: motif == .tangyuan)
        case .rabbitLantern: artwork.rabbitLanternPrint()
        case .kite: artwork.kitePrint()
        case .mooncake: artwork.mooncakePrint()
        case .cityGate: artwork.cityGatePrint()
        case .lotus: artwork.lotusPrint()
        case .persimmon: artwork.persimmonPrint()
        }
    }

    private func paperGrain() {
        var fibres = Path()
        for index in 0..<72 {
            let x = size.width * CGFloat((37 * index + 9) % 107) / 106
            let y = size.height * CGFloat((53 * index + 11) % 113) / 112
            fibres.move(to: CGPoint(x: x, y: y))
            fibres.addLine(to: CGPoint(x: x + unit * (0.004 + CGFloat(index % 7) * 0.002), y: y - unit * 0.002))
        }
        context.stroke(fibres, with: .color(carving.opacity(0.13 * progress)), lineWidth: 0.7)
    }

    private func reunion() {
        let center = anchor(0.77, 0.49)
        let height = unit * 0.39
        let width = unit * 0.27
        let top = center.y - height * 0.53
        let entrance = CGRect(x: center.x - width / 2, y: top, width: width, height: height)
        impression(Path(entrance), strength: 0.19)

        var roof = Path()
        roof.move(to: CGPoint(x: entrance.minX - width * 0.20, y: top + height * 0.029))
        roof.addQuadCurve(to: CGPoint(x: entrance.maxX + width * 0.20, y: top + height * 0.029),
                          control: CGPoint(x: center.x, y: top - height * 0.28))
        roof.addQuadCurve(to: CGPoint(x: entrance.minX - width * 0.20, y: top + height * 0.029),
                          control: CGPoint(x: center.x, y: top - height * 0.15))
        roof.closeSubpath()
        impression(roof, strength: 0.62)

        var joinery = Path()
        joinery.move(to: CGPoint(x: center.x, y: top))
        joinery.addLine(to: CGPoint(x: center.x, y: entrance.maxY))
        joinery.addRect(entrance.insetBy(dx: width * 0.12, dy: height * 0.11))
        joinery.addRect(CGRect(x: entrance.minX - width * 0.10, y: entrance.maxY, width: width * 1.20, height: unit * 0.012))
        context.stroke(joinery, with: .color(carving.opacity(0.43 * progress)), lineWidth: 1.25)

        let stripWidth = unit * 0.051
        for (direction, words) in [(-1.0, ["迎", "新"]), (1.0, ["辞", "岁"])] {
            let x = center.x + CGFloat(direction) * width * 0.60
            let strip = CGRect(x: x - stripWidth / 2, y: top + height * 0.13, width: stripWidth, height: height * 0.71)
            impression(Path(strip), strength: 0.66)
            for (index, word) in words.enumerated() {
                inscription(word, at: CGPoint(x: x, y: strip.minY + strip.height * (0.31 + CGFloat(index) * 0.39)),
                            size: stripWidth * 0.61)
            }
            lantern(at: CGPoint(x: center.x + CGFloat(direction) * width * 0.68, y: top - unit * 0.057),
                    radius: unit * 0.034, impression: 0.65)
        }

        let stamp = anchor(0.21, 0.79)
        let side = unit * (0.127 + 0.013 * progress)
        let seal = CGRect(x: stamp.x - side / 2, y: stamp.y - side / 2, width: side, height: side)
        impression(Path(seal), strength: 0.51)
        context.stroke(Path(seal.insetBy(dx: side * 0.08, dy: side * 0.08)),
                       with: .color(overprint.opacity(0.76 * progress)), lineWidth: 1)
        inscription("团圆", at: stamp, size: side * 0.39)
    }

    private func inscription(_ value: String, at point: CGPoint, size: CGFloat) {
        let text = Text(value)
            .font(CalendarThemeTypography.woodcut.captionFont(size: size, weight: .semibold))
            .foregroundColor(overprint.opacity(0.89 * progress))
        context.draw(text, at: point)
    }

    private func windowFlowers(petals: Int) {
        let spots: [(CGPoint, CGFloat)] = [(anchor(0.79, 0.36), 0.144), (anchor(0.22, 0.76), 0.111)]
        for (center, relativeRadius) in spots {
            let radius = unit * relativeRadius * (0.86 + 0.14 * progress)
            var border = Path()
            for edge in 0..<8 {
                let vertex = radial(center, radius: radius, angle: CGFloat(edge) * .pi / 4 + .pi / 8)
                if edge == 0 { border.move(to: vertex) } else { border.addLine(to: vertex) }
            }
            border.closeSubpath()
            context.stroke(border, with: .color(ink.opacity(0.66 * progress)), lineWidth: 1.5)
            for index in 0..<petals {
                let angle = CGFloat(index) * 2 * .pi / CGFloat(petals)
                let tip = radial(center, radius: radius * 0.85, angle: angle)
                impression(leaf(from: center, to: tip, width: radius * 0.30), strength: 0.49)
            }
            context.fill(circle(at: center, radius: radius * 0.14), with: .color(overprint.opacity(0.76 * progress)))
        }
    }

    private func lanternPrints(count: Int) {
        for index in 0..<count {
            let fraction = (CGFloat(index) + 0.5) / CGFloat(count)
            let x = 0.08 + fraction * 0.84
            let y = 0.17 + CGFloat((7 * index) % 11) * 0.041
            let radius = unit * ((index % 3 == 0) ? 0.055 : 0.040)
            lantern(at: anchor(x, y + 0.04 * progress), radius: radius, impression: 0.49)
        }
    }

    private func lantern(at center: CGPoint, radius: CGFloat, impression strength: Double) {
        let frame = CGRect(x: center.x - radius, y: center.y - radius * 0.81, width: radius * 2, height: radius * 1.62)
        impression(Path(ellipseIn: frame), strength: strength)

        var carvingLines = Path()
        carvingLines.addEllipse(in: frame.insetBy(dx: radius * 0.61, dy: 0))
        carvingLines.move(to: CGPoint(x: center.x - radius * 0.66, y: frame.minY))
        carvingLines.addLine(to: CGPoint(x: center.x + radius * 0.66, y: frame.minY))
        carvingLines.move(to: CGPoint(x: center.x - radius * 0.55, y: frame.maxY))
        carvingLines.addLine(to: CGPoint(x: center.x + radius * 0.55, y: frame.maxY))
        carvingLines.move(to: CGPoint(x: center.x, y: frame.maxY))
        carvingLines.addLine(to: CGPoint(x: center.x, y: frame.maxY + radius * 0.62))
        context.stroke(carvingLines, with: .color(overprint.opacity(0.77 * progress)), lineWidth: 1.15)
    }

    private func disc(isMoon: Bool, rays: Int) {
        let center = anchor(isMoon ? 0.78 : 0.22, 0.47 - 0.13 * progress)
        let radius = unit * (isMoon ? 0.130 : 0.115)
        let shape = circle(at: center, radius: radius)
        impression(shape, strength: 0.44)
        context.stroke(shape, with: .color(carving.opacity(0.52 * progress)), lineWidth: 1.30)
        var lines = Path()
        for index in 0..<7 {
            let y = CGFloat(index - 3) * radius * 0.215
            let halfWidth = sqrt(radius * radius - y * y) * (0.76 + CGFloat(index % 3) * 0.06)
            lines.move(to: CGPoint(x: center.x - halfWidth, y: center.y + y))
            lines.addLine(to: CGPoint(x: center.x + halfWidth, y: center.y + y - unit * 0.005))
        }
        context.stroke(lines, with: .color(overprint.opacity(0.70 * progress)), lineWidth: 1.15)
        if isMoon {
            wavePrint(rows: 3)
        } else {
            var halo = Path()
            for ray in 0..<rays {
                let angle = CGFloat(ray) * 2 * .pi / CGFloat(rays)
                halo.move(to: radial(center, radius: radius * 1.13, angle: angle))
                halo.addLine(to: radial(center, radius: radius * (1.28 + CGFloat(ray % 2) * 0.22), angle: angle))
            }
            context.stroke(halo, with: .color(carving.opacity(0.43 * progress)), lineWidth: 1.3)
        }
    }

    private func wavePrint(rows: Int) {
        var waves = Path()
        for row in 0..<rows {
            let y = 0.79 + 0.19 * CGFloat(row) / CGFloat(rows)
            for segment in 0..<5 {
                let x = CGFloat(segment) * 0.23 - CGFloat(row % 2) * 0.083
                waves.move(to: anchor(x, y))
                waves.addQuadCurve(to: anchor(x + 0.23, y), control: anchor(x + 0.10, y - 0.12))
                waves.addQuadCurve(to: anchor(x + 0.025, y + 0.012), control: anchor(x + 0.095, y - 0.072))
            }
        }
        context.stroke(waves.offsetBy(dx: unit * 0.007, dy: unit * 0.005),
                       with: .color(overprint.opacity(0.49 * progress)), lineWidth: 2.1)
        context.stroke(waves, with: .color(ink.opacity(0.49 * progress)), lineWidth: 1.25)
    }

    private func boat(oars: Int) {
        wavePrint(rows: 4)
        let center = anchor(0.35 + 0.27 * progress, 0.71)
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: center.x + x * unit, y: center.y + y * unit)
        }
        var hull = Path()
        hull.move(to: point(-0.23, -0.015))
        hull.addQuadCurve(to: point(0.15, -0.014), control: point(-0.045, 0.024))
        hull.addQuadCurve(to: point(0.213, -0.090), control: point(0.197, -0.052))
        hull.addLine(to: point(0.201, -0.126))
        hull.addLine(to: point(0.236, -0.108))
        hull.addLine(to: point(0.281, -0.071))
        hull.addLine(to: point(0.236, -0.055))
        hull.addQuadCurve(to: point(0.171, 0.063), control: point(0.216, 0.036))
        hull.addQuadCurve(to: point(-0.23, -0.015), control: point(-0.102, 0.086))
        hull.closeSubpath()
        impression(hull, strength: 0.54)

        var cuts = Path()
        cuts.move(to: point(-0.18, 0.005))
        cuts.addQuadCurve(to: point(0.175, 0.016), control: point(-0.012, 0.053))
        cuts.addPath(circle(at: point(0.230, -0.082), radius: unit * 0.004))
        for index in 0..<oars {
            let x = -0.12 + CGFloat(index) * 0.27 / CGFloat(oars)
            let sweep = CGFloat(index % 2) * 0.014 + 0.018 * sin(progress * .pi * 2)
            cuts.move(to: point(x, -0.017))
            cuts.addLine(to: point(x - 0.060 + sweep, 0.105))
        }
        context.stroke(cuts, with: .color(carving.opacity(0.70 * progress)),
                       style: StrokeStyle(lineWidth: 1.25, lineCap: .round))
    }

    private func ribbonPrints(count: Int) {
        let spacing = 0.87 / CGFloat(count)
        for index in 0..<count {
            let x = CGFloat(index) * spacing + 0.08
            let y = 0.26 + 0.052 * sin(CGFloat(index) * 1.3)
            let width = spacing * 0.71
            let height = 0.06 + 0.056 * progress
            var pennant = Path()
            pennant.move(to: anchor(x, y))
            pennant.addLine(to: anchor(x + width, y - 0.019))
            pennant.addLine(to: anchor(x + width * 0.88, y + height))
            pennant.addLine(to: anchor(x + width * 0.53, y + height * 0.78))
            pennant.addLine(to: anchor(x + width * 0.16, y + height * 1.08))
            pennant.closeSubpath()
            impression(pennant, strength: 0.54)
        }
        var thread = Path()
        thread.move(to: anchor(0, 0.18))
        thread.addCurve(to: anchor(1, 0.21), control1: anchor(0.28, 0.39), control2: anchor(0.68, 0.15))
        context.stroke(thread, with: .color(carving.opacity(0.41 * progress)), lineWidth: 1.05)
    }

    private func botanical(_ motif: Motif, count: Int) {
        let spacing = size.width * 0.91 / CGFloat(count)
        for index in 0..<count {
            let x = size.width * 0.046 + spacing * (CGFloat(index) + 0.5)
            let edge = abs(x / size.width - 0.5)
            let delay = CGFloat(index % 4) * 0.11
            let growth = max(0, (progress - delay) / (1 - delay))
            let height = unit * (0.082 + edge * 0.48 + CGFloat(index % 5) * 0.014) * growth
            let lean = spacing * (index.isMultiple(of: 2) ? 0.39 : -0.43) * growth
            let base = CGPoint(x: x, y: size.height * 0.99)
            let tip = CGPoint(x: x + lean, y: base.y - height)
            var stalk = Path()
            stalk.move(to: base)
            stalk.addQuadCurve(to: tip, control: CGPoint(x: x - lean * 0.4, y: base.y - height * 0.62))
            context.stroke(stalk, with: .color(carving.opacity(0.49 * growth)), lineWidth: 1.3)

            if motif == .blossoms {
                let radius = unit * 0.018 * growth
                for petal in 0..<5 {
                    let position = radial(tip, radius: radius, angle: CGFloat(petal) * 2 * .pi / 5)
                    impression(circle(at: position, radius: radius * 0.72), strength: 0.40)
                }
                context.fill(circle(at: tip, radius: radius * 0.44), with: .color(overprint.opacity(0.73 * growth)))
            } else {
                let isWheat = motif == .wheat
                let leafCount = isWheat ? 7 : 3
                let length = min(spacing * 0.70, unit * (isWheat ? 0.041 : 0.068)) * growth
                for index in 0..<leafCount {
                    let direction: CGFloat = index.isMultiple(of: 2) ? 1 : -1
                    let y = tip.y + height * (0.10 + CGFloat(index) * (isWheat ? 0.075 : 0.20))
                    let start = CGPoint(x: x + lean * 0.65, y: y)
                    let end = CGPoint(x: start.x + direction * length, y: y - length * 0.53)
                    impression(leaf(from: start, to: end, width: length * 0.33), strength: 0.53)
                }
            }
        }
    }

    private func weather(_ motif: Motif, count: Int) {
        var scratches = Path()
        for index in 0..<count {
            let x = 0.04 + 0.91 * CGFloat((index * 37 + 5) % 97) / 96
            let y = 0.19 + 0.72 * CGFloat((index * 23 + 12) % 89) / 88
            let point = anchor(x - 0.065 * (1 - progress), y - 0.12 * (1 - progress))
            let length = unit * (0.010 + CGFloat(index % 7) * 0.0025)
            switch motif {
            case .rain:
                let shift = length * (0.38 + CGFloat(index % 3) * 0.10)
                scratches.move(to: CGPoint(x: point.x + shift, y: point.y - length * 1.45))
                scratches.addLine(to: point)
                if index.isMultiple(of: 3), y > 0.65 {
                    scratches.addEllipse(in: CGRect(x: point.x - length, y: point.y + length * 0.22,
                                                     width: length * 2, height: length * 0.35))
                }
            case .dew:
                let radius = length * 0.29
                scratches.addPath(circle(at: point, radius: radius))
                context.fill(circle(at: point, radius: radius * 0.48), with: .color(overprint.opacity(0.52 * progress)))
            case .leaves:
                let angle = CGFloat(index % 6) * 0.89 + (1 - progress) * 1.37
                let tip = radial(point, radius: length * 1.47, angle: angle)
                let shape = leaf(from: point, to: tip, width: length * 0.52)
                impression(shape, strength: 0.60)
                scratches.move(to: point)
                scratches.addLine(to: tip)
            case .snow:
                for axis in 0..<3 {
                    let angle = CGFloat(axis) * .pi / 3 + CGFloat(index % 5) * 0.20
                    scratches.move(to: radial(point, radius: -length * 0.50, angle: angle))
                    scratches.addLine(to: radial(point, radius: length * 0.50, angle: angle))
                }
            default:
                break
            }
        }
        context.stroke(scratches.offsetBy(dx: unit * 0.004, dy: unit * 0.002),
                       with: .color(overprint.opacity(0.33 * progress)), lineWidth: 1.3)
        context.stroke(scratches, with: .color(carving.opacity(0.45 * progress)), lineWidth: 0.95)
    }

    private func lionHeadPrint() {
        let p = stampPoint(x: 0.76, y: 0.59)
        var head = Path()
        head.move(to: p(-0.16, -0.055))
        head.addQuadCurve(to: p(-0.10, -0.105), control: p(-0.18, -0.155))
        head.addQuadCurve(to: p(0.10, -0.105), control: p(0, -0.19))
        head.addQuadCurve(to: p(0.16, -0.055), control: p(0.18, -0.155))
        head.addQuadCurve(to: p(0.12, 0.095), control: p(0.19, 0.041))
        head.addQuadCurve(to: p(-0.12, 0.095), control: p(0, 0.166))
        head.addQuadCurve(to: p(-0.16, -0.055), control: p(-0.19, 0.041))
        head.closeSubpath()
        impression(head, strength: 0.61)

        var cuts = Path()
        let sides: [CGFloat] = [-1, 1]
        for side in sides {
            let eye = p(side * 0.073, -0.029)
            cuts.addPath(circle(at: eye, radius: unit * 0.033))
            cuts.addPath(circle(at: eye, radius: unit * 0.011))
            cuts.move(to: p(side * 0.035, -0.075))
            cuts.addQuadCurve(to: p(side * 0.126, -0.057), control: p(side * 0.08, -0.114))
            cuts.move(to: p(side * 0.026, 0.022))
            cuts.addQuadCurve(to: p(side * 0.12, 0.056), control: p(side * 0.074, -0.01))
        }
        cuts.move(to: p(-0.086, 0.074))
        cuts.addQuadCurve(to: p(0.086, 0.074), control: p(0, 0.113))
        for index in -3...3 {
            let x = CGFloat(index) * 0.025
            cuts.move(to: p(x, 0.105))
            cuts.addLine(to: p(x * 0.95, 0.121))
        }
        carvedLines(cuts)
    }

    private func bowlPrint(tangyuan: Bool) {
        let p = stampPoint(x: 0.73, y: 0.70)
        var bowl = Path()
        bowl.move(to: p(-0.155, 0.008))
        bowl.addQuadCurve(to: p(0.155, 0.008), control: p(0, -0.072))
        bowl.addQuadCurve(to: p(0.070, 0.112), control: p(0.138, 0.096))
        bowl.addLine(to: p(-0.070, 0.112))
        bowl.addQuadCurve(to: p(-0.155, 0.008), control: p(-0.138, 0.096))
        bowl.closeSubpath()
        impression(bowl, strength: 0.59)

        var cuts = Path()
        cuts.move(to: p(-0.147, 0.015))
        cuts.addQuadCurve(to: p(0.149, 0.015), control: p(0, 0.068))
        cuts.move(to: p(-0.094, 0.088))
        cuts.addQuadCurve(to: p(0.094, 0.088), control: p(0, 0.116))
        var steam = Path()
        for index in -1...1 {
            let x = CGFloat(index) * 0.076
            let y: CGFloat = index == 0 ? -0.042 : -0.025
            if tangyuan {
                impression(circle(at: p(x, y), radius: unit * 0.025), strength: 0.48)
                cuts.move(to: p(x - 0.011, y - 0.009))
                cuts.addLine(to: p(x - 0.004, y - 0.015))
                steam.move(to: p(x, y - 0.051))
                steam.addQuadCurve(to: p(x + 0.009, y - 0.100), control: p(x - 0.022, y - 0.074))
            } else {
                var dumpling = Path()
                dumpling.move(to: p(x - 0.033, y + 0.020))
                dumpling.addQuadCurve(to: p(x + 0.035, y + 0.020), control: p(x, y - 0.080))
                dumpling.addQuadCurve(to: p(x - 0.033, y + 0.020), control: p(x, y + 0.035))
                dumpling.closeSubpath()
                impression(dumpling, strength: 0.48)
                for fold in -1...1 {
                    let foldX = x + CGFloat(fold) * 0.014
                    cuts.move(to: p(foldX, y - 0.019))
                    cuts.addLine(to: p(foldX - 0.008, y - 0.004))
                }
            }
        }
        carvedLines(cuts)
        if tangyuan { carvedLines(steam, color: ink, strength: 0.50) }
    }

    private func rabbitLanternPrint() {
        let p = stampPoint(x: 0.76, y: 0.56)
        var silhouette = Path()
        silhouette.move(to: p(-0.125, 0.055))
        silhouette.addQuadCurve(to: p(0.016, -0.031), control: p(-0.121, -0.054))
        silhouette.addQuadCurve(to: p(0.050, -0.058), control: p(0.020, -0.055))
        silhouette.addQuadCurve(to: p(0.023, -0.151), control: p(0.013, -0.105))
        silhouette.addQuadCurve(to: p(0.075, -0.066), control: p(0.059, -0.169))
        silhouette.addQuadCurve(to: p(0.106, -0.162), control: p(0.076, -0.153))
        silhouette.addQuadCurve(to: p(0.105, -0.048), control: p(0.134, -0.143))
        silhouette.addQuadCurve(to: p(0.143, 0.034), control: p(0.173, -0.017))
        silhouette.addQuadCurve(to: p(-0.125, 0.055), control: p(0.037, 0.109))
        silhouette.closeSubpath()
        impression(silhouette, strength: 0.61)
        impression(circle(at: p(-0.122, 0.020), radius: unit * 0.023), strength: 0.46)

        var cuts = Path()
        cuts.addPath(circle(at: p(0.105, -0.009), radius: unit * 0.006))
        cuts.move(to: p(0.017, -0.019))
        cuts.addQuadCurve(to: p(0.019, 0.056), control: p(-0.013, 0.016))
        for rib in -2...0 {
            let x = CGFloat(rib) * 0.031
            cuts.move(to: p(x, -0.012 + abs(x) * 0.2))
            cuts.addQuadCurve(to: p(x + 0.011, 0.055), control: p(x - 0.030, 0.025))
        }
        carvedLines(cuts)
        var tassel = Path()
        tassel.addLines([p(-0.035, 0.078), p(-0.035, 0.139)])
        tassel.addLines([p(-0.047, 0.115), p(-0.052, 0.147)])
        tassel.addLines([p(-0.023, 0.115), p(-0.018, 0.147)])
        carvedLines(tassel, color: ink, strength: 0.57)
    }

    private func kitePrint() {
        let p = stampPoint(x: 0.73, y: 0.48)
        var sail = Path()
        sail.addLines([p(-0.141, -0.001), p(0.073, -0.139), p(0.140, 0.026), p(0.005, 0.104)])
        sail.closeSubpath()
        impression(sail, strength: 0.57)

        var taper = Path()
        taper.addLines([p(-0.141, -0.001), p(0.140, 0.026), p(0.073, -0.139)])
        taper.closeSubpath()
        context.fill(taper, with: .color(overprint.opacity(0.56 * inkStage(from: 0.16, to: 0.72))))

        var cuts = Path()
        cuts.addLines([p(0.073, -0.139), p(0.005, 0.104)])
        cuts.move(to: p(-0.126, 0.002))
        cuts.addLine(to: p(0.127, 0.028))
        carvedLines(cuts)
        var string = Path()
        string.move(to: p(0.005, 0.104))
        string.addCurve(to: p(-0.249, 0.214), control1: p(-0.004, 0.218), control2: p(-0.191, 0.147))
        string.addQuadCurve(to: p(-0.293, 0.274), control: p(-0.284, 0.237))
        carvedLines(string, color: ink, strength: 0.62)
    }

    private func mooncakePrint() {
        let moonCenter = anchor(0.77, 0.36)
        let moon = circle(at: moonCenter, radius: unit * 0.093)
        context.fill(moon, with: .color(overprint.opacity(0.53 * inkStage(from: 0.16, to: 0.72))))
        let p = stampPoint(x: 0.71, y: 0.71)
        var cake = Path()
        for index in 0..<48 {
            let angle = CGFloat(index) * .pi / 24
            let radius: CGFloat = index.isMultiple(of: 4) ? 0.126 : 0.136
            let point = p(radius * cos(angle), radius * 0.63 * sin(angle))
            if index == 0 { cake.move(to: point) } else { cake.addLine(to: point) }
        }
        cake.closeSubpath()
        impression(cake, strength: 0.63)

        var cuts = Path()
        cuts.addEllipse(in: CGRect(x: p(-0.105, -0.061).x, y: p(-0.105, -0.061).y,
                                    width: unit * 0.210, height: unit * 0.122))
        let center = p(0, 0)
        for petal in 0..<6 {
            let angle = CGFloat(petal) * .pi / 3
            cuts.addPath(leaf(from: center, to: p(0.073 * cos(angle), 0.050 * sin(angle)), width: unit * 0.013))
        }
        carvedLines(cuts)
    }

    private func cityGatePrint() {
        let p = stampPoint(x: 0.73, y: 0.69)
        var gate = Path()
        gate.addLines([p(-0.195, 0.092), p(-0.195, 0.017), p(-0.132, 0.017), p(-0.132, -0.041),
                       p(-0.173, -0.041)])
        gate.addQuadCurve(to: p(-0.094, -0.099), control: p(-0.124, -0.053))
        gate.addLine(to: p(-0.075, -0.099))
        gate.addQuadCurve(to: p(-0.121, -0.076), control: p(-0.104, -0.088))
        gate.addQuadCurve(to: p(-0.057, -0.143), control: p(-0.083, -0.090))
        gate.addLine(to: p(0.057, -0.143))
        gate.addQuadCurve(to: p(0.121, -0.076), control: p(0.083, -0.090))
        gate.addQuadCurve(to: p(0.075, -0.099), control: p(0.104, -0.088))
        gate.addLine(to: p(0.094, -0.099))
        gate.addQuadCurve(to: p(0.173, -0.041), control: p(0.124, -0.053))
        gate.addLine(to: p(0.132, -0.041))
        gate.addLine(to: p(0.132, 0.017))
        gate.addLine(to: p(0.195, 0.017))
        gate.addLine(to: p(0.195, 0.092))
        gate.closeSubpath()
        impression(gate, strength: 0.59)

        var cuts = Path()
        cuts.addLines([p(-0.119, -0.051), p(0.119, -0.051)])
        cuts.addLines([p(-0.110, -0.008), p(0.110, -0.008)])
        cuts.addLines([p(-0.174, 0.039), p(0.174, 0.039)])
        for index in -1...1 {
            let x = CGFloat(index) * 0.090
            cuts.move(to: p(x - 0.016, 0.091))
            cuts.addLine(to: p(x - 0.016, 0.070))
            cuts.addQuadCurve(to: p(x + 0.016, 0.070), control: p(x, 0.044))
            cuts.addLine(to: p(x + 0.016, 0.091))
        }
        carvedLines(cuts)
    }

    private func lotusPrint() {
        let p = stampPoint(x: 0.76, y: 0.67)
        let base = p(0, 0.011)
        var petals = Path()
        for index in -3...3 {
            let column = CGFloat(index)
            let tip = p(column * 0.046, -0.160 + abs(column) * 0.037)
            petals.addPath(leaf(from: base, to: tip, width: unit * 0.072))
        }
        impression(petals, strength: 0.51)

        var cuts = Path()
        for index in -2...2 {
            let column = CGFloat(index)
            cuts.move(to: base)
            cuts.addQuadCurve(to: p(column * 0.039, -0.116 + abs(column) * 0.031),
                              control: p(column * 0.011, -0.068))
        }
        carvedLines(cuts)
        var stem = Path()
        stem.move(to: p(0, 0.011))
        stem.addQuadCurve(to: p(0.018, 0.144), control: p(-0.011, 0.075))
        stem.move(to: p(-0.153, 0.103))
        stem.addQuadCurve(to: p(-0.044, 0.109), control: p(-0.098, 0.084))
        stem.move(to: p(0.073, 0.133))
        stem.addQuadCurve(to: p(0.162, 0.129), control: p(0.111, 0.119))
        carvedLines(stem, color: ink, strength: 0.58)
    }

    private func persimmonPrint() {
        let p = stampPoint(x: 0.74, y: 0.60)
        var branch = Path()
        branch.move(to: p(-0.173, 0.030))
        branch.addQuadCurve(to: p(0.180, -0.134), control: p(-0.015, -0.067))
        carvedLines(branch, color: ink, strength: 0.63)
        var cuts = Path()
        let fruitCenters: [(CGFloat, CGFloat)] = [(-0.075, 0.031), (0.075, -0.016)]
        for (x, y) in fruitCenters {
            let center = p(x, y)
            let fruit = Path(ellipseIn: CGRect(x: center.x - unit * 0.060, y: center.y - unit * 0.052,
                                                width: unit * 0.120, height: unit * 0.104))
            impression(fruit, strength: 0.60)
            cuts.move(to: p(x - 0.029, y - 0.032))
            cuts.addQuadCurve(to: p(x + 0.030, y - 0.035), control: p(x, y - 0.010))
            cuts.move(to: p(x, y - 0.016))
            cuts.addLine(to: p(x, y - 0.076))
        }
        impression(leaf(from: p(0.004, -0.058), to: p(-0.092, -0.132), width: unit * 0.043), strength: 0.45)
        carvedLines(cuts)
    }

    private func impression(_ shape: Path, strength: Double) {
        // The second block sits slightly off-register, like a hand-pulled print.
        context.fill(shape.offsetBy(dx: 0.006 * unit, dy: 0.004 * unit),
                     with: .color(overprint.opacity(strength * 0.51 * inkStage(from: 0.16, to: 0.72))))
        context.fill(shape, with: .color(ink.opacity(strength * progress)))
    }

    private func inkStage(from start: CGFloat, to end: CGFloat) -> Double {
        guard let printProgress else { return Double(progress) }
        let fraction = min(1, max(0, (printProgress - start) / (end - start)))
        return Double(fraction * fraction * (3 - 2 * fraction))
    }

    private func carvedLines(_ shape: Path, color: Color? = nil, strength: Double = 0.84) {
        context.stroke(shape, with: .color((color ?? carving).opacity(strength * inkStage(from: 0.35, to: 0.86))),
                       style: StrokeStyle(lineWidth: max(0.9, unit * 0.0044), lineCap: .round, lineJoin: .round))
    }

    private func stampPoint(x: CGFloat, y: CGFloat) -> (CGFloat, CGFloat) -> CGPoint {
        let center = anchor(x, y)
        let scale = unit
        return { dx, dy in CGPoint(x: center.x + dx * scale, y: center.y + dy * scale) }
    }

    private func anchor(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: size.width * x, y: size.height * y)
    }

    private func circle(at center: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
    }

    private func radial(_ center: CGPoint, radius: CGFloat, angle: CGFloat) -> CGPoint {
        CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
    }

    private func leaf(from base: CGPoint, to tip: CGPoint, width: CGFloat) -> Path {
        let dx = tip.x - base.x
        let dy = tip.y - base.y
        let length = max(1, hypot(dx, dy))
        let x = base.x + dx * 0.48
        let y = base.y + dy * 0.48
        let bendX = -dy * width / length
        let bendY = dx * width / length
        var shape = Path()
        shape.move(to: base)
        shape.addQuadCurve(to: tip, control: CGPoint(x: x + bendX, y: y + bendY))
        shape.addQuadCurve(to: base, control: CGPoint(x: x - bendX, y: y - bendY))
        shape.closeSubpath()
        return shape
    }
}
