import AppKit
import AVFoundation
import Darwin
import ImageIO
import SwiftUI

/// Deliberately not a URL or free-form path. The theme parser binds it to its enclosing occasion.
struct CalendarLocalClip: Decodable, Equatable, Sendable {
    enum Group: String, Decodable, Sendable { case festivals, solarTerms }
    let group: Group
    let id: String

    var validID: Bool {
        let b = Array(id.utf8)
        func letter(_ x: UInt8) -> Bool { (65...90).contains(x) || (97...122).contains(x) }
        return (1...48).contains(b.count) && b.first.map(letter) == true &&
            b.allSatisfy { letter($0) || (48...57).contains($0) }
    }
}

enum CalendarMovieFolder {
    static let bookmarkKey = "calendar.localMovieFolder.v1"
    static let bundledName = "seasonal-festivals"
    static let bundledDisplayName = "四时节令"
    private struct InvalidFolder: LocalizedError {
        var errorDescription: String? { "请选择含 festivals 或 solarTerms 子目录的本机素材文件夹。" }
    }

    /// The asset never reopens a user-controlled pathname. Only the built-in App resources use file URLs.
    final class Lease: @unchecked Sendable {
        let file: URL
        private let copy: MovieCopy?
        fileprivate init(bundled: URL) { file = bundled; copy = nil }
        fileprivate init(copy: MovieCopy) { file = copy.url; self.copy = copy }

        func asset() -> AVURLAsset {
            let asset = AVURLAsset(url: file, options: [
                AVURLAssetPreferPreciseDurationAndTimingKey: true,
                AVURLAssetReferenceRestrictionsKey: NSNumber(value: AVAssetReferenceRestrictions.forbidAll.rawValue)
            ])
            if let copy { asset.resourceLoader.setDelegate(copy, queue: MovieCopy.queue) }
            return asset
        }
    }

