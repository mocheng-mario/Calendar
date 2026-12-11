import SwiftUI

enum CalendarLacquerFlower: String, Decodable {
    case plum, lotus, osmanthus, camellia

    static func forMonth(_ month: Int) -> Self {
        switch month {
        case 3...5: return .plum
        case 6...8: return .lotus
        case 9...11: return .osmanthus
        default: return .camellia
        }
    }
}

enum CalendarLacquerFestival: String, Decodable {
    case newYearsDay, springFestival, springFestivalEve, lanternFestival, qingming
    case laborDay, dragonBoatFestival, midAutumnFestival, nationalDay
}

struct CalendarLacquerDecoration: View {
    enum Placement { case border, frieze }

    static let gridInset: CGFloat = 22
    static let friezeHeight: CGFloat = 37

    let placement: Placement
    let month: Int
    let presentation: CalendarScenePlayback.Presentation?

    private let gold = Color(hex: 0xD9AD72)
    private let antique = Color(hex: 0x8F603D)
    private let ivory = Color(hex: 0xFFF1D8)
    private let sides: [CGFloat] = [-1, 1]

    private var flower: CalendarLacquerFlower {
        presentation?.scene.lacquerFlower ?? .forMonth(month)
    }
    private var festival: CalendarLacquerFestival? { presentation?.scene.lacquerFestival }

