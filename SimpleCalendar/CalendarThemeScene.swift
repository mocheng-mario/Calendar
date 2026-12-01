import Foundation
import SwiftUI
import os

struct CalendarThemeScene: Decodable, Equatable {
    enum End: String, Decodable { case hold, restore }

    struct Palette: Decodable, Equatable {
        let dayNumber: String
        let daySubtitle: String
        let weekendNumber: String?
        let monthTitle: String
        let buttonForeground: String
        let buttonBackground: String
        let toolbarBackground: String
        let accent: String
    }

    struct Layer: Decodable, Equatable {
        enum Kind: String, Decodable { case gradient, fireworks, windowFlower }
        let type: Kind
        let colors: [String]
        let startMs: Int?
        let count: Int?
    }

    struct Cue: Decodable, Equatable {
        enum Target: String, Decodable { case monthTitle, selectedDate, buttons }
        enum Effect: String, Decodable { case glow, pulse }
        let atMs: Int
        let target: Target
        let effect: Effect
    }

    let durationMs: Int
    let end: End
    let palette: Palette
    let layers: [Layer]
    let cues: [Cue]?

    func validate(_ path: String) throws {
        guard (1...10_000).contains(durationMs), (1...16).contains(layers.count), (cues?.count ?? 0) <= 8 else {
            throw CalendarThemeError.invalid("\(path) 的时长、图层或同步提示超出范围。")
        }
        guard let first = layers.first, first.type == .gradient, (first.startMs ?? 0) == 0 else {
            throw CalendarThemeError.invalid("\(path) 需要从首帧显示底色。请将 gradient 图层放在第一项。")
        }
        try CalendarThemeRules.validateColors([
            palette.dayNumber, palette.daySubtitle, palette.weekendNumber, palette.monthTitle,
            palette.buttonForeground, palette.buttonBackground, palette.toolbarBackground, palette.accent
        ], at: path + ".palette")
        for (index, layer) in layers.enumerated() {
            let layerPath = path + ".layers[\(index)]"
            let countRange: ClosedRange<Int>
            switch layer.type {
            case .gradient:
                countRange = 1...1
            case .fireworks:
                countRange = 1...96
            case .windowFlower:
                countRange = 4...16
            }
            let maximumColors = layer.type == .windowFlower ? 3 : 6
            guard (2...maximumColors).contains(layer.colors.count),
                  (0..<durationMs).contains(layer.startMs ?? 0),
                  (layer.count.map { countRange.contains($0) } ?? true) else {
                throw CalendarThemeError.invalid("\(layerPath) 的颜色数量、起始时间或图形数量无效。")
            }
            try CalendarThemeRules.validateColors(layer.colors.map { Optional($0) }, at: layerPath)
        }
        for cue in cues ?? [] {
            guard (0..<durationMs).contains(cue.atMs) else {
                throw CalendarThemeError.invalid("\(path) 的同步提示必须位于场景时长内。")
            }
            guard (cue.target == .selectedDate) == (cue.effect == .pulse) else {
                throw CalendarThemeError.invalid("\(path) 的日期提示支持 pulse，标题和按钮支持 glow。")
            }
        }
    }
}

@MainActor
final class CalendarScenePlayback: ObservableObject {
    enum Host: String { case calendar, settings }
    enum Exit: String { case replaced, dateChanged, monthChanged, appearanceChanged, themeChanged, tabChanged, previewChanged, closed, finished }

    struct Presentation {
        let id: UUID
        let scene: CalendarThemeScene
        var startTime: TimeInterval?
        var activeCues: [CalendarThemeScene.Cue]

        var time: TimeInterval {
            let duration = Double(scene.durationMs) / 1000
            return startTime.map { min(duration, ProcessInfo.processInfo.systemUptime - $0) } ?? duration
        }

        func hasCue(_ target: CalendarThemeScene.Cue.Target, effect: CalendarThemeScene.Cue.Effect) -> Bool {
            activeCues.contains { $0.target == target && $0.effect == effect }
        }
    }

    @Published private(set) var isVisible = false
    @Published private(set) var presentation: Presentation?

    private let host: Host
    private var playbackTask: Task<Void, Never>?
    private var signpostID: OSSignpostID?
    private static let log = OSLog(subsystem: "local.calendar.app", category: "ThemeMemory")
    private static let cueDurationMs = 240

    init(host: Host) { self.host = host }

    func setVisible(_ visible: Bool) {
        guard visible != isVisible else { return }
        if !visible { release(.closed) }
        isVisible = visible
    }

