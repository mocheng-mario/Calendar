import SwiftUI

struct CalendarRedlineBackdrop: View {
    let lines: CalendarThemeRules.SpeedLines

    var body: some View {
        Canvas { context, size in
            let unit = min(size.width, size.height)
            guard unit > 0, let stripe = Color(themeHex: lines.stripe),
                  let highlight = Color(themeHex: lines.highlight) else { return }

            // 实色留在底边，进入日期格后迅速降低饱和色的覆盖率。
            func slash(x: CGFloat, foot: CGFloat, reach: CGFloat, height: CGFloat, color: Color) {
                let heel = CGPoint(x: x, y: size.height)
                let tip = CGPoint(x: x + reach, y: size.height - height)
                var path = Path()
                path.move(to: heel)
                path.addLine(to: CGPoint(x: x + foot, y: size.height))
                path.addLine(to: tip)
                path.closeSubpath()
                let paint = Gradient(stops: [.init(color: color, location: 0),
                                             .init(color: color.opacity(0.30), location: 0.21),
                                             .init(color: color.opacity(0.08), location: 1)])
                context.fill(path, with: .linearGradient(paint, startPoint: heel, endPoint: tip))
            }
            slash(x: -unit * 0.18, foot: unit * 0.27, reach: unit * 0.62, height: unit * 0.63, color: stripe)
            slash(x: unit * 0.02, foot: unit * 0.065, reach: unit * 0.41, height: unit * 0.42, color: highlight)
            slash(x: unit * 0.095, foot: unit * 0.035, reach: unit * 0.26, height: unit * 0.28, color: stripe)

            // 表盘偏向右下角，给中间几列的农历文字留白。
            let hub = CGPoint(x: size.width * 0.965, y: size.height * 0.94)
            let radius = unit * 0.32
            func dialPoint(_ degrees: CGFloat, _ fraction: CGFloat) -> CGPoint {
                let radians = degrees * .pi / 180
                return CGPoint(x: hub.x + cos(radians) * radius * fraction,
                               y: hub.y + sin(radians) * radius * fraction)
            }
            for index in 0..<26 {
                let angle = 167 + CGFloat(index) * 5.6
                let inRedZone = index >= 18
                let major = index.isMultiple(of: 5)
                var tick = Path()
                tick.move(to: dialPoint(angle, inRedZone ? 0.80 : (major ? 0.84 : 0.94)))
                tick.addLine(to: dialPoint(angle, 1))
                context.stroke(tick, with: .color(stripe.opacity(inRedZone ? 0.64 : 0.31)),
                               lineWidth: inRedZone ? max(2, radius * 0.055) : (major ? 2 : 1))
            }
            var rim = Path()
            rim.addArc(center: hub, radius: radius * 1.07, startAngle: .degrees(167),
                       endAngle: .degrees(307), clockwise: false)
            context.stroke(rim, with: .color(stripe.opacity(0.27)), lineWidth: 1)

            var needle = Path()
            needle.move(to: dialPoint(225, 0.065))
            needle.addLine(to: dialPoint(276, 0.96))
            needle.addLine(to: dialPoint(345, 0.09))
            needle.closeSubpath()
            context.fill(needle, with: .linearGradient(Gradient(colors: [stripe, highlight]),
                                                       startPoint: hub, endPoint: dialPoint(276, 0.96)))
            let cap = CGRect(x: hub.x - 3, y: hub.y - 3, width: 6, height: 6)
            context.fill(Path(ellipseIn: cap), with: .color(stripe))

            var tabs = Path()
            for index in 0..<6 {
                let x = size.width * 0.55 + CGFloat(index) * 8
                tabs.move(to: CGPoint(x: x, y: 0))
                tabs.addLine(to: CGPoint(x: x + 6, y: 0))
                tabs.addLine(to: CGPoint(x: x + 3, y: 4))
                tabs.addLine(to: CGPoint(x: x - 3, y: 4))
                tabs.closeSubpath()
            }
            context.fill(tabs, with: .color(stripe))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
