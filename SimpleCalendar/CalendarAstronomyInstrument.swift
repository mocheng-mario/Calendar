import SwiftUI

enum CalendarAstronomyEvent: String, Decodable {
    case midAutumn, winterSolstice
}

struct CalendarAstronomyInstrument: View {
    static let compactHeight: CGFloat = 40
    static let regularHeight: CGFloat = 50

    let lunarDate: LunarDate?
    let presentation: CalendarScenePlayback.Presentation?
    let height: CGFloat

    private let brass = Color(hex: 0xE4B977)
    private let fadedBrass = Color(hex: 0x9F825C)
    private let ivory = Color(hex: 0xF4ECD9)
    private let slate = Color(hex: 0xA9BDD0)
    private var event: CalendarAstronomyEvent? { presentation?.scene.astronomyEvent }
    private var lunarCaption: String {
        lunarDate.map { "农历\($0.monthName)\($0.dayName)" } ?? "农历日期不可用"
    }
    private var title: String {
        switch event {
        case .winterSolstice: return "冬至"
        case .midAutumn: return "中秋节"
        case nil: return "月相示意"
        }
    }
    private var caption: String {
        switch event {
        case .winterSolstice: return "二十四节气"
        case .midAutumn: return "\(lunarCaption) · 月相示意"
        case nil: return lunarCaption
        }
    }

    var body: some View {
        HStack(spacing: 9) {
            Group {
                if let presentation, event != nil, presentation.startTime != nil {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { _ in
                        let progress = min(1, CGFloat(presentation.time * 1000 / Double(presentation.scene.durationMs)))
                        dial(progress: progress)
                    }
                } else {
                    dial(progress: 1)
                }
            }
            .frame(width: height + 17, height: height)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(ivory)
                Text(caption)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(slate)
            }
            .lineLimit(1)
            .layoutPriority(1)

            Spacer(minLength: 4)

            if event == .winterSolstice || lunarDate != nil {
                VStack(alignment: .trailing, spacing: 4) {
                    Text(event == .winterSolstice ? "小寒 — 冬至" : "朔 · 望 · 朔")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(slate)
                        .lineLimit(1)
                    indexScale
                        .frame(width: 73, height: 9)
                }
            }
        }
        .padding(.leading, 5)
        .padding(.trailing, 11)
        .frame(height: height)
        .background {
            RoundedRectangle(cornerRadius: 7).fill(
                LinearGradient(colors: [Color(hex: 0x263B54), Color(hex: 0x142439)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            )
        }
        .overlay {
            RoundedRectangle(cornerRadius: 7)
                .strokeBorder(fadedBrass.opacity(0.64))
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title)，\(caption)")
    }

    private var indexScale: some View {
        Canvas { context, size in
            let isSolar = event == .winterSolstice
            let count = isSolar ? CalendarThemeRules.solarTermsInDateOrder.count : 30
            let index = isSolar ? (winterIndex ?? 0) : (lunarDate?.day ?? 1) - 1
            guard count > 1 else { return }
            var marks = Path()
            for tick in 0..<count {
                let x = 1 + (size.width - 2) * CGFloat(tick) / CGFloat(count - 1)
                let length: CGFloat = tick.isMultiple(of: isSolar ? 6 : 7) ? 5 : 2.5
                marks.move(to: CGPoint(x: x, y: size.height))
                marks.addLine(to: CGPoint(x: x, y: size.height - length))
            }
            context.stroke(marks, with: .color(fadedBrass), lineWidth: 0.65)
            let x = 1 + (size.width - 2) * CGFloat(index) / CGFloat(count - 1)
            var needle = Path()
            needle.move(to: CGPoint(x: x - 2.5, y: 0))
            needle.addLine(to: CGPoint(x: x + 2.5, y: 0))
            needle.addLine(to: CGPoint(x: x, y: 4))
            needle.closeSubpath()
            context.fill(needle, with: .color(brass))
        }
    }

    private var winterIndex: Int? {
        CalendarThemeRules.solarTermsInDateOrder.firstIndex { $0.id == "winterSolstice" }
    }

    private func dial(progress: CGFloat) -> some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width * 0.48, y: size.height / 2)
            let radius = (size.height - 8) / 2
            context.fill(circle(center, radius: radius), with: .color(Color(hex: 0x0E1B2D)))
            context.stroke(circle(center, radius: radius), with: .color(fadedBrass), lineWidth: 0.75)
            context.stroke(circle(center, radius: radius - 5), with: .color(fadedBrass.opacity(0.55)), lineWidth: 0.65)

