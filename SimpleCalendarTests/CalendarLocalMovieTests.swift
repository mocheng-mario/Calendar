import AVFoundation
import Combine
import ImageIO
import XCTest

/// Run from the project checkout with `make test`. Fixtures are the existing local art, never user settings.
final class CalendarLocalMovieTests: XCTestCase {
    private var repo: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    }

    private var pack: URL {
        repo.appendingPathComponent("resource", isDirectory: true)
            .appendingPathComponent(CalendarMovieFolder.bundledName, isDirectory: true)
    }

    private func lease(_ group: CalendarLocalClip.Group, _ id: String) -> CalendarMovieFolder.Lease? {
        CalendarMovieFolder.open(.init(group: group, id: id), bookmark: Data(), bundledRoot: pack)
    }

    func testPresetAndActualPackHaveTheSame33EventsInBothAppearances() throws {
        let source = try Data(contentsOf: repo.appendingPathComponent("Themes/CalendarLocalVideoTheme.json"))
        XCTAssertLessThanOrEqual(source.count, 65_536)
        let doc = try XCTUnwrap(JSONSerialization.jsonObject(with: source) as? [String: Any])
        XCTAssertEqual(doc["name"] as? String, "自定义资源")
        XCTAssertEqual(CalendarMovieFolder.bundledName, "seasonal-festivals")
        XCTAssertEqual(CalendarMovieFolder.bundledDisplayName, "四时节令")
        let groups: [(CalendarLocalClip.Group, Int)] = [(.festivals, 9), (.solarTerms, 24)]
        for style in ["light", "dark"] {
            let rules = try XCTUnwrap(doc[style] as? [String: Any])
            for (group, count) in groups {
                let entries = try XCTUnwrap(rules[group.rawValue] as? [String: Any])
                XCTAssertEqual(entries.count, count)
                let expectedFiles = try FileManager.default.contentsOfDirectory(
                    at: pack.appendingPathComponent(group.rawValue), includingPropertiesForKeys: nil)
                    .filter { $0.pathExtension == "mp4" }.map { $0.deletingPathExtension().lastPathComponent }
                XCTAssertEqual(Set(entries.keys), Set(expectedFiles))
                for (id, raw) in entries {
                    let rule = try XCTUnwrap(raw as? [String: Any])
                    let scene = try XCTUnwrap(rule["scene"] as? [String: Any])
                    let clip = try XCTUnwrap(scene["localVideo"] as? [String: String])
                    XCTAssertEqual(clip, ["group": group.rawValue, "id": id])
                    XCTAssertEqual(scene["end"] as? String, "hold")
                    XCTAssertNotNil(lease(group, id))
                }
            }
        }
        let festival = try XCTUnwrap(lease(.festivals, "qingming")?.file)
        let term = try XCTUnwrap(lease(.solarTerms, "qingming")?.file)
        XCTAssertNotEqual(festival, term)
        XCTAssertNil(lease(.festivals, "notAnEvent"))
        XCTAssertFalse(CalendarLocalClip(group: .festivals, id: "../sun").validID)
    }

    @MainActor
    func testEverySeasonalMovieDecodesItsOwnPosterAndMatchesPresetVideoLength() async throws {
        let preset = try Data(contentsOf: repo.appendingPathComponent("Themes/CalendarLocalVideoTheme.json"))
        let doc = try XCTUnwrap(JSONSerialization.jsonObject(with: preset) as? [String: Any])
        let session = CalendarMovieSession()
        defer { session.stop() }
        for group in [CalendarLocalClip.Group.festivals, .solarTerms] {
            let folder = pack.appendingPathComponent(group.rawValue)
            let urls = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "mp4" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
            for url in urls {
                let id = url.deletingPathExtension().lastPathComponent
                let asset = AVURLAsset(url: url)
                let tracks = try await asset.loadTracks(withMediaType: .video)
                let track = try XCTUnwrap(tracks.first)
                let range = try await track.load(.timeRange)
                let duration = Int((range.duration.seconds * 1000).rounded())
                for appearance in ["light", "dark"] {
                    let rules = try XCTUnwrap(doc[appearance] as? [String: Any])
                    let entries = try XCTUnwrap(rules[group.rawValue] as? [String: Any])
                    let entry = try XCTUnwrap(entries[id] as? [String: Any])
                    let scene = try XCTUnwrap(entry["scene"] as? [String: Any])
                    XCTAssertEqual(scene["durationMs"] as? Int, duration, id)
                }
                await session.start(.init(group: group, id: id), bookmark: Data(), reduceMotion: true, bundledRoot: pack)
                let poster = try XCTUnwrap(session.still, id)
                XCTAssertEqual(poster.width * 3, poster.height * 4, id)
                XCTAssertNil(session.player, id)
            }
        }
    }

    func testPartialCustomFolderDoesNotSubstituteBundledMoviesOrFollowLinks() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        let group = root.appendingPathComponent("festivals", isDirectory: true)
        try fm.createDirectory(at: group, withIntermediateDirectories: false)
        let existing = try XCTUnwrap(lease(.festivals, "springFestival")?.file)
        try fm.copyItem(at: existing, to: group.appendingPathComponent("springFestival.mp4"))
        let bookmark = try CalendarMovieFolder.makeBookmark(root)
        let clip = CalendarLocalClip(group: .festivals, id: "springFestival")
        let actual = try XCTUnwrap(CalendarMovieFolder.open(clip, bookmark: bookmark, bundledRoot: pack))
        XCTAssertFalse(actual.file.isFileURL) // External playback never reopens the selected path.
        let missing = CalendarLocalClip(group: .festivals, id: "newYearsDay")
        XCTAssertNil(CalendarMovieFolder.open(missing, bookmark: bookmark, bundledRoot: pack))
        try fm.createSymbolicLink(at: group.appendingPathComponent("newYearsDay.mp4"), withDestinationURL: existing)
        XCTAssertNil(CalendarMovieFolder.open(missing, bookmark: bookmark, bundledRoot: pack))
        XCTAssertNil(CalendarMovieFolder.open(clip, bookmark: Data([1, 2, 3]), bundledRoot: pack))
    }

    @MainActor
    func testReducedMotionDecodesOneStillWithoutStartingAPlayer() async throws {
        let session = CalendarMovieSession()
        await session.start(.init(group: .festivals, id: "springFestival"), bookmark: Data(),
                            reduceMotion: true, bundledRoot: pack)
        let still = try XCTUnwrap(session.still)
        XCTAssertEqual(still.width * 3, still.height * 4)
        XCTAssertNil(session.player)
        session.stop()
        XCTAssertNil(session.still)
        XCTAssertNil(session.player)
    }

    @MainActor
    func testReplacementAndLeavingSceneDetachOldPlayer() async throws {
        let session = CalendarMovieSession()
        await session.start(.init(group: .festivals, id: "springFestival"), bookmark: Data(),
                            reduceMotion: false, bundledRoot: pack)
        let oldPlayer = try XCTUnwrap(session.player)
        XCTAssertTrue(oldPlayer.isMuted)
        XCTAssertEqual(oldPlayer.volume, 0)
        await session.start(.init(group: .solarTerms, id: "qingming"), bookmark: Data(),
                            reduceMotion: true, bundledRoot: pack)
        XCTAssertNil(oldPlayer.currentItem)
        XCTAssertNotNil(session.still)
        session.stop()
        XCTAssertNil(session.player)
        XCTAssertNil(session.still)
    }

    @MainActor
    func testNormalPlaybackHoldsAStillAndReleasesDecoderAtEOF() async throws {
        let session = CalendarMovieSession()
        defer { session.stop() }
        await session.start(.init(group: .festivals, id: "springFestival"), bookmark: Data(),
                            reduceMotion: false, bundledRoot: pack)
        let player = try XCTUnwrap(session.player)
        for _ in 0..<160 where session.still == nil {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertNotNil(session.still)
        XCTAssertNil(session.player)
        XCTAssertNil(player.currentItem)
    }

    func testVideoBackdropDefaultsEndpointsAndRestartUseTheSameScale() throws {
        let suite = "CalendarMoviePlates." + UUID().uuidString
        let prefs = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { prefs.removePersistentDomain(forName: suite) }
        XCTAssertEqual(CalendarMovieBackdrop.read(prefs), 40)
        let clip = CalendarMovieRequest(id: UUID(), clip: .init(group: .festivals, id: "springFestival"), bookmark: Data(), reduceMotion: false)
        XCTAssertEqual(CalendarMovieBackdrop.opacity(40, for: clip, failure: nil), 0.4)
        XCTAssertNil(CalendarMovieBackdrop.opacity(40, for: nil, failure: nil))
        for (raw, saved, alpha) in [(-2, 0, 0.0), (0, 0, 0.0), (100, 100, 1.0), (103, 100, 1.0), (65, 65, 0.65)] {
            XCTAssertEqual(CalendarMovieBackdrop.write(raw, to: prefs), saved)
            let reopened = try XCTUnwrap(UserDefaults(suiteName: suite))
            XCTAssertEqual(CalendarMovieBackdrop.read(reopened), saved)
            XCTAssertEqual(CalendarMovieBackdrop.opacity(saved, for: clip, failure: nil), alpha)
        }
    }

    func testPlateOpacityBelongsToSelectedOccasionNotCatalogueOrDecoder() {
        let id = UUID()
        func request(_ name: String, bookmark: Data = Data(), reduced: Bool = false) -> CalendarMovieRequest {
            CalendarMovieRequest(id: id, clip: .init(group: .festivals, id: name), bookmark: bookmark, reduceMotion: reduced)
        }
        let spring = request("springFestival")
        for n in [0, 40, 100] {
            let alpha = Double(n) / 100
            XCTAssertNil(CalendarMovieBackdrop.opacity(n, for: nil, failure: nil), "ordinary date must use its original card")
            XCTAssertNil(CalendarMovieBackdrop.opacity(n, for: nil, failure: spring))
            XCTAssertEqual(CalendarMovieBackdrop.opacity(n, for: spring, failure: nil), alpha)
            XCTAssertNil(CalendarMovieBackdrop.opacity(n, for: spring, failure: spring), "keep native missing-art styling")
            for next in [request("newYearsDay"), request("springFestival", bookmark: Data([1])), request("springFestival", reduced: true)] {
                XCTAssertEqual(CalendarMovieBackdrop.opacity(n, for: next, failure: spring), alpha, "stale failure cannot recolor next occasion/source")
            }
        }
    }

    /// In each direction the corners must be opaque green. Fitting would expose transparent bands;
    /// stretching would keep the red outer thirds. This exercises the actual native poster layer.
    @MainActor
    func testPortraitAndLandscapeFillTheViewportWithoutLetterboxOrStretch() throws {
        for (w, h, outW, outH) in [(120, 40, 24, 36), (40, 120, 36, 24)] {
            func context(_ width: Int, _ height: Int) throws -> CGContext {
                try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                    bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
            }
            let source = try context(w, h)
            source.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
            source.fill(CGRect(x: 0, y: 0, width: w, height: h))
            source.setFillColor(red: 0, green: 1, blue: 0, alpha: 1)
            source.fill(w > h ? CGRect(x: (w-h)/2, y: 0, width: h, height: h)
                              : CGRect(x: 0, y: (h-w)/2, width: w, height: w))
            let image = try XCTUnwrap(source.makeImage())
            let rect = CGRect(x: 0, y: 0, width: outW, height: outH)
            let viewport = CalendarMovieViewport(frame: .zero)
            // SwiftUI may resize the representable before the next AppKit layout pass.
            viewport.setFrameSize(rect.size)
            let player = AVPlayer()
            viewport.show(player: player, still: nil)
            XCTAssertEqual(viewport.videoLayer.videoGravity, .resizeAspectFill)
            XCTAssertEqual(viewport.videoLayer.frame, rect)
            XCTAssertEqual(viewport.layer?.masksToBounds, true)
            XCTAssertNil(viewport.hitTest(.zero))
            viewport.show(player: nil, still: image)
            XCTAssertNil(viewport.videoLayer.player)
            XCTAssertEqual(viewport.stillLayer.contentsGravity, .resizeAspectFill)
            XCTAssertEqual(viewport.stillLayer.frame, viewport.videoLayer.frame)
            let result = try context(outW, outH)
            viewport.stillLayer.render(in: result)
            let pixels = try XCTUnwrap(result.data).assumingMemoryBound(to: UInt8.self)
            for (x, y) in [(1,1), (outW-2,1), (1,outH-2), (outW-2,outH-2), (outW/2,outH/2)] {
                let i = 4 * (y*outW + x)
                XCTAssertGreaterThan(pixels[i+1], 230)
                XCTAssertLessThan(pixels[i], 20)
                XCTAssertGreaterThan(pixels[i+3], 245)
            }
            viewport.show(player: nil, still: nil)
            XCTAssertNil(viewport.stillLayer.contents)
        }
    }


    private actor SourceGate {
        var entered = false
        private var opened = false
        private var waiting: CheckedContinuation<Void, Never>?
        func wait() async {
            entered = true
            if opened { return }
            await withCheckedContinuation { waiting = $0 }
        }
        func open() { opened = true; waiting?.resume(); waiting = nil }
    }

    @MainActor
    func testVideoToVideoKeepsLastDeliveredPixelsAndRejectsAnOutOfOrderLoad() async throws {
        let gate = SourceGate()
        let s = CalendarMovieSession()
        let surface = CalendarMovieViewport(frame: CGRect(x: 0, y: 0, width: 48, height: 36))
        let stablePosterLayer = surface.stillLayer
        let host = CALayer()
        host.frame = surface.bounds
        host.backgroundColor = CGColor(red: 0.25, green: 0.5, blue: 0.75, alpha: 1)
        host.addSublayer(try XCTUnwrap(surface.layer))
        func backgroundPixels() throws -> [[UInt8]] {
            let ctx = try XCTUnwrap(CGContext(data: nil, width: 48, height: 36, bitsPerComponent: 8, bytesPerRow: 48*4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
            host.render(in: ctx)
            let bytes = try XCTUnwrap(ctx.data).assumingMemoryBound(to: UInt8.self)
            return [(1,1),(24,18),(46,34)].map { x,y in
                let i = (y*48+x)*4
                return [bytes[i], bytes[i+1], bytes[i+2], bytes[i+3]]
            }
        }
        let empty = try backgroundPixels()
        XCTAssertTrue(empty.allSatisfy { $0[0] > 40 && $0[1] > $0[0] && $0[2] > $0[1] && $0[3] == 255 })
        let a = CalendarMovieRequest(id: UUID(), clip: .init(group: .festivals, id: "springFestival"), bookmark: Data(), reduceMotion: true)
        let b = CalendarMovieRequest(id: UUID(), clip: .init(group: .festivals, id: "newYearsDay"), bookmark: Data(), reduceMotion: false)
        let c = CalendarMovieRequest(id: UUID(), clip: .init(group: .solarTerms, id: "qingming"), bookmark: Data(), reduceMotion: true)
        let root = pack
        s.connect(surface, for: a)
        await s.start(a, bundledRoot: root)
        XCTAssertNotNil(s.still)
        XCTAssertNotNil(surface.stillLayer.contents)
        let shownA = try backgroundPixels()
        XCTAssertNotEqual(shownA, empty)
        s.connect(surface, for: b) // Immediately accept B as the target, but keep just A's static pixels.
        XCTAssertEqual(surface.displayedRequest, a)
        XCTAssertTrue(surface.isHoldingPrevious)
        XCTAssertEqual(try backgroundPixels(), shownA)
        let slow = Task { @MainActor in
            await s.start(b, bundledRoot: root, loadSource: { req, dir in
                await gate.wait()
                return CalendarMovieFolder.open(req.clip, bookmark: req.bookmark, bundledRoot: dir)
            })
        }
        for _ in 0..<100 {
            if await gate.entered { break }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        let entered = await gate.entered
        XCTAssertTrue(entered)
        XCTAssertFalse(s.failed(b))
        XCTAssertEqual(try backgroundPixels(), shownA)
        s.connect(surface, for: c)
        XCTAssertEqual(try backgroundPixels(), shownA)
        var samples = [shownA]
        let sampling = Task { @MainActor in
            while !Task.isCancelled {
                samples.append(try backgroundPixels())
                try await Task.sleep(nanoseconds: 2_000_000)
            }
        }
        await s.start(c, bundledRoot: root)
        let shownC = try backgroundPixels()
        XCTAssertNotEqual(shownC, empty)
        XCTAssertNotEqual(shownC, shownA)
        XCTAssertEqual(surface.displayedRequest, c)
        let latest = try XCTUnwrap(s.still)
        await gate.open()
        await slow.value
        try await Task.sleep(nanoseconds: 20_000_000)
        sampling.cancel()
        _ = try? await sampling.value
        XCTAssertTrue(samples.allSatisfy { $0 == shownA || $0 == shownC }, "no bare card, black or abandoned B")
        XCTAssertTrue(samples.contains(shownC))
        XCTAssertTrue(s.still === latest)
        XCTAssertNil(s.player)
        XCTAssertTrue(surface.stillLayer === stablePosterLayer)
        s.connect(surface, for: nil)
        s.stop()
        XCTAssertNil(surface.stillLayer.contents)
        XCTAssertEqual(try backgroundPixels(), empty)
        var publishes = 0
        let token = s.objectWillChange.sink { publishes += 1 }
        s.stop(); s.stop()
        XCTAssertEqual(publishes, 0)
        token.cancel()
        s.disconnect(surface)
    }

    @MainActor
    func testMissingResourceOnlyActivatesItsOwnFallbackAndStagingCannotFlashBlack() async throws {
        let s = CalendarMovieSession()
        let v = CalendarMovieViewport(frame: CGRect(x: 0, y: 0, width: 48, height: 36))
        let missing = CalendarMovieRequest(id: UUID(), clip: .init(group: .festivals, id: "missing"), bookmark: Data(), reduceMotion: false)
        let ok = CalendarMovieRequest(id: UUID(), clip: .init(group: .festivals, id: "springFestival"), bookmark: Data(), reduceMotion: false)
        s.connect(v, for: missing)
        XCTAssertFalse(s.failed(missing))
        await s.start(missing, bundledRoot: pack)
        XCTAssertTrue(s.failed(missing))
        XCTAssertFalse(s.failed(ok))
        s.connect(v, for: ok)
        await s.start(ok, bundledRoot: pack)
        XCTAssertFalse(s.failed(missing))
        let old = try XCTUnwrap(s.player)
        XCTAssertTrue(v.videoLayer.player === old)
        if !v.videoLayer.isReadyForDisplay { XCTAssertEqual(v.videoLayer.opacity, 0) }
        let retired = v.videoLayer
        s.connect(v, for: nil)
        XCTAssertNil(v.videoLayer.player)
        XCTAssertEqual(retired.opacity, 0)
        s.stop()
        XCTAssertNil(old.currentItem)
        XCTAssertNil(v.stillLayer.contents)
        s.disconnect(v)
    }

    @MainActor
    func testPlayingFrontFreezesUntilNewRealDecoderIsReadyThenReleasesOldItem() async throws {
        let s = CalendarMovieSession()
        let v = CalendarMovieViewport(frame: CGRect(x: 0, y: 0, width: 112, height: 84))
        let a = CalendarMovieRequest(id: UUID(), clip: .init(group: .festivals, id: "springFestival"), bookmark: Data(), reduceMotion: false)
        let b = CalendarMovieRequest(id: UUID(), clip: .init(group: .festivals, id: "newYearsDay"), bookmark: Data(), reduceMotion: false)
        defer { s.disconnect(v) }
        s.connect(v, for: a)
        await s.start(a, bundledRoot: pack)
        for _ in 0..<120 {
            CATransaction.flush()
            if v.displayedRequest == a { break }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        let first = try XCTUnwrap(v.visiblePlayer)
        XCTAssertTrue(v.videoLayer.isReadyForDisplay)
        XCTAssertEqual(v.videoLayer.opacity, 1)
        XCTAssertEqual(v.displayedRequest, a)
        // Change dates while A is actually moving, not after its EOF poster.
        try await Task.sleep(nanoseconds: 60_000_000)
        s.connect(v, for: b)
        XCTAssertTrue(v.visiblePlayer === first)
        XCTAssertEqual(first.rate, 0)
        XCTAssertNotNil(first.currentItem)
        let frozenAt = first.currentTime().seconds
        try await Task.sleep(nanoseconds: 75_000_000)
        XCTAssertEqual(first.currentTime().seconds, frozenAt, accuracy: 0.01)
        XCTAssertEqual(v.displayedRequest, a)
        var visible = [CalendarMovieRequest?]()
        let sampler = Task { @MainActor in
            while !Task.isCancelled {
                visible.append(v.displayedRequest)
                try await Task.sleep(nanoseconds: 1_000_000)
            }
        }
        await s.start(b, bundledRoot: pack)
        for _ in 0..<120 {
            CATransaction.flush()
            if v.displayedRequest == b { break }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        sampler.cancel(); _ = try? await sampler.value
        XCTAssertTrue(visible.allSatisfy { $0 == a || $0 == b })
        XCTAssertEqual(v.displayedRequest, b)
        XCTAssertTrue(v.videoLayer.isReadyForDisplay)
        XCTAssertEqual(v.videoLayer.opacity, 1)
        XCTAssertFalse(v.visiblePlayer === first)
        XCTAssertNil(first.currentItem)
        s.connect(v, for: nil)
        XCTAssertNil(v.visiblePlayer)
        XCTAssertNil(v.displayedRequest)
    }

    @MainActor
    func testHandoffIsBoundedAndTheSlowCurrentDateCanStillFinish() async throws {
        let s = CalendarMovieSession(maximumHandoffNanoseconds: 100_000_000)
        let v = CalendarMovieViewport(frame: CGRect(x: 0, y: 0, width: 48, height: 36))
        func request(_ id: String) -> CalendarMovieRequest {
            .init(id: UUID(), clip: .init(group: .festivals, id: id), bookmark: Data(), reduceMotion: true)
        }
        let a = request("springFestival"), b = request("newYearsDay"), missing = request("missing")
        let gate = SourceGate(), root = pack
        defer { s.disconnect(v) }
        s.connect(v, for: a); await s.start(a, bundledRoot: root)
        s.connect(v, for: b)
        let loading = Task { @MainActor in
            await s.start(b, bundledRoot: root, loadSource: { req, dir in
                await gate.wait()
                return CalendarMovieFolder.open(req.clip, bookmark: req.bookmark, bundledRoot: dir)
            })
        }
        XCTAssertEqual(v.displayedRequest, a)
        for _ in 0..<100 {
            if s.showsFallback(b) { break }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTAssertNil(v.displayedRequest)
        XCTAssertTrue(s.showsFallback(b))
        XCTAssertFalse(s.failed(b))
        XCTAssertFalse(s.showsFallback(a))
        await gate.open(); await loading.value
        XCTAssertEqual(v.displayedRequest, b)
        XCTAssertNotNil(s.still)
        XCTAssertNil(s.player)
        XCTAssertFalse(s.showsFallback(b))
        s.connect(v, for: missing)
        XCTAssertEqual(v.displayedRequest, b)
        await s.start(missing, bundledRoot: root)
        XCTAssertTrue(s.failed(missing)); XCTAssertTrue(s.showsFallback(missing))
        XCTAssertNil(v.displayedRequest); XCTAssertNil(v.stillLayer.contents)
        s.connect(v, for: nil)
        XCTAssertFalse(s.showsFallback(nil))
    }

    @MainActor
    func testHostedMissingClipUncoversFallbackInItsRenderPassNotBefore() async throws {
        let s = CalendarMovieSession(bundledRoot: pack)
        let v = CalendarMovieViewport(frame: CGRect(x: 0, y: 0, width: 48, height: 36))
        let a = CalendarMovieRequest(id: UUID(), clip: .init(group: .festivals, id: "springFestival"), bookmark: Data(), reduceMotion: true)
        let absent = CalendarMovieRequest(id: UUID(), clip: .init(group: .festivals, id: "missing"), bookmark: Data(), reduceMotion: true)
        defer { s.disconnect(v) }
        s.activate(v, for: a, showingFallback: false)
        for _ in 0..<160 {
            if v.displayedRequest == a { break }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTAssertEqual(v.displayedRequest, a)
        s.activate(v, for: absent, showingFallback: false)
        for _ in 0..<160 {
            if s.failed(absent) { break }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTAssertTrue(s.failed(absent))
        XCTAssertEqual(v.displayedRequest, a, "do not expose a bare frame while the new artwork is being inserted")
        s.activate(v, for: absent, showingFallback: true)
        XCTAssertNil(v.displayedRequest)
        XCTAssertNil(v.stillLayer.contents)
        s.activate(v, for: nil, showingFallback: false)
        XCTAssertNil(v.displayedRequest)
    }

    private func resourceFixture() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        for g in ["festivals", "solarTerms"] {
            try FileManager.default.createDirectory(at: root.appendingPathComponent(g), withIntermediateDirectories: true)
        }
        return root
    }

    private func fixturePicture(_ url: URL, uti: String = "public.png", red: CGFloat = 1, green: CGFloat = 0,
                                width: Int = 19, height: Int = 13, frames: Int = 1) throws {
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red: red, green: green, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let picture = try XCTUnwrap(context.makeImage())
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, uti as CFString, frames, nil))
        for index in 0..<frames {
            if index == 0 { CGImageDestinationAddImage(destination, picture, nil) }
            else {
                context.setFillColor(red: 0, green: 0, blue: 1, alpha: 1)
                context.fill(CGRect(x: 0, y: 0, width: width, height: height))
                CGImageDestinationAddImage(destination, try XCTUnwrap(context.makeImage()), nil)
            }
        }
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }

    private func signature(_ image: CGImage?) throws -> [UInt8] {
        let cg = try XCTUnwrap(image)
        let context = try XCTUnwrap(CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        context.draw(cg, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        let data = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        return Array(UnsafeBufferPointer(start: data, count: 4))
    }

    @MainActor
    func testImagesOnlyStayWithinTheirCategoryUsePNGFirstAndNeverStartAPlayer() async throws {
        let root = try resourceFixture()
        defer { try? FileManager.default.removeItem(at: root) }
        try fixturePicture(root.appendingPathComponent("festivals/qingming.png"))
        try fixturePicture(root.appendingPathComponent("festivals/qingming.jpg"), uti: "public.jpeg", red: 0, green: 1)
        try fixturePicture(root.appendingPathComponent("solarTerms/qingming.JPEG"), uti: "public.jpeg", red: 0, green: 1)
        let bookmark = try CalendarMovieFolder.makeBookmark(root)
        let s = CalendarMovieSession()
        defer { s.stop() }
        for reduce in [false, true] {
            await s.start(.init(group: .festivals, id: "qingming"), bookmark: bookmark, reduceMotion: reduce, bundledRoot: pack)
            let red = try signature(s.still); XCTAssertGreaterThan(red[0], 245); XCTAssertLessThan(red[1], 10)
            XCTAssertNil(s.player)
            await s.start(.init(group: .solarTerms, id: "qingming"), bookmark: bookmark, reduceMotion: reduce, bundledRoot: pack)
            let green = try signature(s.still); XCTAssertGreaterThan(green[1], 245); XCTAssertLessThan(green[0], 10)
            XCTAssertNil(s.player)
        }
        let empty = CalendarMovieRequest(id: UUID(), clip: .init(group: .festivals, id: "springFestival"), bookmark: bookmark, reduceMotion: false)
        await s.start(empty, bundledRoot: pack)
        XCTAssertTrue(s.failed(empty), "a partial custom folder does not borrow the default pack")
        XCTAssertNil(s.still); XCTAssertNil(s.player)
    }

    @MainActor
    func testMovieAndImagePrecedenceAndUnreadableMovieRescuesToJPEG() async throws {
        let root = try resourceFixture()
        defer { try? FileManager.default.removeItem(at: root) }
        let output = root.appendingPathComponent("festivals/springFestival.mp4")
        try FileManager.default.copyItem(at: try XCTUnwrap(lease(.festivals, "springFestival")?.file), to: output)
        try fixturePicture(root.appendingPathComponent("festivals/springFestival.jpg"), uti: "public.jpeg")
        let v = CalendarMovieSession()
        defer { v.stop() }
        let clip = CalendarLocalClip(group: .festivals, id: "springFestival")
        await v.start(clip, bookmark: Data(), reduceMotion: false, bundledRoot: root)
        XCTAssertNotNil(v.player); XCTAssertNil(v.still)
        await v.start(clip, bookmark: Data(), reduceMotion: true, bundledRoot: root)
        XCTAssertEqual(v.still?.width, 19); XCTAssertNil(v.player)
        // A harmless incomplete MP4 header passes extension/header dispatch but has no video track.
        try Data([0,0,0,16] + Array("ftypisom".utf8) + [0,0,0,0]).write(to: output)
        let bad = CalendarMovieRequest(id: UUID(), clip: clip, bookmark: Data(), reduceMotion: false)
        await v.start(bad, bundledRoot: root)
        XCTAssertNil(v.player); XCTAssertFalse(v.showsFallback(bad)); XCTAssertEqual(v.still?.width, 19)
        XCTAssertGreaterThan(try signature(v.still)[0], 245)
    }

    @MainActor
    func testRejectsWrongTypesOversizeAndLinkedImagesButCanUseTheMoviePoster() async throws {
        let root = try resourceFixture()
        defer { try? FileManager.default.removeItem(at: root) }
        let image = root.appendingPathComponent("festivals/springFestival.png")
        try fixturePicture(image, uti: "com.compuserve.gif")
        try fixturePicture(root.appendingPathComponent("solarTerms/majorCold.png"), width: 8_193, height: 1)
        try fixturePicture(root.appendingPathComponent("festivals/lanternFestival.png"))
        try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("solarTerms/whiteDew.png"),
                                                 withDestinationURL: root.appendingPathComponent("festivals/lanternFestival.png"))
        // A real animated PNG is not treated as an approved static illustration.
        try fixturePicture(root.appendingPathComponent("solarTerms/grainFull.png"), frames: 2)
        XCTAssertFalse(CalendarResourceImages.allows(width: 0, height: 0))
        XCTAssertFalse(CalendarResourceImages.allows(width: 8_000, height: 4_000))
        XCTAssertTrue(CalendarResourceImages.allows(width: 8_000, height: 3_000))
        let s = CalendarMovieSession()
        defer { s.stop() }
        for (group, id) in [(CalendarLocalClip.Group.festivals,"springFestival"),(.solarTerms,"majorCold"),(.solarTerms,"whiteDew"),(.solarTerms,"grainFull")] {
            let request = CalendarMovieRequest(id: UUID(), clip: .init(group: group, id: id), bookmark: Data(), reduceMotion: true)
            await s.start(request, bundledRoot: root)
            XCTAssertTrue(s.failed(request), id); XCTAssertNil(s.still); XCTAssertNil(s.player)
        }
        try FileManager.default.copyItem(at: try XCTUnwrap(lease(.festivals, "springFestival")?.file),
                                        to: root.appendingPathComponent("festivals/springFestival.mp4"))
        await s.start(.init(group: .festivals, id: "springFestival"), bookmark: Data(), reduceMotion: true, bundledRoot: root)
        XCTAssertGreaterThan(try XCTUnwrap(s.still).width, 500); XCTAssertNil(s.player)
    }

    @MainActor
    func testVideoToImageToVideoKeepsFrontAndRejectsLateImage() async throws {
        let root = try resourceFixture()
        defer { try? FileManager.default.removeItem(at: root) }
        for id in ["springFestival","newYearsDay"] {
            try FileManager.default.copyItem(at: try XCTUnwrap(lease(.festivals, id)?.file),
                to: root.appendingPathComponent("festivals/" + id + ".mp4"))
        }
        try fixturePicture(root.appendingPathComponent("festivals/qingming.png"))
        try fixturePicture(root.appendingPathComponent("solarTerms/qingming.png"), red: 0, green: 1)
        let bookmark = try CalendarMovieFolder.makeBookmark(root)
        func request(_ group: CalendarLocalClip.Group, _ id: String, _ reduced: Bool) -> CalendarMovieRequest {
            .init(id: UUID(), clip: .init(group: group, id: id), bookmark: bookmark, reduceMotion: reduced)
        }
        let a = request(.festivals, "springFestival", true), b = request(.festivals, "qingming", false)
        let skipped = request(.solarTerms, "qingming", true), c = request(.festivals, "newYearsDay", false)
        let s = CalendarMovieSession()
        let surface = CalendarMovieViewport(frame: CGRect(x: 0, y: 0, width: 80, height: 60))
        defer { s.disconnect(surface) }
        s.connect(surface, for: a); await s.start(a, bundledRoot: root)
        XCTAssertEqual(surface.displayedRequest, a)
        s.connect(surface, for: b); XCTAssertEqual(surface.displayedRequest, a)
        await s.start(b, bundledRoot: root)
        XCTAssertEqual(surface.displayedRequest, b); XCTAssertGreaterThan(try signature(s.still)[0], 245)
        let gate = SourceGate()
        s.connect(surface, for: skipped)
        let delayed = Task { @MainActor in
            await s.start(skipped, bundledRoot: root, loadImage: { req, directory in
                await gate.wait()
                return await CalendarResourceImages.shared.read(req, bundledRoot: directory)
            })
        }
        for _ in 0..<100 {
            if await gate.entered { break }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        s.connect(surface, for: c); XCTAssertEqual(surface.displayedRequest, b)
        await s.start(c, bundledRoot: root)
        for _ in 0..<120 {
            CATransaction.flush()
            if surface.displayedRequest == c { break }
            XCTAssertEqual(surface.displayedRequest, b, "no bare card or skipped green image")
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTAssertEqual(surface.displayedRequest, c)
        await gate.open(); await delayed.value
        XCTAssertEqual(surface.displayedRequest, c); XCTAssertNotNil(surface.visiblePlayer); XCTAssertNil(s.still)
    }

    /// A benign editor saves a new file while this date is still displayed. The existing
    /// lease must keep the original movie; the next read must see the replacement.
    @MainActor
    func testPrivateMovieIsStableAcrossAtomicReplacementAndNormalStop() async throws {
        let root = try resourceFixture()
        defer { try? FileManager.default.removeItem(at: root) }
        let clip = CalendarLocalClip(group: .festivals, id: "springFestival")
        let bookmark = try CalendarMovieFolder.makeBookmark(root)
        let dst = root.appendingPathComponent("festivals/springFestival.mp4")
        let a = try XCTUnwrap(lease(.festivals, "springFestival"))
        let b = try XCTUnwrap(lease(.festivals, "qingming"))
        try Data(contentsOf: a.file).write(to: dst, options: .atomic)
        let privateA = try XCTUnwrap(CalendarMovieFolder.open(clip, bookmark: bookmark, bundledRoot: pack))
        XCTAssertFalse(privateA.file.isFileURL)
        try Data(contentsOf: b.file).write(to: dst, options: .atomic)
        let privateB = try XCTUnwrap(CalendarMovieFolder.open(clip, bookmark: bookmark, bundledRoot: pack))
        XCTAssertNotEqual(privateA.file, privateB.file)
        let player = CalendarMovieSession()
        defer { player.stop() }
        func poster(_ source: CalendarMovieFolder.Lease) async throws -> [UInt8] {
            let req = CalendarMovieRequest(id: UUID(), clip: clip, bookmark: bookmark, reduceMotion: true)
            await player.start(req, loadImage: { _,_ in nil }, loadSource: { _,_ in source })
            XCTAssertNil(player.player)
            return try signature(player.still)
        }
        let originalA = try await poster(a), originalB = try await poster(b)
        XCTAssertNotEqual(originalA, originalB)
        let heldA = try await poster(privateA), heldB = try await poster(privateB)
        XCTAssertEqual(heldA, originalA); XCTAssertEqual(heldB, originalB)
        // Exercise native metadata and ordinary playback via the private delegate *after* the source is gone.
        try FileManager.default.removeItem(at: dst)
        let asset = privateA.asset()
        let tracks = try await asset.loadTracks(withMediaType: .video)
        XCTAssertEqual(tracks.count, 1)
        let surface = CalendarMovieViewport(frame: CGRect(x: 0, y: 0, width: 80, height: 60))
        let req = CalendarMovieRequest(id: UUID(), clip: clip, bookmark: bookmark, reduceMotion: false)
        player.connect(surface, for: req)
        await player.start(req, loadSource: { _,_ in privateA })
        for _ in 0..<180 where surface.displayedRequest != req {
            CATransaction.flush(); try await Task.sleep(nanoseconds: 10_000_000)
        }
        let running = try XCTUnwrap(surface.visiblePlayer)
        XCTAssertEqual(surface.displayedRequest, req); XCTAssertTrue(surface.videoLayer.isReadyForDisplay)
        player.stop()
        XCTAssertNil(running.currentItem); XCTAssertNil(surface.displayedRequest)
        player.disconnect(surface)
    }

    @MainActor
    func testPrivateMovieEndsAtVideoSampleNotTrailingAudioAndReleasesItsLease() async throws {
        // Generated 96x72 solid-color H.264 (0.75s) + silent AAC (14s); no network or extra tools.
        let fixture = repo.appendingPathComponent("SimpleCalendarTests/Fixtures/short-picture-long-audio.mp4")
        let root = try resourceFixture()
        defer { try? FileManager.default.removeItem(at: root) }
        let clip = CalendarLocalClip(group: .festivals, id: "newYearsDay")
        try FileManager.default.copyItem(at: fixture, to: root.appendingPathComponent("festivals/newYearsDay.mp4"))
        let bookmark = try CalendarMovieFolder.makeBookmark(root)
        let s = CalendarMovieSession()
        defer { s.stop() }
        weak var weakLease: CalendarMovieFolder.Lease?
        do {
            let source = try XCTUnwrap(CalendarMovieFolder.open(clip, bookmark: bookmark, bundledRoot: pack))
            weakLease = source
            let asset = source.asset()
            let whole = try await asset.load(.duration)
            let tracks = try await asset.loadTracks(withMediaType: .video)
            let track = try XCTUnwrap(tracks.first)
            let range = try await track.load(.timeRange)
            XCTAssertGreaterThan(whole.seconds, 10)
            XCTAssertEqual(range.duration.seconds, 0.75, accuracy: 0.04)
            let req = CalendarMovieRequest(id: UUID(), clip: clip, bookmark: bookmark, reduceMotion: false)
            await s.start(req, loadSource: { _,_ in source })
            let item = try XCTUnwrap(s.player?.currentItem)
            XCTAssertEqual(item.forwardPlaybackEndTime.seconds, CMTimeRangeGetEnd(range).seconds, accuracy: 0.01)
        }
        for _ in 0..<120 where s.still == nil { try await Task.sleep(nanoseconds: 30_000_000) }
        let end = try signature(s.still)
        XCTAssertNil(s.player); XCTAssertNil(weakLease)
        await s.start(clip, bookmark: bookmark, reduceMotion: true, bundledRoot: pack)
        XCTAssertNil(s.player); XCTAssertEqual(try signature(s.still), end)
    }

    @MainActor
    func testPrivateLeaseReleasedOnDecoderFailureAndStopBeforeEnd() async throws {
        let root = try resourceFixture()
        defer { try? FileManager.default.removeItem(at: root) }
        let dst = root.appendingPathComponent("festivals/newYearsDay.mp4")
        let clip = CalendarLocalClip(group: .festivals, id: "newYearsDay")
        let bookmark = try CalendarMovieFolder.makeBookmark(root)
        let s = CalendarMovieSession()
        defer { s.stop() }
        let good = try XCTUnwrap(lease(.festivals, "newYearsDay"))
        try FileManager.default.copyItem(at: good.file, to: dst)
        weak var running: CalendarMovieFolder.Lease?
        do {
            let l = try XCTUnwrap(CalendarMovieFolder.open(clip, bookmark: bookmark, bundledRoot: pack))
            running = l
            let req = CalendarMovieRequest(id: UUID(), clip: clip, bookmark: bookmark, reduceMotion: false)
            await s.start(req, loadSource: { _, _ in l })
            XCTAssertNotNil(s.player)
        }
        XCTAssertNotNil(running)
        s.stop()
        XCTAssertNil(running); XCTAssertNil(s.player)
        // Interrupted export: only the original MP4 header was written, no media tracks.
        let header = try Data(contentsOf: good.file).prefix(24)
        try header.write(to: dst, options: .atomic)
        weak var failed: CalendarMovieFolder.Lease?
        let req = CalendarMovieRequest(id: UUID(), clip: clip, bookmark: bookmark, reduceMotion: false)
        do {
            let l = try XCTUnwrap(CalendarMovieFolder.open(clip, bookmark: bookmark, bundledRoot: pack))
            failed = l
            await s.start(req, loadImage: { _, _ in nil }, loadSource: { _, _ in l })
        }
        XCTAssertTrue(s.failed(req)); XCTAssertNil(s.player); XCTAssertNil(failed)
    }

    func testFolderPickerAndPlaybackAgreeOnOneCategoryAndSystemTemporaryAlias() throws {
        let fm = FileManager.default
        let root = URL(fileURLWithPath: "/tmp/calendar-folder-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        let onlyGroup = root.appendingPathComponent("solarTerms", isDirectory: true)
        try fm.createDirectory(at: onlyGroup, withIntermediateDirectories: false)
        let original = try XCTUnwrap(lease(.solarTerms, "qingming"))
        try fm.copyItem(at: original.file, to: onlyGroup.appendingPathComponent("qingming.mp4"))
        let saved = try CalendarMovieFolder.makeBookmark(root)
        let clip = CalendarLocalClip(group: .solarTerms, id: "qingming")
        XCTAssertNotNil(CalendarMovieFolder.open(clip, bookmark: saved, bundledRoot: pack))
        let empty = root.appendingPathComponent("empty", isDirectory: true)
        try fm.createDirectory(at: empty, withIntermediateDirectories: false)
        XCTAssertThrowsError(try CalendarMovieFolder.makeBookmark(empty))
        // No replacement was returned for the empty folder. The previous selection is still usable.
        XCTAssertNotNil(CalendarMovieFolder.open(clip, bookmark: saved, bundledRoot: pack))
    }

    @MainActor
    func testLateFirstPictureUsesTheMovieTimelineInPlaybackAndReduceMotion() async throws {
        // The first 1.5 seconds are an empty video edit; picture runs to 2.25s while audio runs to 14s.
        let fixture = repo.appendingPathComponent("SimpleCalendarTests/Fixtures/late-picture-long-audio.mp4")
        let root = try resourceFixture()
        defer { try? FileManager.default.removeItem(at: root) }
        let clip = CalendarLocalClip(group: .festivals, id: "newYearsDay")
        try FileManager.default.copyItem(at: fixture, to: root.appendingPathComponent("festivals/newYearsDay.mp4"))
        let bookmark = try CalendarMovieFolder.makeBookmark(root)
        let source = try XCTUnwrap(CalendarMovieFolder.open(clip, bookmark: bookmark, bundledRoot: pack))
        let asset = source.asset(), generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
        let expected = try await generator.image(at: CMTime(value: 53, timescale: 24))
        XCTAssertEqual(expected.actualTime.seconds, 53.0 / 24, accuracy: 0.001)
        let color = try signature(expected.image)
        let s = CalendarMovieSession()
        defer { s.stop() }
        await s.start(clip, bookmark: bookmark, reduceMotion: false, bundledRoot: pack)
        let player = try XCTUnwrap(s.player), item = try XCTUnwrap(player.currentItem)
        XCTAssertGreaterThanOrEqual(player.currentTime().seconds, 1.49)
        XCTAssertEqual(item.forwardPlaybackEndTime.seconds, 2.25, accuracy: 0.01)
        for _ in 0..<120 where s.still == nil { try await Task.sleep(nanoseconds: 30_000_000) }
        XCTAssertNil(s.player); XCTAssertEqual(try signature(s.still), color)
        await s.start(clip, bookmark: bookmark, reduceMotion: true, bundledRoot: pack)
        XCTAssertNil(s.player); XCTAssertEqual(try signature(s.still), color)
    }
}