    /// An unnamed, owner-only temporary file. Unlink it *before* writing any media: even process
    /// termination leaves no named media cache. The last lease releases the descriptor and storage.
    fileprivate final class MovieCopy: NSObject, AVAssetResourceLoaderDelegate, @unchecked Sendable {
        static let queue = DispatchQueue(label: "local.calendar.movie.ranges", qos: .userInitiated)
        let url = URL(string: "calendar-private-media://clip/\(UUID().uuidString).mp4")!
        let handle: FileHandle
        let length: Int
        private init(_ handle: FileHandle, length: Int) { self.handle = handle; self.length = length }

        static func capture(from fd: Int32, info: stat) -> MovieCopy? {
            guard !Task.isCancelled else { return nil }
            // The system supplies the per-user temporary directory, not the selected media folder.
            let dir = Darwin.open(FileManager.default.temporaryDirectory.path, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
            guard dir >= 0 else { return nil }
            defer { Darwin.close(dir) }
            let name = ".calendar-movie-" + UUID().uuidString
            let dest = openat(dir, name, O_RDWR | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, mode_t(0o600))
            guard dest >= 0 else { return nil }
            let h = FileHandle(fileDescriptor: dest, closeOnDealloc: true)
            guard unlinkat(dir, name, 0) == 0 else { return nil }
            let size = Int(info.st_size)
            var buf = [UInt8](repeating: 0, count: min(size, 262_144))
            let copied = buf.withUnsafeMutableBytes { raw -> Bool in
                guard let ptr = raw.baseAddress else { return false }
                var cursor = 0
                while cursor < size {
                    guard !Task.isCancelled else { return false }
                    let n = pread(fd, ptr, min(raw.count, size - cursor), off_t(cursor))
                    if n < 0 && errno == EINTR { continue }
                    guard n > 0 else { return false }
                    var written = 0
                    while written < n {
                        let m = pwrite(dest, ptr.advanced(by: written), n - written, off_t(cursor + written))
                        if m < 0 && errno == EINTR { continue }
                        guard m > 0 else { return false }
                        written += m
                    }
                    cursor += n
                }
                return true
            }
            var current = stat(), privateInfo = stat()
            guard copied, !Task.isCancelled, fstat(fd, &current) == 0, current.st_size == info.st_size,
                  current.st_mtimespec.tv_sec == info.st_mtimespec.tv_sec, current.st_mtimespec.tv_nsec == info.st_mtimespec.tv_nsec,
                  current.st_ctimespec.tv_sec == info.st_ctimespec.tv_sec, current.st_ctimespec.tv_nsec == info.st_ctimespec.tv_nsec,
                  fstat(dest, &privateInfo) == 0, privateInfo.st_size == info.st_size, privateInfo.st_nlink == 0,
                  CalendarMovieFolder.hasMovieHeader(dest) else { return nil }
            return MovieCopy(h, length: size)
        }

        func resourceLoader(_ loader: AVAssetResourceLoader, shouldWaitForLoadingOfRequestedResource r: AVAssetResourceLoadingRequest) -> Bool {
            guard r.request.url == url else { r.finishLoading(with: URLError(.unsupportedURL)); return true }
            if let info = r.contentInformationRequest {
                info.contentType = "public.mpeg-4"
                info.contentLength = Int64(length)
                info.isByteRangeAccessSupported = true
            }
            if let range = r.dataRequest {
                let start = range.requestedOffset
                var offset = range.currentOffset
                guard start >= 0, offset >= start, range.requestedLength >= 0 else {
                    r.finishLoading(with: URLError(.cannotDecodeContentData)); return true
                }
                let available = Int64(length)
                let end = start >= available ? available : (range.requestsAllDataToEndOfResource
                    ? available : start + min(available - start, Int64(range.requestedLength)))
                while offset < end {
                    if r.isCancelled { return true }
                    var data = Data(count: Int(min(end - offset, 131_072)))
                    let wanted = data.count
                    let n = data.withUnsafeMutableBytes { ptr in
                        pread(handle.fileDescriptor, ptr.baseAddress!, wanted, off_t(offset))
                    }
                    if n < 0 && errno == EINTR { continue }
                    guard n > 0 else { r.finishLoading(with: URLError(.cannotDecodeContentData)); return true }
                    if n < wanted { data.count = n }
                    range.respond(with: data)
                    offset += Int64(n)
                }
            }
            r.finishLoading()
            return true
        }
    }

    fileprivate static func hasMovieHeader(_ fd: Int32) -> Bool {
        var bytes = [UInt8](repeating: 0, count: 12)
        let n = bytes.withUnsafeMutableBytes { pread(fd, $0.baseAddress!, $0.count, 0) }
        return n == 12 && bytes[4..<8].elementsEqual("ftyp".utf8)
    }

    /// Only called for a directory explicitly chosen by the user. An unsuccessful choice preserves the old bookmark.
    static func makeBookmark(_ selected: URL) throws -> Data {
        let access = selected.startAccessingSecurityScopedResource()
        defer { if access { selected.stopAccessingSecurityScopedResource() } }
        guard [CalendarLocalClip.Group.festivals, .solarTerms].contains(where: {
            withGroup(in: selected, named: $0) { _, _ in true } == true
        }) else { throw InvalidFolder() }
        if let scoped = try? selected.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess],
                                                   includingResourceValuesForKeys: nil, relativeTo: nil) { return scoped }
        // A non-sandboxed macOS build may only provide an ordinary bookmark to the user-selected directory.
        return try selected.bookmarkData(options: [.minimalBookmark], includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    fileprivate enum FileKind: String {
        case mp4, png, jpg, jpeg, upperPNG = "PNG", upperJPG = "JPG", upperJPEG = "JPEG"
        var maximumBytes: Int { self == .mp4 ? 67_108_864 : CalendarResourceImages.maximumBytes }
        var imageUTI: String? {
            switch self {
            case .png, .upperPNG: return "public.png"
            case .jpg, .jpeg, .upperJPG, .upperJPEG: return "public.jpeg"
            case .mp4: return nil
            }
        }
    }

    /// Walk from the filesystem root; O_NOFOLLOW on a final, multi-component path would
    /// otherwise still follow changes to one of its parent directories. Only macOS's fixed,
    /// system-owned aliases for its private directories are normalized.
    private static func directoryFD(_ url: URL) -> Int32 {
        var parts = url.pathComponents
        guard parts.first == "/", !parts.contains("."), !parts.contains("..") else { return -1 }
        parts.removeFirst()
        if let first = parts.first, ["var", "tmp", "etc"].contains(first) { parts.insert("private", at: 0) }
        let opts = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
        var fd = Darwin.open("/", opts)
        for part in parts {
            guard fd >= 0 else { return -1 }
            let next = openat(fd, part, opts)
            Darwin.close(fd); fd = next
        }
        return fd
    }

    /// The picker and the decoder validate exactly the same directory and filesystem boundary.
    private static func withGroup<T>(in root: URL, named name: CalendarLocalClip.Group,
                                     _ read: (Int32, dev_t) -> T?) -> T? {
        guard root.isFileURL, (root.host ?? "").isEmpty || root.host == "localhost" else { return nil }
        let rootFD = directoryFD(root)
        guard rootFD >= 0 else { return nil }
        defer { Darwin.close(rootFD) }
        var mount = statfs(), ri = stat()
        guard fstatfs(rootFD, &mount) == 0, (mount.f_flags & UInt32(MNT_LOCAL)) != 0,
              fstat(rootFD, &ri) == 0 else { return nil }
        let group = openat(rootFD, name.rawValue, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard group >= 0 else { return nil }
        defer { Darwin.close(group) }
        var gi = stat()
        guard fstat(group, &gi) == 0, ri.st_dev == gi.st_dev else { return nil }
        return read(group, ri.st_dev)
    }

    /// Pin the selected local root, group and regular file before validating bytes. Never follow
    /// entries or cross a mounted filesystem inside the selected root. The scope ends after this
    /// read; neither the player nor ImageIO needs access to the original afterward.
    fileprivate static func withFile<T>(_ clip: CalendarLocalClip, bookmark: Data, bundledRoot: URL?, kind: FileKind,
                                        _ read: (Int32, stat, URL) -> T?) -> T? {
        guard clip.validID, !Task.isCancelled else { return nil }
        let root: URL
        if bookmark.isEmpty {
            guard let bundledRoot else { return nil }; root = bundledRoot
        } else {
            guard bookmark.count <= 65_536 else { return nil }
            var stale = false
            let plain: URL.BookmarkResolutionOptions = [.withoutUI, .withoutMounting]
            guard let url = (try? URL(resolvingBookmarkData: bookmark, options: plain.union(.withSecurityScope),
                                      relativeTo: nil, bookmarkDataIsStale: &stale)) ??
                            (try? URL(resolvingBookmarkData: bookmark, options: plain,
                                      relativeTo: nil, bookmarkDataIsStale: &stale)), !stale else { return nil }
            root = url
        }
        let access = !bookmark.isEmpty && root.startAccessingSecurityScopedResource()
        defer { if access { root.stopAccessingSecurityScopedResource() } }
        return withGroup(in: root, named: clip.group) { group, device in
            let name = clip.id + "." + kind.rawValue
            let fd = openat(group, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
            guard fd >= 0 else { return nil }
            defer { Darwin.close(fd) }
            var info = stat()
            guard fstat(fd, &info) == 0, info.st_dev == device, (info.st_mode & S_IFMT) == S_IFREG,
                  (16...off_t(kind.maximumBytes)).contains(info.st_size), !Task.isCancelled else { return nil }
            return read(fd, info, root.appendingPathComponent(clip.group.rawValue).appendingPathComponent(name))
        }
    }

    static func open(_ clip: CalendarLocalClip, bookmark: Data, bundledRoot: URL?) -> Lease? {
        withFile(clip, bookmark: bookmark, bundledRoot: bundledRoot, kind: .mp4) { fd, info, file in
            guard hasMovieHeader(fd) else { return nil }
            if bookmark.isEmpty { return Lease(bundled: file) } // App's packaged resources are immutable.
            return MovieCopy.capture(from: fd, info: info).map { Lease(copy: $0) }
        }
    }
}

private actor CalendarMovieSources {
    static let shared = CalendarMovieSources()
    nonisolated static func load(_ request: CalendarMovieRequest, root: URL?) async -> CalendarMovieFolder.Lease? {
        await shared.read(request, root: root)
    }
    func read(_ request: CalendarMovieRequest, root: URL?) -> CalendarMovieFolder.Lease? {
        CalendarMovieFolder.open(request.clip, bookmark: request.bookmark,
            bundledRoot: root ?? Bundle.main.url(forResource: CalendarMovieFolder.bundledName, withExtension: nil))
    }
}

/// Serial, off-main ImageIO work for user-selected local originals. Never asks a URL decoder
/// to fetch anything: only bounded bytes from a regular file inside this selected category enter ImageIO.
actor CalendarResourceImages {
    static let shared = CalendarResourceImages()
    static let maximumBytes = 24 * 1_024 * 1_024
    static func allows(width: Int, height: Int) -> Bool {
        (1...8_192).contains(width) && (1...8_192).contains(height) && width <= 24_000_000 / height
    }

    nonisolated static func load(_ request: CalendarMovieRequest, _ root: URL?) async -> CGImage? {
        await shared.read(request, bundledRoot: root)
    }

    func read(_ request: CalendarMovieRequest, bundledRoot: URL?) -> CGImage? {
        let root = bundledRoot ?? Bundle.main.url(forResource: CalendarMovieFolder.bundledName, withExtension: nil)
        let kinds: [CalendarMovieFolder.FileKind] = [.png, .upperPNG, .jpg, .upperJPG, .jpeg, .upperJPEG]
        for kind in kinds {
            if Task.isCancelled { return nil }
            guard let uti = kind.imageUTI else { continue }
            if let result = CalendarMovieFolder.withFile(request.clip, bookmark: request.bookmark, bundledRoot: root, kind: kind, { fd, info, _ in
                Self.decode(fd: fd, info: info, as: uti)
            }) { return result }
        }
        return nil
    }

    private static func decode(fd: Int32, info: stat, as uti: String) -> CGImage? {
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: false)
        guard !Task.isCancelled,
              let data = try? handle.read(upToCount: maximumBytes + 1), data.count == Int(info.st_size),
              let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetType(source) as String? == uti, CGImageSourceGetCount(source) == 1,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let w = properties[kCGImagePropertyPixelWidth] as? Int, let h = properties[kCGImagePropertyPixelHeight] as? Int,
              allows(width: w, height: h), !Task.isCancelled else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 1_280,
            kCGImageSourceShouldCacheImmediately: true]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete, !Task.isCancelled else { return nil }
        return image
    }
}

struct CalendarMovieRequest: Equatable, Sendable {
    let id: UUID
    let clip: CalendarLocalClip
    let bookmark: Data
    let reduceMotion: Bool
}

@MainActor
final class CalendarMovieSession: ObservableObject {
    private struct Frame {
        var request: CalendarMovieRequest?
        var player: AVPlayer?
        var still: CGImage?
        var unavailable = false
    }
    @Published private var frame = Frame()
    var player: AVPlayer? { frame.player }
    var still: CGImage? { frame.still }
    private weak var viewport: CalendarMovieViewport?
    private var expected: CalendarMovieRequest?
    private var sourceTask: Task<Void, Never>?
    private var handoffTimer: Task<Void, Never>?
    private let maximumHandoffNanoseconds: UInt64
    private let bundledRoot: URL?
    private var overlayDriven = false
    @Published private var slowRequest: CalendarMovieRequest?