            let ticks = CalendarThemeRules.solarTermsInDateOrder.count
            var marks = Path()
            for index in 0..<ticks {
                let angle = dialAngle(index, count: ticks)
                let distance: CGFloat = index.isMultiple(of: 6) ? 3.8 : 2.2
                marks.move(to: radial(center, radius - 1, angle))
                marks.addLine(to: radial(center, radius - distance - 1, angle))
            }
            context.stroke(marks, with: .color(fadedBrass), lineWidth: 0.72)

            let ease = 1 - (1 - progress) * (1 - progress)
            if event == .winterSolstice {
                sun(in: context, center: center, radius: radius, progress: ease, count: ticks)
            } else if let lunarDate {
                let scale: CGFloat = event == .midAutumn ? 0.43 + 0.22 * ease : 0.45
                moon(in: context, center: center, radius: radius * scale, lunarDay: lunarDate.day)
            }
        }
        .accessibilityHidden(true)
    }

    private func moon(in context: GraphicsContext, center: CGPoint, radius: CGFloat, lunarDay: Int) {
        let disc = circle(center, radius: radius)
        context.fill(disc, with: .color(Color(hex: 0x26394E)))
        context.stroke(disc, with: .color(slate.opacity(0.65)), lineWidth: 0.6)
        guard lunarDay > 1 else { return }

        // A diagram based on the lunar day. The terminator runs from one pole to the other.
        let waxing = lunarDay <= 15
        let age = waxing ? CGFloat(lunarDay - 1) / 14 : CGFloat(lunarDay - 15) / 16
        let terminator = cos((waxing ? age : 1 + age) * .pi)
        let direction: CGFloat = waxing ? 1 : -1
        var illuminated = Path()
        illuminated.move(to: CGPoint(x: center.x, y: center.y - radius))
        for index in 1...24 {
            let angle = CGFloat(index) * .pi / 24
            illuminated.addLine(to: CGPoint(x: center.x + direction * sin(angle) * radius,
                                            y: center.y - cos(angle) * radius))
        }
        for index in (0..<24).reversed() {
            let angle = CGFloat(index) * .pi / 24
            illuminated.addLine(to: CGPoint(x: center.x + direction * sin(angle) * radius * terminator,
                                            y: center.y - cos(angle) * radius))
        }
        illuminated.closeSubpath()

        var lit = context
        lit.clip(to: illuminated)
        lit.fill(disc, with: .radialGradient(Gradient(colors: [ivory, Color(hex: 0xCCB38A)]),
                                            center: CGPoint(x: center.x - radius * 0.28, y: center.y - radius * 0.3),
                                            startRadius: 0, endRadius: radius * 1.55))
        let craters: [(CGFloat, CGFloat, CGFloat)] = [
            (-0.38, -0.19, 0.24), (0.19, 0.21, 0.18), (0.30, -0.39, 0.11), (-0.27, 0.45, 0.08)
        ]
        for (x, y, r) in craters {
            let crater = CGPoint(x: center.x + x * radius, y: center.y + y * radius)
            lit.fill(circle(crater, radius: radius * r), with: .color(Color(hex: 0x736B65).opacity(0.22)))
        }
    }

    private func sun(in context: GraphicsContext, center: CGPoint, radius: CGFloat,
                     progress: CGFloat, count: Int) {
        guard let winterIndex, count > 0 else { return }
        let target = dialAngle(winterIndex, count: count)
        let angle = target - (1 - progress) * .pi * 0.65
        let position = radial(center, radius - 7, angle)
        var hand = Path()
        hand.move(to: center)
        hand.addLine(to: position)
        context.stroke(hand, with: .color(brass.opacity(0.86)), lineWidth: 1.05)
        context.fill(circle(center, radius: 2), with: .color(brass))
        context.fill(circle(position, radius: radius * 0.20), with: .radialGradient(
            Gradient(colors: [Color(hex: 0xFFF0B9), Color(hex: 0xD3944E)]),
            center: position, startRadius: 0, endRadius: radius * 0.20
        ))
        let outer = radial(center, radius, target)
        context.fill(circle(outer, radius: 1.7), with: .color(brass))
    }

    private func circle(_ center: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    private func radial(_ center: CGPoint, _ radius: CGFloat, _ angle: CGFloat) -> CGPoint {
        CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
    }

    private func dialAngle(_ index: Int, count: Int) -> CGFloat {
        CGFloat(index) / CGFloat(count) * 2 * .pi - .pi / 2
    }
}
