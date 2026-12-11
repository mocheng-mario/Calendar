import Foundation
import Darwin

/// Shared bounded UTF-8 reader. On passive startup only inspect one locally available, materialized
/// regular file rather than scanning the directory or reading cloud-only documents.
enum CalendarThemeSourceFile {
    enum Failure: LocalizedError {
        case unsupported, tooLarge, invalidEncoding
        var errorDescription: String? {
            switch self {
            case .unsupported: return "请选择一个可读取的 v2 .json 主题文件。"
            case .tooLarge: return "主题配置最大为 64 KB。"
            case .invalidEncoding: return "主题文件需要使用 UTF-8 编码。"
            }
        }
    }

    static func read(from url: URL, passive: Bool = false) throws -> String {
        guard url.isFileURL, url.pathExtension.lowercased() == "json" else { throw Failure.unsupported }
        if passive {
            guard (url.host ?? "").isEmpty || url.host == "localhost",
                  (try? url.resourceValues(forKeys: [.volumeIsLocalKey]).volumeIsLocal) == true else { throw Failure.unsupported }
            var before = stat()
            guard lstat(url.path, &before) == 0, (before.st_mode & S_IFMT) == S_IFREG,
                  before.st_flags & UInt32(SF_DATALESS) == 0 else { throw Failure.unsupported }
        }
        let fd = Darwin.open(url.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else { throw Failure.unsupported }
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? file.close() }
        var info = stat()
        guard fstat(fd, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG,
              !passive || info.st_flags & UInt32(SF_DATALESS) == 0 else { throw Failure.unsupported }
        let maximum = CalendarThemeVisibility.limit
        guard info.st_size >= 0, info.st_size <= maximum else { throw Failure.tooLarge }
        let data = try file.read(upToCount: maximum + 1) ?? Data()
        guard data.count <= maximum else { throw Failure.tooLarge }
        if passive {
            var after = stat()
            guard data.count == Int(info.st_size), fstat(fd, &after) == 0, after.st_size == info.st_size,
                  after.st_mtimespec.tv_sec == info.st_mtimespec.tv_sec,
                  after.st_mtimespec.tv_nsec == info.st_mtimespec.tv_nsec else { throw Failure.unsupported }
        }
        guard let text = String(data: data, encoding: .utf8) else { throw Failure.invalidEncoding }
        return text
    }
}

/// Portable v2 metadata. A folder is a live catalogue; only explicit imports force visibility.
enum CalendarThemeVisibility {
    static let activeSourceKey = "nativeThemeV2"
    static let activeOriginKey = "nativeBundledThemeV2"
    static let overridesKey = "nativeThemeVisibilityV2"
    fileprivate static let limit = 65_536
    enum Failure: LocalizedError {
        case invalid, tooLarge, hidden
        var errorDescription: String? {
            switch self {
            case .invalid: return "showInApp 必须是 JSON 布尔值。"
            case .tooLarge: return "主题配置最大为 64 KB。"
            case .hidden: return "此主题已隐藏。请先开启“在 App 中显示”。"
            }
        }
    }
    private struct Header: Decodable {
        let showInApp: Bool
        private enum CodingKeys: String, CodingKey { case showInApp }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            showInApp = c.contains(.showInApp) ? try c.decode(Bool.self, forKey: .showInApp) : true
        }
    }
    static func declared(_ source: String) throws -> Bool {
        guard source.utf8.count <= limit else { throw Failure.tooLarge }
        do { return try JSONDecoder().decode(Header.self, from: Data(source.utf8)).showInApp }
        catch { throw Failure.invalid }
    }
    static func setting(_ value: Bool, in source: String) throws -> String {
        guard try declared(source) != value else { return source } // Don't change old source fingerprints or formatting.
        guard var object = try JSONSerialization.jsonObject(with: Data(source.utf8)) as? [String: Any] else { throw Failure.invalid }
        object["showInApp"] = value
        let data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
        guard data.count <= limit else { throw Failure.tooLarge }
        return String(decoding: data, as: UTF8.self)
    }
    static func imported(_ source: String) throws -> String { try setting(true, in: source) }

    /// Compare content only at import, never titles: different themes may share a display name.
    static func contentID(_ source: String) -> Data? {
        guard source.utf8.count <= limit,
              var object = (try? JSONSerialization.jsonObject(with: Data(source.utf8))) as? [String: Any] else { return nil }
        object.removeValue(forKey: "showInApp")
        return try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
    }
    static func resourceKey(_ id: String) -> String { "bundle:" + id }
    static func fileKey(_ url: URL) -> String { "file:" + url.standardizedFileURL.path }
    static func overridden(_ source: String, key: String, values: [String: Bool]) throws -> String {
        guard let force = values[key] else { return source }
        return try setting(force, in: source)
    }
    static func settingOverride(_ value: Bool, declared: Bool, key: String, in values: [String: Bool]) -> [String: Bool] {
        var result = values
        result[key] = value == declared ? nil : value
        return result
    }
    /// A file is an independent origin. Recheck only its explicit visibility, not its new
    /// colors/rules. Missing, malformed, offline and oversized files retain the last valid
    /// snapshot; a manual local override takes precedence. Never revive a hidden snapshot.
    static func allowFileRestore(_ snapshot: String, file: URL, override: Bool?, in defaults: UserDefaults,
                                 validating: (String) -> Bool) -> Bool {
        guard allowRestore(snapshot, override: override, in: defaults) else { return false }
        guard override == nil, let live = try? CalendarThemeSourceFile.read(from: file, passive: true),
              (try? declared(live)) == false, validating(live) else { return true }
        clearActive(in: defaults)
        return false
    }
    static func clearActive(in defaults: UserDefaults) {
        defaults.removeObject(forKey: activeSourceKey)
        defaults.removeObject(forKey: activeOriginKey)
    }
    /// In particular, discard a still-visible cached snapshot when the stored selection was hidden on disk.
    static func allowRestore(_ source: String, override: Bool? = nil, in defaults: UserDefaults) -> Bool {
        guard let declared = try? declared(source), override ?? declared else {
            clearActive(in: defaults)
            return false
        }
        return true
    }
}