    var body: some View {
        let animates = festival == nil
            ? placement == .border && presentation?.scene.lacquerFlower != nil
            : placement == .frieze
        Group {
            if animates, let presentation, presentation.startTime != nil {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { _ in
                    let progress = min(1, max(0, CGFloat(presentation.time * 1000 / Double(presentation.scene.durationMs))))
                    decoration(progress: progress)
                }
            } else {
                decoration(progress: nil)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func decoration(progress: CGFloat?) -> some View {
        Canvas { context, size in
            guard size.width > 55, size.height > 13 else { return }
            switch placement {
            case .border: border(in: context, size: size, sweep: progress)
            case .frieze: frieze(in: context, size: size, progress: progress ?? 1)
            }
        }
    }

    private func border(in context: GraphicsContext, size: CGSize, sweep: CGFloat?) {
        let bounds = CGRect(origin: .zero, size: size)
        let outside = Path(roundedRect: bounds.insetBy(dx: 2.5, dy: 2.5), cornerRadius: 9)
        let inside = Path(roundedRect: bounds.insetBy(dx: 5.5, dy: 5.5), cornerRadius: 6)
        context.stroke(outside, with: .linearGradient(
            Gradient(colors: [ivory.opacity(0.84), antique, gold.opacity(0.89), antique, gold]),
            startPoint: .zero, endPoint: CGPoint(x: size.width * 0.72, y: size.height)
        ), lineWidth: 0.9)
        context.stroke(inside, with: .color(antique.opacity(0.66)), lineWidth: 0.5)

        guard size.height > 100 else { return }
        for direction in sides {
            let x = direction < 0 ? 13 : size.width - 13
            let top: CGFloat = 72
            let bottom = size.height - 11
            guard bottom - top > 30 else { continue }
            let span = bottom - top
            var rail = Path()
            rail.move(to: CGPoint(x: x, y: top))
            rail.addCurve(to: CGPoint(x: x, y: bottom),
                          control1: CGPoint(x: x + direction * 9, y: top + span * 0.32),
                          control2: CGPoint(x: x - direction * 10, y: bottom - span * 0.32))
            context.stroke(rail, with: .color(gold.opacity(0.78)), lineWidth: 0.72)
            for index in 0..<7 {
                let t = CGFloat(index + 1) / 8
                let y = top + t * span
                let lean = sin(t * 2 * .pi) * direction * 2.5
                let side = index.isMultiple(of: 2) ? direction : -direction
                let base = CGPoint(x: x + lean, y: y)
                let tip = CGPoint(x: x + side * 6.2, y: y - 6.5)
                inlay(in: context, from: base, to: tip, width: 2.2, index: index)
                if index.isMultiple(of: 3) {
                    blossom(in: context, at: CGPoint(x: x - side * 1.2, y: y + 7.5), size: 4.5, index: index)
                }
            }
        }

        if let sweep, sweep < 1 {
            let tail: CGFloat = 0.12
            for section in 0..<7 {
                let end = max(0, sweep - CGFloat(section) * tail / 7)
                let start = max(0, end - tail / 6)
                let intensity = 1 - CGFloat(section) / 7
                context.stroke(outside.trimmedPath(from: start, to: end),
                               with: .color(ivory.opacity(0.81 * Double(intensity))),
                               style: StrokeStyle(lineWidth: 1.3 + intensity * 0.9, lineCap: .round))
            }
        }
    }

    private func frieze(in context: GraphicsContext, size: CGSize, progress: CGFloat) {
        let width = size.width
        let center = CGPoint(x: width / 2, y: size.height / 2)
        let half = max(16, min(width / 2 - 7, 160))
        let rail = Path(roundedRect: CGRect(x: center.x - half, y: 2.5, width: half * 2, height: size.height - 5),
                        cornerRadius: 4)
        let backdrop = Color(themeHex: presentation?.scene.palette.toolbarBackground) ?? Color(hex: 0x572732)
        context.fill(rail, with: .linearGradient(
            Gradient(colors: [backdrop, Color(hex: 0x241420), backdrop.opacity(0.78)]),
            startPoint: CGPoint(x: center.x - half, y: 0),
            endPoint: CGPoint(x: center.x + half, y: size.height)
        ))
        context.stroke(rail, with: .color(antique.opacity(0.90)), lineWidth: 0.7)
        if let festival {
            var decoration = context
            decoration.clip(to: rail)
            let scale = min(half * 2 / 300, size.height / 37)
            decoration.translateBy(x: center.x - 150 * scale, y: center.y - 18.5 * scale)
            decoration.scaleBy(x: scale, y: scale)
            festivalArtwork(festival, in: decoration, progress: progress)
            return
        }

        let branch = half - 13
        let leafCount = max(2, min(9, Int(branch / 15)))
        for direction in sides {
            var stalk = Path()
            stalk.move(to: CGPoint(x: center.x + direction * 6, y: center.y + 3))
            stalk.addQuadCurve(to: CGPoint(x: center.x + direction * branch, y: center.y - 1),
                               control: CGPoint(x: center.x + direction * branch * 0.54, y: center.y - 5))
            context.stroke(stalk, with: .color(gold), style: StrokeStyle(lineWidth: 0.85, lineCap: .round))

            for index in 0..<leafCount {
                let t = CGFloat(index + 1) / CGFloat(leafCount + 1)
                let rise: CGFloat = index.isMultiple(of: 2) ? -1 : 1
                let base = CGPoint(x: center.x + direction * branch * t, y: center.y)
                let tip = CGPoint(x: base.x + direction * 7.5, y: center.y + rise * 6.5)
                inlay(in: context, from: base, to: tip, width: 2.7, index: index)
            }
            blossom(in: context, at: CGPoint(x: center.x + direction * branch * 0.74, y: center.y),
                    size: 4.9, index: direction < 0 ? 1 : 3)
        }
        blossom(in: context, at: center, size: 7.9, index: 0)
    }

    private func blossom(in context: GraphicsContext, at center: CGPoint, size: CGFloat, index: Int) {
        switch flower {
        case .plum:
            petals(in: context, center: center, size: size, count: 5, width: size * 0.31, rotation: -0.29, index: index)
        case .lotus:
            for petal in 0..<5 {
                let angle = CGFloat(petal) * .pi / 4 - .pi
                let scale = 0.89 + 0.18 * (1 - abs(CGFloat(petal - 2)) / 2)
                let base = CGPoint(x: center.x, y: center.y + size * 0.40)
                inlay(in: context, from: base, to: radial(center, size * scale, angle), width: size * 0.27,
                      index: index + petal)
            }
        case .osmanthus:
            for cluster in 0..<3 {
                let angle = CGFloat(cluster) * 2 * .pi / 3
                petals(in: context, center: radial(center, size * 0.49, angle), size: size * 0.47,
                       count: 4, width: size * 0.17, rotation: angle, index: 2 + cluster)
            }
        case .camellia:
            petals(in: context, center: center, size: size, count: 6, width: size * 0.28, rotation: 0, index: index + 2)
            petals(in: context, center: center, size: size * 0.57, count: 5, width: size * 0.19,
                   rotation: 0.32, index: index)
        }
        if flower != .osmanthus {
            context.fill(Path(ellipseIn: CGRect(x: center.x - 1.2, y: center.y - 1.2, width: 2.4, height: 2.4)),
                         with: .color(gold))
        }
    }

    private func petals(in context: GraphicsContext, center: CGPoint, size: CGFloat, count: Int,
                        width: CGFloat, rotation: CGFloat, index: Int) {
        for petal in 0..<count {
            let angle = rotation + CGFloat(petal) * 2 * .pi / CGFloat(count)
            inlay(in: context, from: center, to: radial(center, size, angle), width: width, index: index + petal)
        }
    }

    private func inlay(in context: GraphicsContext, from base: CGPoint, to tip: CGPoint,
                       width: CGFloat, index: Int) {
        let dx = tip.x - base.x
        let dy = tip.y - base.y
        let length = max(1, hypot(dx, dy))
        let normalX = -dy * width / length
        let normalY = dx * width / length
        let middle = CGPoint(x: base.x + dx * 0.58, y: base.y + dy * 0.58)
        let shine = CGPoint(x: middle.x + normalX, y: middle.y + normalY)
        let shade = CGPoint(x: middle.x - normalX, y: middle.y - normalY)
        var shape = Path()
        shape.move(to: base)
        shape.addQuadCurve(to: tip, control: shine)
        shape.addQuadCurve(to: base, control: shade)
        shape.closeSubpath()

        let tints: [UInt32] = [0x80BEBC, 0xA58DC6, 0xDFAB9D, 0x85ABB1, 0xDAB678]
        let tint = Color(hex: tints[index % tints.count])
        context.fill(shape, with: .linearGradient(
            Gradient(stops: [.init(color: Color(hex: 0x5F5366), location: 0),
                             .init(color: tint, location: 0.40),
                             .init(color: ivory, location: 0.62),
                             .init(color: tint, location: 1)]),
            startPoint: shade, endPoint: shine
        ))
        context.stroke(shape, with: .color(gold.opacity(0.83)), style: StrokeStyle(lineWidth: 0.46, lineJoin: .round))
    }

    private func radial(_ center: CGPoint, _ radius: CGFloat, _ angle: CGFloat) -> CGPoint {
        CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
    }
}

private extension CalendarLacquerDecoration {
    func festivalArtwork(_ festival: CalendarLacquerFestival, in context: GraphicsContext, progress: CGFloat) {
        let ease = 1 - (1 - progress) * (1 - progress)
        switch festival {
        case .newYearsDay: newYearClock(in: context, progress: ease)
        case .springFestival: springKnot(in: context, progress: ease)
        case .springFestivalEve: reunionTable(in: context, progress: ease)
        case .lanternFestival: palaceLanterns(in: context, progress: progress)
        case .qingming: willow(in: context, progress: progress)
        case .laborDay: brassGears(in: context, progress: ease)
        case .dragonBoatFestival: dragonBoat(in: context, progress: ease)
        case .midAutumnFestival: autumnMoon(in: context, progress: ease)
        case .nationalDay: gateRoof(in: context, progress: progress)
        }
    }

    func newYearClock(in context: GraphicsContext, progress: CGFloat) {
        let center = CGPoint(x: 73, y: 18.5)
        let face = oval(73, 18.5, 14, 14)
        metal(face, in: context, tint: Color(hex: 0x657F90), from: CGPoint(x: 59, y: 7), to: CGPoint(x: 90, y: 33))
        context.stroke(oval(73, 18.5, 10.7, 10.7), with: .color(antique), lineWidth: 0.6)
        var ticks = Path()
        for hour in 0..<12 {
            let angle = CGFloat(hour) * .pi / 6
            ticks.move(to: radial(center, 9.8, angle))
            ticks.addLine(to: radial(center, 7.8, angle))
        }
        context.stroke(ticks, with: .color(Color(hex: 0x3F2B28)), lineWidth: 0.65)
        let midnight: CGFloat = -.pi / 2
        stroke([center, radial(center, 7, midnight - 0.72 * (1 - progress))], in: context, color: Color(hex: 0x49232D), width: 1.4)
        stroke([center, radial(center, 9.1, midnight - (1 - progress) * 1.8)], in: context, color: Color(hex: 0x49232D), width: 0.8)
        context.fill(oval(73, 18.5, 1.2, 1.2), with: .color(antique))
        for index in 0..<15 {
            let x = 106 + CGFloat(index) * 8.5
            let height: CGFloat = index.isMultiple(of: 5) ? 9 : 3.5
            stroke([CGPoint(x: x, y: 23), CGPoint(x: x, y: 23 - height)],
                   in: context, color: gold.opacity(index.isMultiple(of: 5) ? 0.88 : 0.36), width: 0.7)
        }
        stroke([CGPoint(x: 103, y: 25), CGPoint(x: 227, y: 25)], in: context, color: gold.opacity(0.64), width: 0.85)
    }

    func springKnot(in context: GraphicsContext, progress: CGFloat) {
        let center = CGPoint(x: 150, y: 15)
        var cords = Path()
        for petal in 0..<4 {
            let axis = CGFloat(petal) * .pi / 2
            cords.move(to: center)
            cords.addQuadCurve(to: radial(center, 13.4, axis),
                               control: radial(center, 15, axis - 0.67))
            cords.addQuadCurve(to: center, control: radial(center, 15, axis + 0.67))
        }
        cords.addRoundedRect(in: CGRect(x: 144, y: 9, width: 12, height: 12), cornerSize: CGSize(width: 3, height: 3))
        reveal(cords, progress: progress, in: context, width: 2.9)
        for x in [CGFloat(68), 231] {
            let plaque = Path(roundedRect: CGRect(x: x, y: 7, width: 10, height: 23), cornerRadius: 1)
            metal(plaque, in: context, tint: Color(hex: 0xAC3E41), from: CGPoint(x: x, y: 7), to: CGPoint(x: x + 10, y: 30))
            for mark in 0..<4 {
                let y = 11 + CGFloat(mark) * 4.4
                stroke([CGPoint(x: x + 2.7, y: y), CGPoint(x: x + 7.3, y: y)], in: context, color: ivory, width: 0.6)
            }
        }
        let tassel = max(0, (progress - 0.55) / 0.45)
        for x in [CGFloat(147), 150, 153] {
            stroke([CGPoint(x: 150, y: 25), CGPoint(x: x, y: 25 + tassel * 8)],
                   in: context, color: Color(hex: 0xD97454), width: 0.9)
        }
    }

    func reunionTable(in context: GraphicsContext, progress: CGFloat) {
        let left = 153 - (1 - progress) * 34
        let right = 209 + (1 - progress) * 34
        metal(oval(184, 27, 64, 5.3), in: context, tint: Color(hex: 0xAD654F),
              from: CGPoint(x: 140, y: 23), to: CGPoint(x: 221, y: 35))
        for (index, x) in [left, right].enumerated() {
            let bowl = Path { path in
                path.move(to: CGPoint(x: x - 17, y: 17))
                path.addQuadCurve(to: CGPoint(x: x + 17, y: 17), control: CGPoint(x: x, y: 13))
                path.addQuadCurve(to: CGPoint(x: x - 17, y: 17), control: CGPoint(x: x, y: 38))
                path.closeSubpath()
            }
            metal(bowl, in: context, tint: Color(hex: index == 0 ? 0xB489A7 : 0xC79268),
                  from: CGPoint(x: x - 14, y: 13), to: CGPoint(x: x + 14, y: 29))
            context.stroke(oval(x, 17, 16.8, 2.7), with: .color(gold), lineWidth: 0.9)
        }
        for offset in [CGFloat(0), 4] {
            stroke([CGPoint(x: 51, y: 10 + offset), CGPoint(x: 112, y: 29 + offset)],
                   in: context, color: ivory.opacity(0.82), width: 1.25)
        }
    }

    func palaceLanterns(in context: GraphicsContext, progress: CGFloat) {
        let locations: [(CGFloat, CGFloat)] = [(78, 0.72), (149, 1), (224, 0.84)]
        for (index, lamp) in locations.enumerated() {
            var hanging = context
            let angle = sin(progress * 2 * .pi + CGFloat(index) * 0.55) * 0.15 * (1 - progress)
            hanging.translateBy(x: lamp.0, y: 4)
            hanging.rotate(by: .radians(Double(angle)))
            hanging.scaleBy(x: lamp.1, y: lamp.1)
            stroke([.zero, CGPoint(x: 0, y: 7)], in: hanging, color: gold, width: 0.8)
            metal(oval(0, 16, 17, 9.1), in: hanging, tint: Color(hex: 0xC44E41),
                  from: CGPoint(x: -15, y: 8), to: CGPoint(x: 13, y: 25))
            for offset in sides {
                let x = offset * 6
                let rib = Path { path in
                    path.move(to: CGPoint(x: x, y: 8.3))
                    path.addQuadCurve(to: CGPoint(x: x, y: 23.7), control: CGPoint(x: x * 1.9, y: 16))
                }
                hanging.stroke(rib, with: .color(gold), lineWidth: 0.65)
            }
            for y in [CGFloat(7), 25] {
                stroke([CGPoint(x: -6, y: y), CGPoint(x: 6, y: y)], in: hanging, color: gold, width: 1.35)
            }
            stroke([CGPoint(x: 0, y: 25), CGPoint(x: 2, y: 31)], in: hanging, color: gold, width: 0.95)
        }
    }

    func willow(in context: GraphicsContext, progress: CGFloat) {
        let gust = sin(progress * .pi * 2) * (1 - progress) * 5
        let bough = Path { path in
            path.move(to: CGPoint(x: 25, y: 8))
            path.addQuadCurve(to: CGPoint(x: 169, y: 9), control: CGPoint(x: 103, y: -1))
        }
        context.stroke(bough, with: .color(gold), style: StrokeStyle(lineWidth: 1.35, lineCap: .round))
        for branch in 0..<7 {
            let x = 50 + CGFloat(branch) * 17
            let h = CGFloat(15 + (branch * 11) % 13)
            let twig = Path { path in
                path.move(to: CGPoint(x: x, y: 6))
                path.addQuadCurve(to: CGPoint(x: x - 10 + gust, y: h + 3),
                                  control: CGPoint(x: x + 5, y: h * 0.63))
            }
            context.stroke(twig, with: .color(gold.opacity(0.78)), lineWidth: 0.7)
            let base = CGPoint(x: x - 7 + gust * 0.66, y: h - 1)
            inlay(in: context, from: base, to: CGPoint(x: x - 15 + gust, y: h + 7),
                  width: 2.7, index: branch.isMultiple(of: 2) ? 0 : 3)
        }
        for line in 0..<4 {
            let x = 172 + CGFloat(line) * 16
            let y = 22 + CGFloat(line % 3) * 3
            stroke([CGPoint(x: x, y: y), CGPoint(x: x + 23, y: y - 0.8)],
                   in: context, color: Color(hex: 0xBED9D0).opacity(0.59), width: 0.8)
        }
    }

    func brassGears(in context: GraphicsContext, progress: CGFloat) {
        gear(in: context, center: CGPoint(x: 133, y: 18.5), radius: 14, teeth: 10, turn: progress * 1.18)
        gear(in: context, center: CGPoint(x: 160, y: 20), radius: 11, teeth: 8, turn: -progress * 1.47)
        for direction in sides {
            let x: CGFloat = direction < 0 ? 67 : 186
            stroke([CGPoint(x: x, y: 18.5), CGPoint(x: x + 47, y: 18.5)], in: context, color: gold.opacity(0.72), width: 0.8)
            for offset in 0..<7 {
                let tick = x + CGFloat(offset) * 7
                stroke([CGPoint(x: tick, y: 18.5), CGPoint(x: tick, y: offset.isMultiple(of: 3) ? 13 : 15.5)],
                       in: context, color: gold.opacity(0.67), width: 0.7)
            }
        }
    }

    func gear(in context: GraphicsContext, center: CGPoint, radius: CGFloat, teeth: Int, turn: CGFloat) {
        var path = Path()
        for step in 0..<(teeth * 4) {
            let angle = turn + CGFloat(step) * 2 * .pi / CGFloat(teeth * 4)
            let outside = step % 4 == 1 || step % 4 == 2
            let point = radial(center, outside ? radius : radius * 0.82, angle)
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        metal(path, in: context, tint: Color(hex: 0xB28147), from: radial(center, radius, -.pi / 2),
              to: radial(center, radius, .pi / 2))
        context.stroke(oval(center.x, center.y, radius * 0.52, radius * 0.52), with: .color(antique), lineWidth: 0.9)
        context.fill(oval(center.x, center.y, radius * 0.22, radius * 0.22), with: .color(Color(hex: 0x422832)))
    }

    func dragonBoat(in context: GraphicsContext, progress: CGFloat) {
        var boat = context
        boat.translateBy(x: 48 + 104 * progress, y: 0)
        let hull = Path { path in
            path.move(to: CGPoint(x: 0, y: 19))
            path.addQuadCurve(to: CGPoint(x: 73, y: 16), control: CGPoint(x: 39, y: 24))
            path.addQuadCurve(to: CGPoint(x: 62, y: 26), control: CGPoint(x: 75, y: 24))
            path.addQuadCurve(to: CGPoint(x: 0, y: 19), control: CGPoint(x: 37, y: 31))
            path.closeSubpath()
        }
        metal(hull, in: boat, tint: Color(hex: 0xBFA56E), from: CGPoint(x: 1, y: 16), to: CGPoint(x: 41, y: 28))
        let head = Path { path in
            path.move(to: CGPoint(x: 66, y: 21))
            path.addLine(to: CGPoint(x: 67, y: 10))
            path.addQuadCurve(to: CGPoint(x: 78, y: 9), control: CGPoint(x: 73, y: 3))
            path.addLine(to: CGPoint(x: 86, y: 12))
            path.addLine(to: CGPoint(x: 80, y: 16))
            path.addQuadCurve(to: CGPoint(x: 72, y: 23), control: CGPoint(x: 76, y: 19))
            path.closeSubpath()
        }
        metal(head, in: boat, tint: Color(hex: 0xBF6846), from: CGPoint(x: 75, y: 7), to: CGPoint(x: 75, y: 22))
        boat.fill(oval(77.5, 10.4, 0.85, 0.85), with: .color(Color(hex: 0x532731)))
        stroke([CGPoint(x: 70, y: 9), CGPoint(x: 66, y: 5), CGPoint(x: 69, y: 4)], in: boat, color: gold, width: 0.75)
        for index in 0..<5 {
            let x = 17 + CGFloat(index) * 8.2
            let paddle = sin(progress * .pi * 3 + CGFloat(index) * 0.27) * 4 * (1 - progress)
            stroke([CGPoint(x: x, y: 17), CGPoint(x: x - 6 + paddle, y: 29)],
                   in: boat, color: ivory, width: 0.78)
        }
        for offset in [CGFloat(0), 4.2] {
            let wake = Path { path in
                path.move(to: CGPoint(x: 45, y: 27 + offset))
                path.addQuadCurve(to: CGPoint(x: 168 + 57 * progress, y: 27 + offset),
                                  control: CGPoint(x: 121, y: 32 + offset))
            }
            context.stroke(wake, with: .color(Color(hex: 0xA7D9CD).opacity(0.69)), lineWidth: 0.85)
        }
    }

    func autumnMoon(in context: GraphicsContext, progress: CGFloat) {
        let y = 29 - 10 * progress
        let radius = 8.5 + 4 * progress
        let moon = oval(205, y, radius, radius)
        metal(moon, in: context, tint: Color(hex: 0xE2CAAE),
              from: CGPoint(x: 200, y: y - radius), to: CGPoint(x: 214, y: y + radius))
        context.stroke(oval(205, y, radius + 2.3, radius + 2.3), with: .color(gold.opacity(0.60)), lineWidth: 0.7)
        let sprig = Path { path in
            path.move(to: CGPoint(x: 59, y: 27))
            path.addQuadCurve(to: CGPoint(x: 175, y: 13), control: CGPoint(x: 121, y: 32))
        }
        context.stroke(sprig, with: .color(gold), lineWidth: 0.9)
        for index in 0..<5 {
            let x = 75 + CGFloat(index) * 19
            let base = CGPoint(x: x, y: 26 - CGFloat(index) * 1.55)
            inlay(in: context, from: base, to: CGPoint(x: x - 6, y: base.y - 8), width: 2.25, index: index)
            blossom(in: context, at: CGPoint(x: x + 3, y: base.y - 6.5), size: 4.4, index: index)
        }
    }

    func gateRoof(in context: GraphicsContext, progress: CGFloat) {
        let wall = Path(roundedRect: CGRect(x: 100, y: 21, width: 100, height: 8), cornerRadius: 1)
        metal(wall, in: context, tint: Color(hex: 0xA64A3C), from: CGPoint(x: 111, y: 20), to: CGPoint(x: 191, y: 29))
        for tier in 0..<3 {
            let y = 21 - CGFloat(tier) * 6
            let width = 47 - CGFloat(tier) * 11
            let roof = Path { path in
                path.move(to: CGPoint(x: 150 - width, y: y))
                path.addQuadCurve(to: CGPoint(x: 130 + CGFloat(tier) * 5, y: y - 4),
                                  control: CGPoint(x: 119, y: y - 2))
                path.addLine(to: CGPoint(x: 170 - CGFloat(tier) * 5, y: y - 4))
                path.addQuadCurve(to: CGPoint(x: 150 + width, y: y), control: CGPoint(x: 181, y: y - 2))
            }
            let stage = min(1, max(0, (progress - 0.19 * CGFloat(tier)) * 1.95))
            context.stroke(roof, with: .color(antique), lineWidth: 1.2)
            context.stroke(roof.trimmedPath(from: (1 - stage) / 2, to: (1 + stage) / 2),
                           with: .color(ivory), style: StrokeStyle(lineWidth: 1.35, lineCap: .round))
        }
        for x in [CGFloat(62), 237] {
            stroke([CGPoint(x: x, y: 11), CGPoint(x: x, y: 30)], in: context, color: gold, width: 0.95)
            let flag = Path { path in
                path.move(to: CGPoint(x: x, y: 11))
                path.addQuadCurve(to: CGPoint(x: x + 15, y: 13), control: CGPoint(x: x + 8, y: 8))
                path.addLine(to: CGPoint(x: x + 14, y: 20))
                path.addQuadCurve(to: CGPoint(x: x, y: 19), control: CGPoint(x: x + 5, y: 16))
                path.closeSubpath()
            }
            context.fill(flag, with: .color(Color(hex: 0xBE5549)))
        }
    }

    func metal(_ path: Path, in context: GraphicsContext, tint: Color, from start: CGPoint, to end: CGPoint) {
        context.fill(path, with: .linearGradient(
            Gradient(stops: [.init(color: antique, location: 0), .init(color: ivory, location: 0.33),
                             .init(color: tint, location: 0.48), .init(color: tint, location: 0.87),
                             .init(color: gold, location: 1)]),
            startPoint: start, endPoint: end
        ))
        context.stroke(path, with: .color(gold), lineWidth: 0.65)
    }

    func reveal(_ path: Path, progress: CGFloat, in context: GraphicsContext, width: CGFloat) {
        let drawn = path.trimmedPath(from: 0, to: progress)
        context.stroke(drawn, with: .color(Color(hex: 0xB33937)),
                       style: StrokeStyle(lineWidth: width + 1.3, lineCap: .round))
        context.stroke(drawn, with: .color(gold), style: StrokeStyle(lineWidth: width * 0.48, lineCap: .round))
    }

    func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }

    func stroke(_ vertices: [CGPoint], in context: GraphicsContext, color: Color, width: CGFloat) {
        guard let first = vertices.first else { return }
        let path = Path { path in
            path.move(to: first)
            for vertex in vertices.dropFirst() { path.addLine(to: vertex) }
        }
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
}
