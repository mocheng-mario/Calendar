import Foundation
import SwiftUI
import os

struct CalendarThemeScene: Decodable, Equatable {
    enum End: String, Decodable { case hold, restore }

    struct Palette: Decodable, Equatable {
        let dayNumber: String
        let daySubtitle: String
        let weekendNumber: String?
        let dayBackdrop: String?
        let selectedDateBackground: String?
        let monthTitle: String
        let buttonForeground: String
        let buttonBackground: String
        let toolbarBackground: String
        let accent: String
    }

    struct Layer: Decodable, Equatable {
        enum Kind: String, Decodable {
            case gradient, fireworks, windowFlower, woodcut, diorama
            case handDrawn
            case lanterns, floatingLanterns, dragonBoat, moon, sun, banners
            case rain, dew, sprouts, blossoms, wheat, waves, leaves, snow, aurora
        }
        let type: Kind
        let colors: [String]
        let startMs: Int?
        let count: Int?
        let printInPlace: Bool
        let motif: CalendarWoodcutArtwork.Motif?
        let diorama: CalendarDioramaArtwork.Subject?
        let handDrawn: CalendarHandDrawnArtwork.Subject?

        private enum CodingKeys: String, CodingKey { case type, colors, startMs, count, motif, printInPlace }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            let kind = try values.decode(Kind.self, forKey: .type)
            type = kind
            colors = try values.decode([String].self, forKey: .colors)
            startMs = try values.decodeIfPresent(Int.self, forKey: .startMs)
            count = try values.decodeIfPresent(Int.self, forKey: .count)
            printInPlace = kind == .woodcut ? (try values.decodeIfPresent(Bool.self, forKey: .printInPlace) ?? false) : false
            motif = kind == .woodcut ? try values.decode(CalendarWoodcutArtwork.Motif.self, forKey: .motif) : nil
            diorama = kind == .diorama ? try values.decode(CalendarDioramaArtwork.Subject.self, forKey: .motif) : nil
            handDrawn = kind == .handDrawn ? try values.decode(CalendarHandDrawnArtwork.Subject.self, forKey: .motif) : nil
        }
    }

    struct Cue: Decodable, Equatable {
        enum Target: String, Decodable { case monthTitle, selectedDate, buttons }
        enum Effect: String, Decodable { case glow, pulse, reveal }
        let atMs: Int
        let target: Target
        let effect: Effect
    }

    let localVideo: CalendarLocalClip?
    let durationMs: Int
    let end: End
    let palette: Palette
    let layers: [Layer]
    let cues: [Cue]?
    let astronomyEvent: CalendarAstronomyEvent?
    let lacquerFlower: CalendarLacquerFlower?
    let lacquerFestival: CalendarLacquerFestival?

    func validate(_ path: String) throws {
        guard (1...10_000).contains(durationMs), (1...16).contains(layers.count), (cues?.count ?? 0) <= 8 else {
            throw CalendarThemeError.invalid("\(path) 的时长、图层或同步提示超出范围。")
        }
        guard let first = layers.first, first.type == .gradient, (first.startMs ?? 0) == 0 else {
            throw CalendarThemeError.invalid("\(path) 需要从首帧显示底色。请将 gradient 图层放在第一项。")
        }
        try CalendarThemeRules.validateColors([
            palette.dayNumber, palette.daySubtitle, palette.weekendNumber, palette.dayBackdrop,
            palette.selectedDateBackground, palette.monthTitle,
            palette.buttonForeground, palette.buttonBackground, palette.toolbarBackground, palette.accent
        ], at: path + ".palette")
        for (index, layer) in layers.enumerated() {
            let layerPath = path + ".layers[\(index)]"
            let countRange: ClosedRange<Int>
            switch layer.type {
            case .gradient, .diorama, .handDrawn:
                countRange = 1...1
            case .fireworks:
                countRange = 1...96
            case .windowFlower:
                countRange = 4...16
            case .woodcut:
                countRange = 1...28
            case .lanterns, .floatingLanterns, .waves, .banners, .aurora:
                countRange = 1...10
            case .dragonBoat:
                countRange = 1...6
            case .moon, .sun, .rain, .dew, .sprouts, .blossoms, .wheat, .leaves, .snow:
                countRange = 1...40
            }
            let colorRange: ClosedRange<Int>
            switch layer.type {
            case .diorama: colorRange = 4...4
            case .woodcut: colorRange = 3...3
            case .handDrawn: colorRange = 6...6
            case .windowFlower: colorRange = 2...3
            default: colorRange = 2...6
            }
            guard colorRange.contains(layer.colors.count),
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
            let isDateEffect = cue.effect == .pulse || cue.effect == .reveal
            guard (cue.target == .selectedDate) == isDateEffect else {
                throw CalendarThemeError.invalid("\(path) 的日期提示支持 pulse 或 reveal，标题和按钮支持 glow。")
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

        func movieRequest(bookmark: Data, reduceMotion: Bool) -> CalendarMovieRequest? {
            scene.localVideo.map { CalendarMovieRequest(id: id, clip: $0, bookmark: bookmark, reduceMotion: reduceMotion) }
        }

        var time: TimeInterval {
            let duration = Double(scene.durationMs) / 1000
            return startTime.map { min(duration, ProcessInfo.processInfo.systemUptime - $0) } ?? duration
        }

        func hasCue(_ target: CalendarThemeScene.Cue.Target, effect: CalendarThemeScene.Cue.Effect) -> Bool {
            activeCues.contains { $0.target == target && $0.effect == effect }
        }

        var selectedDateLabelVisible: Bool? {
            guard let cue = scene.cues?.first(where: { $0.target == .selectedDate && $0.effect == .reveal }) else { return nil }
            return startTime == nil || activeCues.contains(cue) || time * 1000 >= Double(cue.atMs)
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
        endWork(.replaced) // Replace in one publication; never send the grid through "no scene" in between.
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
            if scene.end == .restore {
                let duration = UInt64(scene.durationMs) * 1_000_000
                playbackTask = Task { [weak self] in
                    do { try await Task.sleep(nanoseconds: duration) }
                    catch { return }
                    guard !Task.isCancelled, let self, self.presentation?.id == id else { return }
                    self.finish()
                }
            }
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
        guard presentation != nil || playbackTask != nil || signpostID != nil else { return }
        endWork(reason)
        if presentation != nil { presentation = nil }
    }

    private func endWork(_ reason: Exit) {
        let wasPlaying = presentation?.startTime != nil
        playbackTask?.cancel()
        playbackTask = nil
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

struct CalendarMonthStage: View {
    let presentation: CalendarScenePlayback.Presentation?
    let containsLocalMovies: Bool
    let request: CalendarMovieRequest?
    @Environment(\.calendarMoviePlateOpacity) private var movieOpacity

    var body: some View {
        ZStack {
            if let presentation, presentation.scene.localVideo == nil {
                CalendarThemeSceneView(presentation: presentation)
            }
            if containsLocalMovies {
                CalendarLocalMovieView(request: request) {
                    if let presentation, presentation.scene.localVideo != nil {
                        CalendarThemeSceneView(presentation: presentation)
                    }
                }
            }
            if let movieOpacity, let palette = presentation?.scene.palette,
               let plate = Color(themeHex: palette.dayBackdrop ?? palette.toolbarBackground) {
                // 月历和主题预览共用连续底板，避免文字底色将插画切成零散小块。
                plate.opacity(movieOpacity)
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct CalendarThemeSceneView: View {
    let presentation: CalendarScenePlayback.Presentation

    var body: some View {
        Group {
            if presentation.scene.localVideo != nil {
                // Called only for a confirmed missing/unreadable clip, not while the next clip loads.
                canvas(at: Double(presentation.scene.durationMs) / 1000)
            } else if presentation.startTime != nil {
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
                case .woodcut:
                    guard let motif = layer.motif else { continue }
                    let progress = CGFloat(min(1, localTime / (duration - start)))
                    CalendarWoodcutArtwork.draw(motif, in: context, size: size, colors: colors,
                                                progress: progress, count: layer.count ?? 10, printInPlace: layer.printInPlace)
                case .diorama:
                    guard let subject = layer.diorama else { continue }
                    let progress = CGFloat(min(1, localTime / (duration - start)))
                    CalendarDioramaArtwork.draw(subject, in: context, size: size, colors: colors, progress: progress)
                case .handDrawn:
                    guard let subject = layer.handDrawn else { continue }
                    let progress = CGFloat(min(1, localTime / (duration - start)))
                    CalendarHandDrawnArtwork.draw(subject, in: context, size: size, progress: progress, colors: colors)
                default:
                    let fraction = min(1, localTime / (duration - start))
                    let progress = CGFloat(1 - pow(1 - fraction, 2))
                    Self.drawPrismLayer(layer, in: context, size: size, progress: progress, colors: colors)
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

    private static func drawPrismLayer(_ layer: CalendarThemeScene.Layer, in context: GraphicsContext,
                                       size: CGSize, progress: CGFloat, colors: [Color]) {
        guard let primary = colors.first, let highlight = colors.last, size.width > 0, size.height > 0 else { return }
        switch layer.type {
        case .lanterns, .floatingLanterns:
            lanterns(in: context, size: size, progress: progress, colors: colors,
                     count: layer.count ?? 6, floating: layer.type == .floatingLanterns)
        case .moon, .sun:
            celestialDisk(in: context, size: size, progress: progress, primary: primary, highlight: highlight,
                          count: layer.count ?? 10, isMoon: layer.type == .moon)
        case .sprouts, .blossoms, .wheat:
            garden(layer.type, in: context, size: size, progress: progress, colors: colors, count: layer.count ?? 9)
        case .rain, .dew, .leaves, .snow:
            driftingMotifs(layer.type, in: context, size: size, progress: progress,
                           colors: colors, count: layer.count ?? 16)
        case .waves, .aurora, .banners:
            lightBands(layer.type, in: context, size: size, progress: progress, colors: colors, count: layer.count ?? 4)
        case .dragonBoat:
            dragonBoat(in: context, size: size, progress: progress, primary: primary, highlight: highlight,
                       oars: layer.count ?? 4)
        case .gradient, .fireworks, .windowFlower, .woodcut, .diorama, .handDrawn:
            break
        }
    }

    private static func lanterns(in context: GraphicsContext, size: CGSize, progress: CGFloat,
                                 colors: [Color], count: Int, floating: Bool) {
        let unit = min(size.width, size.height)
        for index in 0..<count {
            let offset = CGFloat(index) / CGFloat(count)
            let rise = max(0, (progress - 0.34 * offset) / (1 - 0.34 * offset))
            let radius = unit * (0.038 + CGFloat(index % 3) * 0.008)
            let x = size.width * (0.10 + 0.8 * (CGFloat(index) + 0.5) / CGFloat(count))
            let rest = CGFloat((index * 7) % 11) / 10
            let y = floating
                ? size.height * (1.04 - rise * (0.32 + 0.49 * rest))
                : size.height * (0.10 + rise * (0.13 + 0.31 * rest))
            let center = CGPoint(x: x, y: y)
            let ink = colors[index % colors.count]
            let light = colors[colors.count - 1]
            context.fill(circle(at: center, radius: radius * 2.4),
                         with: .radialGradient(Gradient(colors: [ink.opacity(0.36 * rise), .clear]),
                                               center: center, startRadius: 0, endRadius: radius * 2.4))

            let frame = CGRect(x: x - radius, y: y - radius * 0.82, width: radius * 2, height: radius * 1.64)
            let shell = floating ? Path(roundedRect: frame, cornerRadius: radius * 0.28) : Path(ellipseIn: frame)
            context.fill(shell, with: .linearGradient(Gradient(colors: [light.opacity(0.48 * rise), ink.opacity(0.34 * rise)]),
                                                       startPoint: CGPoint(x: x, y: frame.maxY), endPoint: CGPoint(x: x, y: frame.minY)))
            var seams = Path()
            if !floating {
                seams.move(to: CGPoint(x: x, y: size.height * 0.095))
                seams.addLine(to: CGPoint(x: x, y: frame.minY))
                seams.move(to: CGPoint(x: x, y: frame.maxY))
                seams.addLine(to: CGPoint(x: x, y: frame.maxY + radius * 0.65))
            }
            seams.addEllipse(in: frame.insetBy(dx: radius * 0.55, dy: 0))
            context.stroke(shell, with: .color(light.opacity(0.58 * rise)), lineWidth: 1)
            context.stroke(seams, with: .color(light.opacity(0.38 * rise)), lineWidth: 0.85)
        }
    }

    private static func celestialDisk(in context: GraphicsContext, size: CGSize, progress: CGFloat, primary: Color,
                                      highlight: Color, count: Int, isMoon: Bool) {
        let unit = min(size.width, size.height)
        let radius = unit * (isMoon ? 0.17 : 0.13)
        let center = CGPoint(x: size.width * (isMoon ? 0.76 : 0.25),
                             y: size.height * (0.64 - 0.30 * progress))
        context.fill(circle(at: center, radius: radius * 2.25),
                     with: .radialGradient(Gradient(colors: [primary.opacity(0.32 * progress), .clear]),
                                           center: center, startRadius: radius * 0.4, endRadius: radius * 2.25))
        let disk = circle(at: center, radius: radius)
        context.fill(disk, with: .radialGradient(Gradient(colors: [highlight.opacity(0.28 * progress), primary.opacity(0.12 * progress)]),
                                                 center: CGPoint(x: center.x - radius * 0.26, y: center.y - radius * 0.22),
                                                 startRadius: 0, endRadius: radius * 1.35))
        context.stroke(disk, with: .color(highlight.opacity(0.68 * progress)), lineWidth: 1.2)

        for index in 0..<count {
            let angle = CGFloat(index) * 2 * .pi / CGFloat(count) + (1 - progress) * 0.65
            let orbit = radius * (1.28 + CGFloat(index % 3) * 0.27)
            let point = CGPoint(x: center.x + cos(angle) * orbit, y: center.y + sin(angle) * orbit * (isMoon ? 0.88 : 1))
            var accent = Path()
            if isMoon {
                let twinkle = unit * (0.003 + CGFloat(index % 3) * 0.0017)
                accent.move(to: CGPoint(x: point.x - twinkle, y: point.y))
                accent.addLine(to: CGPoint(x: point.x + twinkle, y: point.y))
                accent.move(to: CGPoint(x: point.x, y: point.y - twinkle * 1.6))
                accent.addLine(to: CGPoint(x: point.x, y: point.y + twinkle * 1.6))
            } else {
                accent.move(to: point)
                accent.addLine(to: CGPoint(x: point.x + cos(angle) * radius * 0.31, y: point.y + sin(angle) * radius * 0.31))
            }
            context.stroke(accent, with: .color(highlight.opacity(0.55 * progress)),
                           style: StrokeStyle(lineWidth: isMoon ? 1 : 1.5, lineCap: .round))
        }
    }

    private static func garden(_ kind: CalendarThemeScene.Layer.Kind, in context: GraphicsContext, size: CGSize,
                               progress: CGFloat, colors: [Color], count: Int) {
        let unit = min(size.width, size.height)
        let spacing = size.width * 0.87 / CGFloat(count)
        for index in 0..<count {
            let delay = CGFloat(index % 5) * 0.075
            let growth = max(0, (progress - delay) / (1 - delay))
            let x = size.width * 0.065 + spacing * (CGFloat(index) + 0.5)
            let edge = abs(x / size.width - 0.5)
            let base = CGPoint(x: x, y: size.height * 1.015)
            let height = unit * (0.10 + edge * 0.45 + CGFloat((index * 3) % 7) * 0.021) * growth
            let lean = spacing * (index.isMultiple(of: 2) ? 0.38 : -0.33) * growth
            let top = CGPoint(x: x + lean, y: base.y - height)
            let ink = colors[index % colors.count]
            var stem = Path()
            stem.move(to: base)
            stem.addQuadCurve(to: top, control: CGPoint(x: x - lean, y: base.y - height * 0.55))
            context.stroke(stem, with: .color(ink.opacity(0.47 * growth)),
                           style: StrokeStyle(lineWidth: 1.35, lineCap: .round))

            if kind == .blossoms {
                let radius = unit * (0.018 + CGFloat(index % 3) * 0.005) * growth
                for petal in 0..<5 {
                    let angle = CGFloat(petal) * 2 * .pi / 5
                    let center = CGPoint(x: top.x + cos(angle) * radius, y: top.y + sin(angle) * radius)
                    context.fill(circle(at: center, radius: radius * 0.8), with: .color(ink.opacity(0.29 * growth)))
                }
                context.fill(circle(at: top, radius: radius * 0.53), with: .color(colors[colors.count - 1].opacity(0.64 * growth)))
            } else {
                let isWheat = kind == .wheat
                for pair in 0..<(isWheat ? 4 : 2) {
                    let baseY = top.y + height * (isWheat ? 0.09 + CGFloat(pair) * 0.09 : 0.16 + CGFloat(pair) * 0.30)
                    let length = min(spacing * 0.65, unit * 0.082) * growth * (isWheat ? 0.65 : 1)
                    let center = CGPoint(x: x + lean * 0.6, y: baseY)
                    for direction in [-1, 1] {
                        let tip = CGPoint(x: center.x + CGFloat(direction) * length, y: baseY - length * 0.65)
                        context.fill(leaf(from: center, to: tip, width: length * 0.29), with: .color(ink.opacity(0.59 * growth)))
                    }
                }
            }
        }
    }

    private static func driftingMotifs(_ kind: CalendarThemeScene.Layer.Kind, in context: GraphicsContext, size: CGSize,
                                       progress: CGFloat, colors: [Color], count: Int) {
        let unit = min(size.width, size.height)
        for index in 0..<count {
            let offset = CGFloat((index * 37 + 11) % 101) / 100
            let lane = CGFloat((index * 23 + 3) % 97) / 96
            let variation = CGFloat((index * 13) % 17) / 16
            let x = size.width * (0.04 + 0.92 * offset)
            let travel: CGFloat = kind == .rain ? 0.35 : 0.23
            let landing = size.height * (0.16 + 0.77 * lane)
            let point = CGPoint(x: x - unit * travel * (1 - progress) * 0.35,
                                y: landing - unit * travel * (1 - progress))
            let ink = colors[index % colors.count]
            let opacity = (0.30 + 0.24 * variation) * progress
            let radius = unit * (0.007 + 0.010 * variation)

            switch kind {
            case .rain:
                let drift = unit * (0.021 + 0.040 * variation)
                var drop = Path()
                drop.move(to: CGPoint(x: point.x - drift * 0.28, y: point.y - drift))
                drop.addLine(to: point)
                context.stroke(drop, with: .color(ink.opacity(opacity)),
                               style: StrokeStyle(lineWidth: 0.8 + variation * 0.95, lineCap: .round))
                if index.isMultiple(of: 3), lane > 0.65 {
                    let ripple = Path(ellipseIn: CGRect(x: x - radius * 1.7, y: landing,
                                                         width: radius * 3.4, height: radius * 0.8))
                    context.stroke(ripple, with: .color(ink.opacity(0.34 * progress)), lineWidth: 1)
                }
            case .dew:
                let drop = circle(at: point, radius: radius)
                context.fill(drop, with: .color(ink.opacity(opacity * 0.45)))
                context.stroke(drop, with: .color(ink.opacity(opacity)), lineWidth: 0.9)
                let gleam = CGPoint(x: point.x - radius * 0.29, y: point.y - radius * 0.32)
                context.fill(circle(at: gleam, radius: radius * 0.26), with: .color(ink.opacity(opacity)))
            case .snow:
                var crystal = Path()
                for spoke in 0..<3 {
                    let angle = CGFloat(spoke) * .pi / 3 + variation
                    let dx = cos(angle) * radius
                    let dy = sin(angle) * radius
                    crystal.move(to: CGPoint(x: point.x - dx, y: point.y - dy))
                    crystal.addLine(to: CGPoint(x: point.x + dx, y: point.y + dy))
                }
                context.stroke(crystal, with: .color(ink.opacity(opacity)),
                               style: StrokeStyle(lineWidth: 0.7 + variation * 0.75, lineCap: .round))
            case .leaves:
                let length = radius * 2.3
                let angle = variation * 4 + (1 - progress) * .pi
                let tip = CGPoint(x: point.x + cos(angle) * length, y: point.y + sin(angle) * length)
                context.fill(leaf(from: point, to: tip, width: length * 0.36), with: .color(ink.opacity(opacity)))
                var vein = Path()
                vein.move(to: point)
                vein.addLine(to: tip)
                context.stroke(vein, with: .color(ink.opacity(opacity * 0.78)), lineWidth: 0.8)
            default:
                break
            }
        }
    }

    private static func lightBands(_ kind: CalendarThemeScene.Layer.Kind, in context: GraphicsContext, size: CGSize,
                                   progress: CGFloat, colors: [Color], count: Int) {
        let unit = min(size.width, size.height)
        for index in 0..<count {
            let fraction = CGFloat(index) / CGFloat(count)
            let y: CGFloat
            let dip: CGFloat
            let width: CGFloat
            switch kind {
            case .banners:
                y = size.height * (0.09 + 0.15 * fraction)
                dip = size.height * (0.29 + 0.07 * fraction)
                width = unit * 0.033
            case .aurora:
                y = size.height * (0.21 + 0.21 * fraction)
                dip = size.height * 0.17
                width = unit * 0.065
            default:
                y = size.height * (0.74 + 0.24 * fraction)
                dip = size.height * 0.12
                width = unit * 0.013
            }
            let height = dip * (0.3 + 0.7 * progress)
            let ink = colors[index % colors.count]
            let start = CGPoint(x: 0, y: y)
            let end = CGPoint(x: size.width, y: y + height * 0.20)
            var line = Path()
            line.move(to: start)
            line.addCurve(to: end, control1: CGPoint(x: size.width * 0.31, y: y + height),
                          control2: CGPoint(x: size.width * 0.66, y: y - height * 0.78))
            let gradient = Gradient(colors: [ink.opacity(0.12 * progress), ink.opacity(0.45 * progress),
                                             colors[colors.count - 1].opacity(0.30 * progress)])
            context.stroke(line, with: .linearGradient(gradient, startPoint: start, endPoint: end),
                           style: StrokeStyle(lineWidth: max(1, width * (1 - 0.56 * fraction)), lineCap: .round))
            context.stroke(line, with: .color(ink.opacity(0.40 * progress)), lineWidth: 0.85)
        }
    }

    private static func dragonBoat(in context: GraphicsContext, size: CGSize, progress: CGFloat, primary: Color,
                                   highlight: Color, oars: Int) {
        let unit = min(size.width, size.height)
        let center = CGPoint(x: size.width * (0.18 + 0.47 * progress), y: size.height * 0.72)
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: center.x + x * unit, y: center.y + y * unit)
        }
        var hull = Path()
        hull.move(to: point(-0.24, -0.04))
        hull.addQuadCurve(to: point(0.16, -0.025), control: point(-0.05, 0.015))
        hull.addQuadCurve(to: point(0.207, -0.105), control: point(0.204, -0.052))
        hull.addLine(to: point(0.194, -0.145))
        hull.addLine(to: point(0.232, -0.126))
        hull.addQuadCurve(to: point(0.285, -0.09), control: point(0.274, -0.128))
        hull.addLine(to: point(0.243, -0.069))
        hull.addQuadCurve(to: point(0.158, 0.074), control: point(0.223, 0.045))
        hull.addQuadCurve(to: point(-0.24, -0.04), control: point(-0.116, 0.103))
        hull.closeSubpath()
        context.fill(hull, with: .linearGradient(Gradient(colors: [highlight.opacity(0.34 * progress), primary.opacity(0.54 * progress)]),
                                                 startPoint: point(0, -0.13), endPoint: point(0, 0.08)))
        context.stroke(hull, with: .color(highlight.opacity(0.77 * progress)), lineWidth: 1.35)
        context.fill(circle(at: point(0.244, -0.109), radius: unit * 0.005), with: .color(highlight.opacity(0.8 * progress)))
        for index in 0..<oars {
            let x = -0.13 + 0.27 * CGFloat(index) / CGFloat(oars)
            let sweep = -0.048 - sin(progress * 2 * .pi + CGFloat(index) * 0.34) * 0.041
            var oar = Path()
            oar.move(to: point(x, -0.038))
            oar.addLine(to: point(x + sweep, 0.113))
            context.stroke(oar, with: .color(highlight.opacity(0.62 * progress)),
                           style: StrokeStyle(lineWidth: 1.25, lineCap: .round))
        }
        var wake = Path()
        wake.move(to: point(-0.40, 0.076))
        wake.addQuadCurve(to: point(-0.045, 0.073), control: point(-0.226, 0.124))
        context.stroke(wake, with: .color(highlight.opacity(0.44 * progress)), lineWidth: 1.25)
    }

    private static func leaf(from start: CGPoint, to end: CGPoint, width: CGFloat) -> Path {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let length = max(1, hypot(dx, dy))
        let middle = CGPoint(x: start.x + dx * 0.47, y: start.y + dy * 0.47)
        let offsetX = -dy / length * width
        let offsetY = dx / length * width
        var leaf = Path()
        leaf.move(to: start)
        leaf.addQuadCurve(to: end, control: CGPoint(x: middle.x + offsetX, y: middle.y + offsetY))
        leaf.addQuadCurve(to: start, control: CGPoint(x: middle.x - offsetX, y: middle.y - offsetY))
        leaf.closeSubpath()
        return leaf
    }

    private static func circle(at point: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2))
    }
}

extension View {
    @ViewBuilder
    func calendarSceneDateLabel(visible: Bool?) -> some View {
        if let visible {
            modifier(CalendarSceneDateLabelReveal(visible: visible))
        } else {
            self
        }
    }

    func calendarSceneDateBackground(_ palette: CalendarThemeScene.Palette?) -> some View {
        modifier(CalendarDatePlate(palette: palette))
    }

    /// 共享底板上的月份标题仅补充文字对比，不再单独铺底。
    func calendarMovieHeading(_ palette: CalendarThemeScene.Palette?) -> some View {
        modifier(CalendarMovieHeadingPlate(palette: palette))
    }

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

private struct CalendarDatePlate: ViewModifier {
    let palette: CalendarThemeScene.Palette?
    @Environment(\.calendarMoviePlateOpacity) private var movieOpacity
    @ViewBuilder func body(content: Content) -> some View {
        if let alpha = movieOpacity, let palette,
           let plate = Color(themeHex: palette.dayBackdrop ?? palette.toolbarBackground) {
            // 低不透明度时用轻微文字阴影补充对比，不再叠加独立色块。
            content.shadow(color: plate.opacity(1 - alpha), radius: 1)
                .padding(.horizontal, 4)
        } else if let plate = Color(themeHex: palette?.dayBackdrop) {
            content.padding(.horizontal, 4)
                .background(plate.opacity(0.86), in: RoundedRectangle(cornerRadius: 5))
        } else { content }
    }
}

private struct CalendarMovieHeadingPlate: ViewModifier {
    let palette: CalendarThemeScene.Palette?
    @Environment(\.calendarMoviePlateOpacity) private var opacity
    @ViewBuilder func body(content: Content) -> some View {
        if let opacity, let plate = Color(themeHex: palette?.toolbarBackground) {
            content.shadow(color: plate.opacity(1 - opacity), radius: 1)
        } else { content }
    }
}

private struct CalendarSceneDateLabelReveal: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let visible: Bool

    func body(content: Content) -> some View {
        content
            .mask {
                Rectangle().scaleEffect(x: visible ? 1 : 0, y: 1, anchor: .leading)
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.27), value: visible)
    }
}

struct CalendarSceneButtonStyle: ButtonStyle {
    @Environment(\.calendarMoviePlateOpacity) private var movieOpacity
    let palette: CalendarThemeScene.Palette
    let glow: Bool

    func makeBody(configuration: Configuration) -> some View {
        let accent = Color(themeHex: palette.accent) ?? .accentColor
        let hasSharedBackdrop = movieOpacity != nil
        let background = hasSharedBackdrop ? accent : (Color(themeHex: palette.buttonBackground) ?? .clear)
        let backgroundOpacity = hasSharedBackdrop ? (configuration.isPressed ? 0.12 : 0) : (configuration.isPressed ? 0.64 : 1)
        return configuration.label
            .foregroundStyle(Color(themeHex: palette.buttonForeground) ?? .primary)
            .shadow(color: (Color(themeHex: palette.buttonBackground) ?? .clear).opacity(1 - (movieOpacity ?? 1)), radius: 1)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(background.opacity(backgroundOpacity), in: RoundedRectangle(cornerRadius: 5))
            .contentShape(RoundedRectangle(cornerRadius: 5))
            .overlay {
                RoundedRectangle(cornerRadius: 5).strokeBorder(accent.opacity(glow ? 0.94 : (hasSharedBackdrop ? 0 : 0.28)))
                    .allowsHitTesting(false)
            }
            .shadow(color: glow ? accent.opacity(0.55) : .clear, radius: 4)
            .animation(.easeOut(duration: 0.15), value: glow)
    }
}