    init(maximumHandoffNanoseconds: UInt64 = 1_500_000_000, bundledRoot: URL? = nil) {
        self.maximumHandoffNanoseconds = maximumHandoffNanoseconds
        self.bundledRoot = bundledRoot
    }

    // The native update owns both the expected ID and the load task. There is no race between
    // a SwiftUI task for B and a separate update of the native layer to C.
    func activate(_ surface: CalendarMovieViewport, for request: CalendarMovieRequest?, showingFallback: Bool) {
        overlayDriven = true
        if viewport !== surface || expected != request {
            connect(surface, for: request)
            sourceTask = Task { @MainActor [weak self, weak surface] in
                guard let self, let surface, !Task.isCancelled, self.viewport === surface, self.expected == request else { return }
                if let request { await self.start(request, bundledRoot: self.bundledRoot) } else { self.stop() }
            }
        } else { draw(frame) }
        // The SwiftUI update which inserts the chosen date's fallback also uncovers it.
        // Do not flash the bare card for a frame in between the native and SwiftUI commits.
        if showingFallback, showsFallback(request) {
            if failed(request) { surface.clear() }
            else if surface.isHoldingPrevious { surface.dropVisibleFrame() }
        }
    }
    func connect(_ surface: CalendarMovieViewport, for request: CalendarMovieRequest?) {
        if viewport !== surface || expected != request {
            if let old = viewport, old !== surface { old.didPresent = nil; old.clear() }
            sourceTask?.cancel(); sourceTask = nil
            rescueTask?.cancel(); rescueTask = nil
            token = UUID() // late EOF, KVO and file loads are invalid from this point onwards
            viewport = surface
            expected = request
            surface.didPresent = { [weak self, weak surface] committed in
                guard let self, let surface, self.viewport === surface, self.expected == committed else { return }
                self.cancelHandoffTimer()
                if self.slowRequest == committed, committed != nil {
                    self.slowRequest = nil
                }
            }
            if slowRequest != nil, slowRequest != request, surface.isHoldingPrevious { surface.dropVisibleFrame() }
            surface.expect(request)
            armHandoffTimerIfNeeded()
        }
        draw(frame)
    }
    func disconnect(_ surface: CalendarMovieViewport) {
        guard viewport === surface else { return }
        stop()
        surface.didPresent = nil
        viewport = nil
        overlayDriven = false
    }
    private func cancelHandoffTimer() {
        handoffTimer?.cancel()
        handoffTimer = nil
    }
    private func armHandoffTimerIfNeeded() {
        guard let surface = viewport, surface.isHoldingPrevious else { cancelHandoffTimer(); return }
        guard handoffTimer == nil else { return } // A→B→C shares one deadline for the frozen A
        let limit = maximumHandoffNanoseconds
        handoffTimer = Task { @MainActor [weak self, weak surface] in
            do { try await Task.sleep(nanoseconds: limit) } catch { return }
            guard let self, let surface, self.viewport === surface, let request = self.expected,
                  surface.isHoldingPrevious else { return }
            self.handoffTimer = nil
            self.slowRequest = request // reveal this occasion's own artwork; its media may still finish
            if !self.overlayDriven { surface.dropVisibleFrame() } // hosted: uncover fallback with the next render
        }
    }
    func failed(_ request: CalendarMovieRequest?) -> Bool {
        request != nil && frame.request == request && frame.unavailable
    }
    func showsFallback(_ request: CalendarMovieRequest?) -> Bool {
        failed(request) || (request != nil && request == slowRequest)
    }
    private func draw(_ next: Frame) {
        guard let viewport, let expected, next.request == expected else { return }
        if next.unavailable {
            cancelHandoffTimer()
            if overlayDriven { viewport.cancelCandidate() } else { viewport.clear() }
        } else if next.still != nil || next.player != nil {
            viewport.show(player: next.player, still: next.still, lease: lease)
        }
        // Pending is deliberately NOT a command to clear an already-presented frame.
    }
    private func publish(_ next: Frame) {
        draw(next)
        frame = next
    }
    private var lease: CalendarMovieFolder.Lease?
    private var token = UUID()
    private var endObserver: NSObjectProtocol?
    private var failedObserver: NSObjectProtocol?
    private var statusObserver: NSKeyValueObservation?
    private var generator: AVAssetImageGenerator?
    private var posterTask: Task<Void, Never>?
    private var rescueTask: Task<Void, Never>?
    private var imageForCurrentRequest: (@Sendable () async -> CGImage?)?

