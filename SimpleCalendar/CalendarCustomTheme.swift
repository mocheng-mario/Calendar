import AppKit
import CryptoKit
import SwiftUI

struct CalendarThemeScript: Codable, Identifiable {
    let id: UUID
    let name: String
    let source: String
    let showInApp: Bool

    private enum CodingKeys: String, CodingKey { case id, name, source }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(UUID.self, forKey: .id), name: try c.decode(String.self, forKey: .name),
                  source: try c.decode(String.self, forKey: .source))
    }

    init(id: UUID = UUID(), name: String, source: String) {
        self.id = id
        self.name = name
        self.source = source
        self.showInApp = (try? CalendarThemeVisibility.declared(source)) ?? false
    }
}

enum CalendarBundledTheme: String, CaseIterable {
    case localVideo = "CalendarLocalVideoTheme"
    case prism = "CalendarPrismTheme"
    case redline = "CalendarRedlineTheme"
    case woodcut = "CalendarWoodcutTheme"
    case diorama = "CalendarDioramaTheme"
    case lacquer = "CalendarLacquerTheme"

    var title: String {
        switch self {
        case .localVideo: return "自定义资源"
        case .prism: return "四季流光"
        case .redline: return "赤线超频"
        case .woodcut: return "四时版画"
        case .diorama: return "桌上四季"
        case .lacquer: return "漆金螺钿"
        }
    }

    // Only identity-matched retired built-ins fall back to system. Imported or edited JSON stays its owner's.
    static let retiredResourceIDs: Set<String> = [
        "CalendarAnimationTheme", "CalendarAbyssTheme", "CalendarAstronomyTheme", "CalendarCinemaTheme", "CalendarOilPaintingTheme"
    ]

    var url: URL? { Bundle.main.url(forResource: rawValue, withExtension: "json") }

    var source: String? { url.flatMap { try? String(contentsOf: $0, encoding: .utf8) } }