    func play(_ scene: CalendarThemeScene, reduceMotion: Bool) {
        guard isVisible else { return }
        release(.replaced)
        let id = UUID()
        let signpost = OSSignpostID(log: Self.log)
        signpostID = signpost
        os_signpost(.begin, log: Self.log, name: "Theme Scene", signpostID: signpost,
                    "host=%{public}@ layers=%{public}d", host.rawValue as NSString, Int32(scene.layers.count))
        let cues = scene.cues ?? []
        guard !reduceMotion else {
            presentation = Presentation(id: id, scene: scene, startTime: nil, activeCues: [])
            os_signpost(.event, log: Self.log, name: "Theme Playback Stopped", signpostID: signpost,
                        "host=%{public}@ reason=reduceMotion", host.rawValue as NSString)
            return
        }

        let start = ProcessInfo.processInfo.systemUptime
        presentation = Presentation(id: id, scene: scene, startTime: start, activeCues: cues.filter { $0.atMs == 0 })
        let duration = scene.durationMs
        let events = Set(cues.flatMap { [$0.atMs, min(duration, $0.atMs + Self.cueDurationMs)] } + [duration]).sorted()
        playbackTask = Task { [weak self] in
            for event in events where event > 0 {
                let delay = start + Double(event) / 1000 - ProcessInfo.processInfo.systemUptime
                if delay > 0 {
                    do { try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
                    catch { return }
                }
                guard !Task.isCancelled, let self, self.presentation?.id == id else { return }
                let elapsed = max(event, Int((ProcessInfo.processInfo.systemUptime - start) * 1000))
                if elapsed >= duration {
                    self.finish()
                    return
                }
                let active = cues.filter {
                    $0.atMs <= elapsed && elapsed < $0.atMs + Self.cueDurationMs
                }
                if self.presentation?.activeCues != active { self.presentation?.activeCues = active }
            }
        }
    }

    func release(_ reason: Exit) {
        let wasPlaying = presentation?.startTime != nil
        playbackTask?.cancel()
        playbackTask = nil
        presentation = nil
        if let signpostID {
            if wasPlaying {
                os_signpost(.event, log: Self.log, name: "Theme Playback Stopped", signpostID: signpostID,
                            "host=%{public}@ reason=%{public}@", host.rawValue as NSString, reason.rawValue as NSString)
            }
            os_signpost(.end, log: Self.log, name: "Theme Scene", signpostID: signpostID,
                        "host=%{public}@ reason=%{public}@", host.rawValue as NSString, reason.rawValue as NSString)
            self.signpostID = nil
        }
    }

    private func finish() {
        playbackTask = nil
        guard var held = presentation else { return }
        if held.scene.end == .restore {
            release(.finished)
            return
        }

        if let signpostID {
            os_signpost(.event, log: Self.log, name: "Theme Playback Stopped", signpostID: signpostID,
                        "host=%{public}@ reason=finished", host.rawValue as NSString)
        }
        held.startTime = nil
        held.activeCues = []
        presentation = held
    }
}

struct CalendarThemeSceneView: View {
    let presentation: CalendarScenePlayback.Presentation