    private func releaseObservers() {
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        if let failedObserver { NotificationCenter.default.removeObserver(failedObserver) }
        endObserver = nil; failedObserver = nil
        statusObserver?.invalidate(); statusObserver = nil
    }

    private func reset(to next: Frame) {
        token = UUID()
        let oldPlayer = player
        publish(next)
        posterTask?.cancel(); posterTask = nil
        rescueTask?.cancel(); rescueTask = nil; imageForCurrentRequest = nil
        generator?.cancelAllCGImageGeneration(); generator = nil
        releaseObservers()
        // A displayed layer owns its paused player + security-scoped lease until an atomic swap.
        oldPlayer?.pause()
        if let oldPlayer, viewport?.visiblePlayer !== oldPlayer { oldPlayer.replaceCurrentItem(with: nil) }
        lease = nil
    }

    func stop() {
        sourceTask?.cancel(); sourceTask = nil
        cancelHandoffTimer()
        expected = nil
        viewport?.expect(nil); viewport?.clear()
        if frame.request != nil { reset(to: Frame()) }
        if slowRequest != nil { slowRequest = nil }
    }
    func start(_ clip: CalendarLocalClip, bookmark: Data, reduceMotion: Bool, bundledRoot: URL? = nil) async {
        await start(CalendarMovieRequest(id: UUID(), clip: clip, bookmark: bookmark, reduceMotion: reduceMotion),
                    bundledRoot: bundledRoot)
    }
    typealias SourceLoader = @Sendable (CalendarMovieRequest, URL?) async -> CalendarMovieFolder.Lease?
    typealias ImageLoader = @Sendable (CalendarMovieRequest, URL?) async -> CGImage?
    func start(_ request: CalendarMovieRequest, bundledRoot: URL? = nil,
               loadImage: @escaping ImageLoader = { request, root in
                   await CalendarResourceImages.load(request, root)
               },
               loadSource: SourceLoader = { request, root in
                   await CalendarMovieSources.load(request, root: root)
               }) async {
        guard !Task.isCancelled, viewport == nil || expected == request else { return }
        if slowRequest != nil, slowRequest != request { slowRequest = nil }
        reset(to: Frame(request: request))
        let run = token
        imageForCurrentRequest = { await loadImage(request, bundledRoot) }
        if request.reduceMotion {
            let image = await loadImage(request, bundledRoot)
            guard !Task.isCancelled, run == token else { return }
            if let image { hold(image, for: request); return }
        }
        let source = await loadSource(request, bundledRoot)
        guard !Task.isCancelled, run == token else { return }
        guard let source else { await movieUnavailable(request, run: run); return }
        lease = source
        // Forbid *all* externally referenced media, including a local file referring to a server.
        let asset = source.asset()
        do {
            guard let track = try await asset.loadTracks(withMediaType: .video).first else {
                await movieUnavailable(request, run: run); return
            }
            let timeRange = try await track.load(.timeRange)
            let segments = (try? await track.load(.segments)) ?? []
            try Task.checkCancellation()
            guard run == token else { return }
            // A track can begin/end with empty edits. Use the visible window on the movie
            // timeline (which AVPlayer and the image generator use), not the media clock.
            let first = segments.first { !$0.isEmpty }, final = segments.last { !$0.isEmpty }
            let finalMapping = final?.timeMapping
            let start = first?.timeMapping.target.start ?? timeRange.start
            let end = CMTimeRangeGetEnd(finalMapping?.target ?? timeRange)
            let duration = CMTimeSubtract(end, start)
            guard segments.isEmpty || first != nil, start.isNumeric, end.isNumeric, duration.isNumeric,
                  start.seconds >= 0, duration.seconds > 0, duration.seconds <= 10.05 else {
                await movieUnavailable(request, run: run); return
            }
            let last = CMTimeMaximum(start, CMTimeSubtract(end, CMTime(value: 1, timescale: max(600, end.timescale))))
            if request.reduceMotion {
                await showStill(asset: asset, final: finalMapping, last: last, run: run)
                return // Never construct or start a player in Reduce Motion.
            }
            let item = AVPlayerItem(asset: asset)
            // A short visual track can have a much longer silent/audio tail. Stop at the picture end.
            item.forwardPlaybackEndTime = end
            let p = AVPlayer(playerItem: item)
            p.isMuted = true; p.volume = 0; p.actionAtItemEnd = .pause
            endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.token == run else { return }
                    self.posterTask = Task { [weak self] in
                        await self?.showStill(asset: asset, final: finalMapping, last: last, run: run)
                    }
                }
            }
            failedObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    await self?.movieUnavailable(request, run: run)
                }
            }
            statusObserver = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
                guard item.status == .failed else { return }
                Task { @MainActor [weak self] in
                    await self?.movieUnavailable(request, run: run)
                }
            }
            publish(Frame(request: request, player: p))
            if start > .zero {
                let ready = await p.seek(to: start, toleranceBefore: .zero, toleranceAfter: .zero)
                guard !Task.isCancelled, run == token else { return }
                guard ready else { await movieUnavailable(request, run: run); return }
            }
            p.play()
        } catch {
            await movieUnavailable(request, run: run)
        }
    }

    /// A missing/invalid movie, including a decoder that fails later, gets one image fallback.
    /// In reduced-motion mode the image was already tried before the movie; never start a player.
    private func movieUnavailable(_ request: CalendarMovieRequest, run: UUID) async {
        guard !Task.isCancelled, token == run, frame.request == request else { return }
        guard !request.reduceMotion, let readImage = imageForCurrentRequest else {
            reset(to: Frame(request: request, unavailable: true)); return
        }
        viewport?.cancelCandidate()
        viewport?.visiblePlayer?.pause()
        reset(to: Frame(request: request)) // invalidate all callbacks from the failed decoder, keep visible front
        let rescue = token
        let task = Task { @MainActor [weak self] in
            guard !Task.isCancelled else { return }
            let image = await readImage()
            guard let self, !Task.isCancelled, self.token == rescue else { return }
            if let image { self.hold(image, for: request) }
            else { self.reset(to: Frame(request: request, unavailable: true)) }
        }
        rescueTask = task
        await task.value
    }

    private func hold(_ image: CGImage, for request: CalendarMovieRequest) {
        let oldPlayer = player
        publish(Frame(request: request, still: image))
        releaseObservers()
        oldPlayer?.pause(); oldPlayer?.replaceCurrentItem(with: nil)
        generator = nil; lease = nil; posterTask = nil; rescueTask = nil; imageForCurrentRequest = nil
    }

    private func showStill(asset: AVURLAsset, final: CMTimeMapping?,
                           last: CMTime, run: UUID) async {
        guard token == run, let request = frame.request else { return }
        let imageGen = AVAssetImageGenerator(asset: asset)
        imageGen.appliesPreferredTrackTransform = true
        imageGen.maximumSize = CGSize(width: 1280, height: 960)
        imageGen.requestedTimeToleranceBefore = .zero
        imageGen.requestedTimeToleranceAfter = .zero
        generator = imageGen
        do {
            let saved: CGImage
            do {
                // Ask for the instant inside the last sample, on the asset timeline. AVFoundation
                // then chooses the displayed sample, including B-frames and nonzero edit offsets.
                saved = try await imageGen.image(at: last).image
            } catch {
                guard !Task.isCancelled, run == token else { return }
                // Some decoders require an exact sample timestamp. A sample cursor uses the
                // media clock; explicitly map both directions instead of reusing that timestamp.
                guard let final, final.source.start.isNumeric, final.source.duration.seconds > 0,
                      final.target.duration.seconds > 0,
                      let track = try await asset.loadTracks(withMediaType: .video).first else { throw error }
                guard !Task.isCancelled, run == token else { return }
                let mediaTime = CMTimeMapTimeFromRangeToRange(last, fromRange: final.target, toRange: final.source)
                let stamp = await Task.detached(priority: .userInitiated) {
                    track.makeSampleCursor(presentationTimeStamp: mediaTime)?.presentationTimeStamp
                }.value
                guard !Task.isCancelled, run == token else { return }
                guard let stamp, stamp.isNumeric else { throw error }
                let time = CMTimeMapTimeFromRangeToRange(stamp, fromRange: final.source, toRange: final.target)
                guard time.isNumeric, time >= final.target.start, time <= last, time != last else { throw error }
                saved = try await imageGen.image(at: time).image
            }
            guard !Task.isCancelled, run == token else { return }
            // Set the poster before releasing the player; an EOF black frame never becomes the held state.
            hold(saved, for: request)
        } catch {
            await movieUnavailable(request, run: run)
        }
    }
}