    static func fingerprint(of source: String) -> String {
        SHA256.hash(data: Data(source.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func matchingPreviousFingerprint(_ fingerprint: String) -> Self? {
        // Only upgrade exact copies of the bundled v2 presets that were saved without a resource ID.
        switch fingerprint {
        case "81492b6e65f35a1cb240ae6ac8b6935a8ee98dd0b9d2d4a2211a1a7a0a93725e",
             "b851b9029e1256adb6298519e7b441a542634135a4dc437b50dac9bc4592a154": return .localVideo
        case "df902ba7fcaa71edcb4ea626adf069d391415f8b488eb9b63a76f9b855eb85b4": return .prism
        case "58b6f9288cccee05b22cfd35ca6dc86a34123e19189ecb9d4dbdde9c318d9f93": return .woodcut
        default: return nil
        }
    }
}

enum CalendarThemeTypography: String, Decodable {
    case system, woodcut, diorama, painting, astronomy

    var numberDesign: Font.Design {
        switch self {
        case .system: return .default
        case .woodcut, .painting: return .serif
        case .diorama: return .rounded
        case .astronomy: return .monospaced
        }
    }

    var numberWeight: Font.Weight { self == .system ? .regular : .medium }

    private static let songtiName = NSFont(name: "STSongti-SC-Regular", size: 11)?.fontName

    func captionFont(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        if self == .woodcut, let name = Self.songtiName {
            return .custom(name, fixedSize: size).weight(weight)
        }
        return .system(size: size, weight: weight)
    }
}

struct CalendarCustomTheme: Equatable {
    static let maximumSourceBytes = 65_536
    enum Appearance: String, Decodable { case astronomy, lacquer }

    let source: String
    let name: String
    let showInApp: Bool
    let typography: CalendarThemeTypography
    let appearance: Appearance?
    private let light: CalendarThemeRules
    private let dark: CalendarThemeRules

    private struct Document: Decodable {
        let version: Int
        let name: String
        let typography: CalendarThemeTypography?
        let appearance: Appearance?
        let light: CalendarThemeRules
        let dark: CalendarThemeRules
    }

    @MainActor
    init(source: String) throws {
        guard source.utf8.count <= Self.maximumSourceBytes else {
            throw CalendarThemeError.invalid("主题配置最大为 64 KB。")
        }
        let decoder = JSONDecoder()
        let data = Data(source.utf8)
        let document: Document
        do {
            document = try decoder.decode(Document.self, from: data)
        } catch let error as DecodingError {
            let context: DecodingError.Context
            switch error {
            case .typeMismatch(_, let value), .valueNotFound(_, let value),
                 .keyNotFound(_, let value), .dataCorrupted(let value):
                context = value
            @unknown default:
                throw error
            }
            let path = context.codingPath.map(\.stringValue).joined(separator: ".")
            let location = path.isEmpty ? "主题配置" : path
            throw CalendarThemeError.invalid("\(location) 无法读取。\(context.debugDescription)")
        }
        guard document.version == 2 else { throw CalendarThemeError.invalid("请选择 v2 JSON 主题。") }
        let name = document.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 80 else {
            throw CalendarThemeError.invalid("请填写 1 到 80 字的主题名称。")
        }
        try document.light.validate("light")
        try document.dark.validate("dark")
        self.source = source
        self.name = name
        self.showInApp = try CalendarThemeVisibility.declared(source)
        self.typography = document.typography ?? .system
        self.appearance = document.appearance
        self.light = document.light
        self.dark = document.dark
    }

    func rules(isDark: Bool) -> CalendarThemeRules { isDark ? dark : light }
}

enum CalendarThemeError: LocalizedError {
    case invalid(String)

    var errorDescription: String? {
        switch self {
        case .invalid(let message): return message
        }
    }
}

struct CalendarThemeRules: Decodable, Equatable {
    struct SpeedLines: Decodable, Equatable {
        let surface: String
        let stripe: String
        let highlight: String
    }

    struct CellStyle: Decodable, Equatable {
        let background: String?
        let numberColor: String?
        let subtitleColor: String?
        let symbol: String?
    }

    struct BadgeStyle: Decodable, Equatable {
        let color: String?
        let icon: String?
    }

    struct OccasionStyle: Decodable, Equatable {
        let cell: CellStyle?
        let badge: BadgeStyle?
        let scene: CalendarThemeScene?

        var subtitleColor: String? { cell?.subtitleColor }
    }

    struct ScheduleRule: Decodable, Equatable {
        struct RowStyle: Decodable, Equatable {
            let titleColor: String?
            let icon: String?
        }

        struct Match: Decodable, Equatable {
            let id: UUID?
            let titleEquals: String?
            let titleContains: String?

            var key: String {
                if let id { return "id:" + id.uuidString.lowercased() }
                if let titleEquals { return "titleEquals:" + titleEquals.precomposedStringWithCanonicalMapping }
                return "titleContains:" + (titleContains ?? "").precomposedStringWithCanonicalMapping
            }

            func matches(_ schedule: CalendarSchedule) -> Bool {
                if let id { return schedule.id == id }
                if let titleEquals { return schedule.title == titleEquals }
                if let titleContains { return schedule.title.contains(titleContains) }
                return false
            }
        }

        let match: Match
        let cell: CellStyle?
        let dotColor: String?
        let row: RowStyle?
    }

    let speedLines: SpeedLines?
    let containsLocalMovies: Bool
    let festivals: [String: OccasionStyle]
    let solarTerms: [String: OccasionStyle]
    let schedules: [ScheduleRule]

    private enum CodingKeys: String, CodingKey { case speedLines, festivals, solarTerms, schedules }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        speedLines = try values.decodeIfPresent(SpeedLines.self, forKey: .speedLines)
        festivals = try values.decodeIfPresent([String: OccasionStyle].self, forKey: .festivals) ?? [:]
        solarTerms = try values.decodeIfPresent([String: OccasionStyle].self, forKey: .solarTerms) ?? [:]
        schedules = try values.decodeIfPresent([ScheduleRule].self, forKey: .schedules) ?? []
        // Only retain the playback surface. A catalogue does not define a default card palette.
        containsLocalMovies = [festivals, solarTerms].contains { entries in
            entries.values.contains { $0.scene?.localVideo != nil }
        }
    }

    var identifiedSchedules: [(id: String, rule: ScheduleRule)] {
        var occurrences: [String: Int] = [:]
        return schedules.map { rule in
            let key = rule.match.key
            let occurrence = occurrences[key, default: 0]
            occurrences[key] = occurrence + 1
            return ("schedule." + key + "#" + String(occurrence), rule)
        }
    }

    static let civilFestivals = [
        (id: "newYearsDay", name: "元旦", month: 1, day: 1),
        (id: "laborDay", name: "劳动节", month: 5, day: 1),
        (id: "nationalDay", name: "国庆节", month: 10, day: 1)
    ]
    static let festivalNames = Dictionary(uniqueKeysWithValues:
        Festival.allCases.map { ($0.rawValue, $0.name) } + civilFestivals.map { ($0.id, $0.name) }
    )
    static let solarTermsInDateOrder: [(id: String, name: String)] = [
        ("minorCold", "小寒"), ("majorCold", "大寒"), ("startOfSpring", "立春"), ("rainWater", "雨水"),
        ("awakeningOfInsects", "惊蛰"), ("springEquinox", "春分"), ("qingming", "清明"), ("grainRain", "谷雨"),
        ("startOfSummer", "立夏"), ("grainFull", "小满"), ("grainInEar", "芒种"), ("summerSolstice", "夏至"),
        ("minorHeat", "小暑"), ("majorHeat", "大暑"), ("startOfAutumn", "立秋"), ("endOfHeat", "处暑"),
        ("whiteDew", "白露"), ("autumnEquinox", "秋分"), ("coldDew", "寒露"), ("frostDescent", "霜降"),
        ("startOfWinter", "立冬"), ("xiaoxue", "小雪"), ("majorSnow", "大雪"), ("winterSolstice", "冬至")
    ]
    static let solarTermNames = Dictionary(uniqueKeysWithValues: solarTermsInDateOrder.map { ($0.id, $0.name) })
    private static let solarTermIDs = Dictionary(uniqueKeysWithValues: solarTermNames.map { ($0.value, $0.key) })

    private func civilFestival(on day: CalendarDay) -> (id: String, name: String, month: Int, day: Int)? {
        Self.civilFestivals.first { $0.month == day.month && $0.day == day.day }
    }

    func festivalStyles(for day: CalendarDay, festival: Festival?) -> [String: OccasionStyle] {
        var result: [String: OccasionStyle] = [:]
        if let festival { result[festival.name] = festivals[festival.rawValue] }
        if let civil = civilFestival(on: day) { result[civil.name] = festivals[civil.id] }
        return result
    }

    func solarTermStyle(named name: String?) -> OccasionStyle? {
        guard let name, let id = Self.solarTermIDs[name] else { return nil }
        return solarTerms[id]
    }

    func scheduleRule(for schedule: CalendarSchedule) -> ScheduleRule? {
        schedules.first { $0.match.matches(schedule) }
    }

    private func occasionStyles(for day: CalendarDay, solarTerm: String?) -> [OccasionStyle] {
        let traditional = day.festival(solarTerm: solarTerm).flatMap { festivals[$0.rawValue] }
        let civil = civilFestival(on: day).flatMap { festivals[$0.id] }
        return [traditional, civil, solarTermStyle(named: solarTerm)].compactMap { $0 }
    }

    func scene(for day: CalendarDay, solarTerm: String?) -> CalendarThemeScene? {
        occasionStyles(for: day, solarTerm: solarTerm).compactMap(\.scene).first
    }

    func cellStyle(for day: CalendarDay, solarTerm: String?, schedules daySchedules: [CalendarSchedule]) -> CellStyle? {
        if let cell = occasionStyles(for: day, solarTerm: solarTerm).compactMap(\.cell).first {
            return cell
        }
        return daySchedules.lazy.compactMap { scheduleRule(for: $0)?.cell }.first
    }

    @MainActor
    func validate(_ path: String) throws {
        if let speedLines {
            try Self.validateColors([speedLines.surface, speedLines.stripe, speedLines.highlight], at: path + ".speedLines")
        }
        for (group, entries, names) in [("festivals", festivals, Self.festivalNames),
                                        ("solarTerms", solarTerms, Self.solarTermNames)] {
            for id in entries.keys.sorted() {
                guard let style = entries[id] else { continue }
                let rule = path + "." + group + "." + id
                guard names[id] != nil else { throw CalendarThemeError.invalid("未知规则 \(rule)。") }
                try Self.validateCell(style.cell, at: rule)
                try Self.validateColors([style.badge?.color], at: rule)
                try Self.validateSymbol(style.badge?.icon, at: rule)
                if let clip = style.scene?.localVideo {
                    guard clip.validID, clip.group.rawValue == group, clip.id == id, style.scene?.end == .hold else {
                        throw CalendarThemeError.invalid("\(rule).scene.localVideo 须与本条节日或节气规则匹配，并使用 hold。")
                    }
                }
                try style.scene?.validate(rule + ".scene")
            }
        }
        guard schedules.count <= 100 else { throw CalendarThemeError.invalid("日程规则最多 100 条。") }
        for (index, schedule) in schedules.enumerated() {
            let rule = path + ".schedules[\(index)]"
            let texts = [schedule.match.titleEquals, schedule.match.titleContains].compactMap { $0 }
            let matchCount = texts.count + (schedule.match.id == nil ? 0 : 1)
            guard matchCount == 1, texts.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.count <= 512 }) else {
                throw CalendarThemeError.invalid("\(rule) 需要一种有效的日程匹配条件。")
            }
            try Self.validateCell(schedule.cell, at: rule)
            try Self.validateColors([schedule.dotColor, schedule.row?.titleColor], at: rule)
            try Self.validateSymbol(schedule.row?.icon, at: rule)
        }
    }