    var body: some View {
        Group {
            if presentation.startTime != nil {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { _ in
                    canvas(at: presentation.time)
                }
            } else {
                canvas(at: presentation.time)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func canvas(at time: TimeInterval) -> some View {
        Canvas { context, size in
            let scene = presentation.scene
            let duration = Double(scene.durationMs) / 1000
            for layer in scene.layers {
                let start = Double(layer.startMs ?? 0) / 1000
                guard time >= start else { continue }
                let colors = layer.colors.compactMap { Color(themeHex: $0) }
                let localTime = time - start
                switch layer.type {
                case .gradient:
                    context.fill(Path(CGRect(origin: .zero, size: size)),
                                 with: .linearGradient(Gradient(colors: colors), startPoint: .zero,
                                                       endPoint: CGPoint(x: size.width, y: size.height)))
                case .fireworks:
                    Self.fireworks(in: context, size: size, time: localTime, colors: colors, count: layer.count ?? 56)
                case .windowFlower:
                    let progress = min(1, localTime / max(0.1, (duration - start) * 0.78))
                    Self.windowFlower(in: context, size: size, progress: progress, colors: colors, count: layer.count ?? 8)
                }
            }
        }
    }

    private static func fireworks(in context: GraphicsContext, size: CGSize, time: Double, colors: [Color], count: Int) {
        guard let firstColor = colors.first else { return }
        let unit = min(size.width, size.height)
        let bursts: [(CGFloat, CGFloat, Double, CGFloat)] = [(0.76, 0.30, 0, 0.30), (0.23, 0.67, 0.19, 0.25), (0.81, 0.81, 0.36, 0.20)]
        for (index, burst) in bursts.enumerated() {
            let age = time - burst.2
            guard age >= 0 else { continue }
            let phase = min(1, age / 0.94)
            let radius = unit * burst.3
            let center = CGPoint(x: size.width * burst.0, y: size.height * burst.1)
            let glow = colors[index % colors.count].opacity(0.29 - phase * 0.16)
            context.fill(circle(at: center, radius: radius * 1.28),
                         with: .radialGradient(Gradient(colors: [glow, .clear]), center: center,
                                               startRadius: 0, endRadius: radius * 1.28))
            for spark in 0..<count {
                let angle = Double(spark) * 2.39996
                let variation = Double((spark * 37 + index * 17) % 29) / 28
                let reach = radius * CGFloat(0.42 + variation * 0.58)
                let spread = 0.07 + 0.93 * (1 - pow(1 - phase, 2.5))
                let dx = CGFloat(cos(angle)) * reach * CGFloat(spread)
                let dy = CGFloat(sin(angle)) * reach * CGFloat(spread)
                let fall = unit * CGFloat(phase * phase * 0.08)
                let point = CGPoint(x: center.x + dx, y: center.y + dy + fall)
                let tail = CGFloat(0.42 + 0.36 * phase)
                var streak = Path()
                streak.move(to: CGPoint(x: center.x + dx * tail, y: center.y + dy * tail + fall * 0.67))
                streak.addLine(to: point)
                let color = colors[spark % colors.count]
                let opacity = 0.22 + 0.73 * pow(1 - phase, 0.46)
                context.stroke(streak, with: .color(color.opacity(opacity)),
                               style: StrokeStyle(lineWidth: CGFloat(0.7 + variation * 1.4), lineCap: .round))
                context.fill(circle(at: point, radius: CGFloat(0.6 + variation * 1.3)), with: .color(color.opacity(opacity)))
            }
            context.fill(circle(at: center, radius: CGFloat(3.4 * (1 - phase) + 0.6)),
                         with: .color(firstColor.opacity(0.7 - phase * 0.45)))
        }
    }

    private static func windowFlower(in context: GraphicsContext, size: CGSize, progress: Double,
                                     colors: [Color], count: Int) {
        guard colors.count >= 2 else { return }
        let trim = colors.last ?? colors[1]
        let unit = min(size.width, size.height)
        let spots: [(CGFloat, CGFloat, CGFloat, Double)] = [(0.78, 0.37, 0.245, 0), (0.20, 0.78, 0.185, 0.34)]
        for (x, y, scale, delay) in spots {
            let center = CGPoint(x: size.width * x, y: size.height * y)
            let base = unit * scale
            let fraction = max(0, (progress - delay) / (1 - delay))
            let spread = 1 - pow(1 - fraction, 3)
            func point(_ distance: CGFloat, _ angle: Double) -> CGPoint {
                CGPoint(x: center.x + CGFloat(cos(angle)) * distance, y: center.y + CGFloat(sin(angle)) * distance)
            }
            var frame = Path()
            for index in 0..<8 {
                let vertex = point(base * 1.13, Double(index) * .pi / 4 + .pi / 8)
                if index == 0 { frame.move(to: vertex) } else { frame.addLine(to: vertex) }
            }
            frame.closeSubpath()
            context.stroke(frame, with: .color(trim.opacity(0.79 * spread)), lineWidth: 1.3)
            for band in 0..<2 {
                let progress = max(0, spread - Double(band) * 0.22) / (1 - Double(band) * 0.22)
                let radius = base * CGFloat((band == 0 ? 1 : 0.61) * (0.28 + 0.72 * progress))
                let opacity = (band == 0 ? 0.85 : 0.94) * progress
                for index in 0..<count {
                    let angle = Double(index) * 2 * .pi / Double(count) + Double(band) * .pi / Double(count)
                    var petal = Path()
                    petal.move(to: point(radius * 0.22, angle))
                    petal.addQuadCurve(to: point(radius, angle), control: point(radius * 0.76, angle - 0.34))
                    petal.addQuadCurve(to: point(radius * 0.22, angle), control: point(radius * 0.76, angle + 0.34))
                    petal.closeSubpath()
                    context.fill(petal, with: .color(colors[band].opacity(opacity)))
                }
            }
            context.stroke(circle(at: center, radius: base * 0.13), with: .color(trim.opacity(spread)), lineWidth: 1.4)
        }
    }

    private static func circle(at point: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2))
    }
}

extension View {
    @ViewBuilder
    func calendarSceneButton(_ palette: CalendarThemeScene.Palette?, glow: Bool, bordered: Bool = false) -> some View {
        if let palette {
            buttonStyle(CalendarSceneButtonStyle(palette: palette, glow: glow))
        } else if bordered {
            buttonStyle(.bordered).controlSize(.small)
        } else {
            buttonStyle(.plain)
        }
    }
}

struct CalendarSceneButtonStyle: ButtonStyle {
    let palette: CalendarThemeScene.Palette
    let glow: Bool

    func makeBody(configuration: Configuration) -> some View {
        let accent = Color(themeHex: palette.accent) ?? .accentColor
        return configuration.label
            .foregroundStyle(Color(themeHex: palette.buttonForeground) ?? .primary)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background((Color(themeHex: palette.buttonBackground) ?? .clear).opacity(configuration.isPressed ? 0.64 : 1),
                        in: RoundedRectangle(cornerRadius: 5))
            .overlay {
                RoundedRectangle(cornerRadius: 5).strokeBorder(accent.opacity(glow ? 0.94 : 0.28))
                    .allowsHitTesting(false)
            }
            .shadow(color: glow ? accent.opacity(0.55) : .clear, radius: 4)
            .animation(.easeOut(duration: 0.15), value: glow)
    }
}
