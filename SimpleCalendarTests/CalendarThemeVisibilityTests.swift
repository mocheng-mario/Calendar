import Foundation
import XCTest

final class CalendarThemeVisibilityTests: XCTestCase {
    private let old = #"{ "version":2, "name":"同名", "light":{}, "dark":{}, "future":{"keep":[1,2]} }"#

    func testOldDocumentsAreVisibleWithoutTouchingBytesAndInvalidValuesAreRejected() throws {
        XCTAssertTrue(try CalendarThemeVisibility.declared(old))
        XCTAssertEqual(try CalendarThemeVisibility.setting(true, in: old), old)
        XCTAssertEqual(try CalendarThemeVisibility.imported(old), old)
        for value in ["null", "1", #""false""#] {
            XCTAssertThrowsError(try CalendarThemeVisibility.declared("{\"showInApp\":\(value)}"))
        }
    }

    func testExplicitFalseRoundTripsThroughNormalEditButOnlyImportForcesTrue() throws {
        let hidden = try CalendarThemeVisibility.setting(false, in: old)
        XCTAssertFalse(try CalendarThemeVisibility.declared(hidden))
        XCTAssertEqual(try CalendarThemeVisibility.setting(false, in: hidden), hidden)
        let restored = try CalendarThemeVisibility.imported(hidden)
        XCTAssertTrue(try CalendarThemeVisibility.declared(restored))
        XCTAssertEqual(try CalendarThemeVisibility.imported(restored), restored)
        XCTAssertNotEqual(hidden, restored)
        let raw = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(restored.utf8)) as? [String: Any])
        XCTAssertEqual((raw["future"] as? [String: [Int]])?["keep"], [1, 2])
        XCTAssertEqual(raw["showInApp"] as? Bool, true)
    }

    func testImportIdentityIgnoresVisibilityAndWhitespaceButNotOtherContent() throws {
        let hidden = try CalendarThemeVisibility.setting(false, in: old)
        XCTAssertEqual(CalendarThemeVisibility.contentID(old), CalendarThemeVisibility.contentID(hidden))
        XCTAssertEqual(CalendarThemeVisibility.contentID(hidden), CalendarThemeVisibility.contentID(try CalendarThemeVisibility.imported(hidden)))
        let unrelated = old.replacingOccurrences(of: "[1,2]", with: "[3]")
        XCTAssertNotEqual(CalendarThemeVisibility.contentID(old), CalendarThemeVisibility.contentID(unrelated))
    }

    func testReadOnlyOriginsHaveIndependentOverridesAndCanBeRestoredWithoutChangingTheirJSON() throws {
        let file = URL(fileURLWithPath: "/fixture/Themes/sample.json")
        let key = CalendarThemeVisibility.fileKey(file)
        let bundle = CalendarThemeVisibility.resourceKey("sample")
        var prefs = CalendarThemeVisibility.settingOverride(false, declared: true, key: key, in: [:])
        XCTAssertFalse(try CalendarThemeVisibility.declared(CalendarThemeVisibility.overridden(old, key: key, values: prefs)))
        XCTAssertEqual(try CalendarThemeVisibility.overridden(old, key: bundle, values: prefs), old)
        prefs = CalendarThemeVisibility.settingOverride(true, declared: true, key: key, in: prefs)
        XCTAssertTrue(prefs.isEmpty)
        let hidden = try CalendarThemeVisibility.setting(false, in: old)
        prefs = CalendarThemeVisibility.settingOverride(true, declared: false, key: key, in: prefs)
        XCTAssertTrue(try CalendarThemeVisibility.declared(CalendarThemeVisibility.overridden(hidden, key: key, values: prefs)))
        XCTAssertFalse(try CalendarThemeVisibility.declared(hidden))
    }

    func testHiddenActiveFallsBackToSystemAndDoesNotResurrectOnRestart() throws {
        let suite = "CalendarVisibilityTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let hidden = try CalendarThemeVisibility.setting(false, in: old)
        defaults.set(old, forKey: CalendarThemeVisibility.activeSourceKey)
        defaults.set(["resource": "sample"], forKey: CalendarThemeVisibility.activeOriginKey)
        defaults.set("unrelated", forKey: "testUnrelated")
        XCTAssertFalse(CalendarThemeVisibility.allowRestore(old, override: false, in: defaults))
        let restarted = try XCTUnwrap(UserDefaults(suiteName: suite))
        XCTAssertNil(restarted.object(forKey: CalendarThemeVisibility.activeSourceKey))
        XCTAssertNil(restarted.object(forKey: CalendarThemeVisibility.activeOriginKey))
        XCTAssertEqual(restarted.string(forKey: "testUnrelated"), "unrelated")
        XCTAssertFalse(CalendarThemeVisibility.allowRestore(hidden, in: defaults))
        XCTAssertTrue(CalendarThemeVisibility.allowRestore(old, in: defaults))
        XCTAssertTrue(CalendarThemeVisibility.allowRestore(hidden, override: true, in: defaults))
        XCTAssertNil(defaults.object(forKey: CalendarThemeVisibility.activeSourceKey))
    }

    func testColdExternalVisibilityUsesThatFileKeepsLastSnapshotAndHonorsLocalOverride() throws {
        let suite = "CalendarFileVisibility." + UUID().uuidString
        let prefs = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { prefs.removePersistentDomain(forName: suite) }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let selected = root.appendingPathComponent("chosen.json")
        let other = root.appendingPathComponent("unrelated.json")
        let hidden = try CalendarThemeVisibility.setting(false, in: old)
        func saveSnapshot() {
            prefs.set(old, forKey: CalendarThemeVisibility.activeSourceKey)
            prefs.set(["file": selected.path], forKey: CalendarThemeVisibility.activeOriginKey)
        }
        func restored(_ value: Bool? = nil) -> Bool {
            CalendarThemeVisibility.allowFileRestore(old, file: selected, override: value, in: prefs,
                                                     validating: { $0 == hidden })
        }
        saveSnapshot()
        try hidden.write(to: other, atomically: true, encoding: .utf8)
        XCTAssertTrue(restored()) // selected file temporarily missing; unrelated file must not be inspected
        for fileText in [old.replacingOccurrences(of: "同名", with: "新颜色"), "{",
                         #"{"version":2,"showInApp":false}"#, String(repeating: "x", count: 65_537)] {
            try fileText.write(to: selected, atomically: true, encoding: .utf8)
            XCTAssertTrue(restored())
            XCTAssertEqual(prefs.string(forKey: CalendarThemeVisibility.activeSourceKey), old)
        }
        try hidden.write(to: selected, atomically: true, encoding: .utf8)
        XCTAssertTrue(restored(true))
        XCTAssertEqual(prefs.string(forKey: CalendarThemeVisibility.activeSourceKey), old)
        XCTAssertFalse(restored())
        XCTAssertNil(prefs.object(forKey: CalendarThemeVisibility.activeSourceKey))
        XCTAssertNil(prefs.object(forKey: CalendarThemeVisibility.activeOriginKey))
        saveSnapshot()
        try old.write(to: selected, atomically: true, encoding: .utf8)
        XCTAssertFalse(restored(false))
        XCTAssertNil(prefs.object(forKey: CalendarThemeVisibility.activeSourceKey))
    }
}