/// Applies to plates behind text, never to the movie, the text, or the detail pane.
enum CalendarMovieBackdrop {
    static let storageKey = "calendar.localMovieDatePlatePercent.v1"
    static let defaultPercent = 40
    static func bounded(_ n: Int) -> Int { min(100, max(0, n)) }
    static func read(_ defaults: UserDefaults) -> Int {
        guard let value = defaults.object(forKey: storageKey) as? NSNumber else { return defaultPercent }
        return bounded(value.intValue)
    }
    @discardableResult static func write(_ n: Int, to defaults: UserDefaults) -> Int {
        let value = bounded(n)
        defaults.set(value, forKey: storageKey)
        return value
    }
    // No request means a normal/native scene. A confirmed failure uses its declared native
    // illustration. Neither loading, first frame nor EOF can change the selected video's chrome.
    static func opacity(_ n: Int, for request: CalendarMovieRequest?, failure: CalendarMovieRequest?) -> Double? {
        guard let request, request != failure else { return nil }
        return Double(bounded(n)) / 100
    }
}

/// Only definitive unavailability flows back to the card; decoder milestones never do.
struct CalendarMovieFailureKey: PreferenceKey {
    static let defaultValue: CalendarMovieRequest? = nil
    static func reduce(value: inout CalendarMovieRequest?, nextValue: () -> CalendarMovieRequest?) {
        if let failure = nextValue() { value = failure }
    }
}