    @MainActor
    private static func validateCell(_ cell: CellStyle?, at path: String) throws {
        try validateColors([cell?.background, cell?.numberColor, cell?.subtitleColor], at: path + ".cell")
        try validateSymbol(cell?.symbol, at: path + ".cell")
    }

    static func validateColors(_ colors: [String?], at path: String) throws {
        for color in colors.compactMap({ $0 }) where themeRGB(color) == nil {
            throw CalendarThemeError.invalid("\(path) 中的颜色需要使用 #RRGGBB。")
        }
    }

    @MainActor
    private static func validateSymbol(_ symbol: String?, at path: String) throws {
        if let symbol, NSImage(systemSymbolName: symbol, accessibilityDescription: nil) == nil {
            throw CalendarThemeError.invalid("\(path) 中找不到系统图标「\(symbol)」。")
        }
    }
}

private func themeRGB(_ value: String) -> UInt32? {
    let bytes = value.utf8
    guard bytes.count == 7, bytes.first == 35,
          bytes.dropFirst().allSatisfy({ (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) })
    else { return nil }
    return UInt32(value.dropFirst(), radix: 16)
}

extension Color {
    init?(themeHex: String?) {
        guard let themeHex, let rgb = themeRGB(themeHex) else { return nil }
        self.init(hex: rgb)
    }
}