private struct CalendarMoviePlateKey: EnvironmentKey { static let defaultValue: Double? = nil }
extension EnvironmentValues {
    var calendarMoviePlateOpacity: Double? {
        get { self[CalendarMoviePlateKey.self] }
        set { self[CalendarMoviePlateKey.self] = newValue }
    }
}

/// Front/back compositor. A visible still or paused decoder is retained during video-to-video
/// changes. A new decoder never displaces it until the new AVPlayerLayer has a displayable frame.
final class CalendarMovieViewport: NSView {
    private struct Buffer {
        let surface: AVPlayerLayer
        let player: AVPlayer
        let lease: CalendarMovieFolder.Lease? // keep external local files in scope for as long as displayed
    }
    let stillLayer = CALayer()
    private let idleLayer = AVPlayerLayer() // geometry when neither slot owns a player; never attached
    private var front: Buffer?
    private var back: Buffer?
    private var observation: NSKeyValueObservation?
    private var lastStill: CGImage?
    private var target: CalendarMovieRequest?
    private(set) var displayedRequest: CalendarMovieRequest?
    var didPresent: ((CalendarMovieRequest?) -> Void)?
    var videoLayer: AVPlayerLayer { back?.surface ?? front?.surface ?? idleLayer }
    var visiblePlayer: AVPlayer? { front?.player }
    var isHoldingPrevious: Bool { target != nil && displayedRequest != nil && target != displayedRequest }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        layer?.isOpaque = false
        idleLayer.videoGravity = .resizeAspectFill
        idleLayer.opacity = 0
        stillLayer.contentsGravity = .resizeAspectFill
        stillLayer.isHidden = true
        layer?.addSublayer(stillLayer)
        fitLayers()
    }
    required init?(coder: NSCoder) { return nil }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func setFrameSize(_ newSize: NSSize) { super.setFrameSize(newSize); fitLayers() }
    override func layout() { super.layout(); fitLayers() }

    private func atomic(_ update: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        update()
        CATransaction.commit()
    }
    private func fitLayers() {
        atomic { idleLayer.frame = bounds; front?.surface.frame = bounds; back?.surface.frame = bounds; stillLayer.frame = bounds }
    }
    private func dispose(_ slot: Buffer?) {
        guard let slot else { return }
        slot.surface.opacity = 0
        slot.surface.removeFromSuperlayer()
        slot.surface.player = nil
        slot.player.pause()
        if slot.player.currentItem != nil { slot.player.replaceCurrentItem(with: nil) }
    }
    private func discardBack() {
        observation?.invalidate(); observation = nil
        dispose(back); back = nil
    }
    private func discardFront() {
        dispose(front); front = nil
        lastStill = nil; stillLayer.contents = nil; stillLayer.isHidden = true
        displayedRequest = nil
    }
    func cancelCandidate() { atomic { discardBack() } }
    func dropVisibleFrame() { atomic { discardFront() } }
    func clear() { atomic { discardBack(); discardFront() } }
    func expect(_ request: CalendarMovieRequest?) {
        guard target != request else { return }
        target = request
        atomic {
            discardBack() // never carry forward an uncommitted intermediate candidate
            if request == nil { discardFront() }
            else { front?.player.pause() }
        }
    }

    func show(player: AVPlayer?, still: CGImage?, lease: CalendarMovieFolder.Lease? = nil) {
        if let still {
            guard lastStill !== still || displayedRequest != target else { return }
            atomic {
                stillLayer.contents = still; stillLayer.isHidden = false; lastStill = still
                discardBack()
                dispose(front); front = nil
                displayedRequest = target
            }
            didPresent?(target)
            return
        }
        guard let player else { clear(); return }
        guard front?.player !== player && back?.player !== player else { return }
        let request = target
        atomic {
            discardBack()
            let next = AVPlayerLayer(player: player)
            next.videoGravity = .resizeAspectFill
            next.opacity = 0; next.frame = bounds
            layer?.insertSublayer(next, below: stillLayer)
            back = Buffer(surface: next, player: player, lease: lease)
            observation = next.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak self, weak next] _, _ in
                Task { @MainActor [weak self, weak next] in
                    guard let self, let next, let slot = self.back, slot.surface === next,
                          self.target == request, next.isReadyForDisplay else { return }
                    self.atomic {
                        next.opacity = 1
                        self.discardFront()
                        self.front = slot; self.back = nil
                        self.displayedRequest = request
                        self.observation?.invalidate(); self.observation = nil
                    }
                    self.didPresent?(request)
                }
            }
        }
    }
}

private struct CalendarMovieLayer: NSViewRepresentable {
    let session: CalendarMovieSession
    let request: CalendarMovieRequest?
    let showingFallback: Bool
    final class Coordinator {
        let session: CalendarMovieSession
        init(_ session: CalendarMovieSession) { self.session = session }
    }
    func makeCoordinator() -> Coordinator { Coordinator(session) }
    func makeNSView(context: Context) -> CalendarMovieViewport { CalendarMovieViewport(frame: .zero) }
    func updateNSView(_ view: CalendarMovieViewport, context: Context) {
        session.activate(view, for: request, showingFallback: showingFallback)
    }
    static func dismantleNSView(_ view: CalendarMovieViewport, coordinator: Coordinator) {
        coordinator.session.disconnect(view)
    }
}

/// One host for the theme, including ordinary dates. A definite failure (or a bounded slow
/// handoff) shows the selected occasion's authored fallback, not another date's illustration.
struct CalendarLocalMovieView<Fallback: View>: View {
    let request: CalendarMovieRequest?
    @ViewBuilder let fallback: () -> Fallback
    @StateObject private var session = CalendarMovieSession()

    var body: some View {
        GeometryReader { pane in
            ZStack {
                if session.showsFallback(request) { fallback() }
                CalendarMovieLayer(session: session, request: request, showingFallback: session.showsFallback(request))
                    .frame(width: pane.size.width, height: pane.size.height)
            }
        }
        .clipped()
        .allowsHitTesting(false).accessibilityHidden(true)
        .preference(key: CalendarMovieFailureKey.self, value: session.failed(request) ? request : nil)
        .onDisappear { session.stop() }
    }
}
