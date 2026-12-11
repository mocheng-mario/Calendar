import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct CalendarThemeEditor: View {
    @ObservedObject var settings: CalendarSettings
    @ObservedObject var model: CalendarModel
    @ObservedObject var playback: CalendarScenePlayback
    let isSelected: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var presets: [Preset] = []
    @State private var selection: Selection = .system
    @State private var source = ""
    @State private var drafts: [Selection: String] = [:]
    @State private var importedScript: CalendarThemeScript?
    @State private var removal: CalendarThemeScript?
    @State private var didLoad = false
    @State private var isEditing = false
    @State private var includeHiddenThemes = false
    @State private var previewTheme: CalendarCustomTheme?
    @State private var isDark = false
    @State private var previewMode: PreviewMode = .month
    @State private var previewID = "festival.springFestival"
    @State private var showingPreviewPicker = false
    @State private var error: String?
    @State private var status: String?
    @State private var showingThemeImporter = false
    @State private var importingThemeFolder = false
    @State private var importingMovieFolder = false
    @State private var movieFolderRequest: UUID?
    @State private var movieFailure: CalendarMovieRequest?
    @AppStorage(CalendarMovieFolder.bookmarkKey) private var movieFolderBookmark = Data()
    @State private var legacyExport: CalendarThemeScript?
    @State private var showingLegacyExporter = false

    private struct Preset: Identifiable {
        let id: URL
        var script: CalendarThemeScript
        var bundledTheme: CalendarBundledTheme? = nil
        var originalSource: String? = nil
    }

    private enum Selection: Hashable {
        case system, preset(URL), saved(UUID), imported
    }

    private enum PreviewMode: String, CaseIterable, Identifiable {
        case month = "整月效果"
        case cell = "日期格"
        var id: Self { self }
    }

    private struct PreviewRequest: Equatable {
        let selection: Selection
        let itemID: String
        let scene: CalendarThemeScene
        let reduceMotion: Bool
    }

    private enum PreviewCategory: String, CaseIterable {
        case date = "日期"
        case festival = "节日"
        case solarTerm = "节气"
        case schedule = "日程"
    }

    private struct PreviewItem: Identifiable {
        let id: String
        let name: String
        let category: PreviewCategory
        let cell: CalendarThemeRules.CellStyle?
        var scene: CalendarThemeScene? = nil
        var badge: CalendarThemeRules.BadgeStyle? = nil
        var dotColor: String? = nil
        var row: CalendarThemeRules.ScheduleRule.RowStyle? = nil
    }

    private var selectedScript: CalendarThemeScript? {
        switch selection {
        case .system: return nil
        case .preset(let id): return presets.first { $0.id == id }?.script
        case .saved(let id): return settings.themeScripts.first { $0.id == id }
        case .imported: return importedScript
        }
    }
    private var hasEdits: Bool { selectedScript.map { $0.source != source } ?? false }
    private var isApplied: Bool {
        isApplied(selection, source: source)
    }
    private func isApplied(_ choice: Selection, source: String) -> Bool {
        if choice == .system { return settings.customTheme == nil }
        guard settings.customTheme?.source == source else { return false }
        if let file = settings.appliedThemeFile { return choice == .preset(file) }
        if let id = settings.appliedThemeScriptID { return choice == .saved(id) }
        if case .preset(let id) = choice {
            return presets.first { $0.id == id }?.bundledTheme != nil
        }
        return true
    }
    private var savedScripts: [CalendarThemeScript] {
        settings.themeScripts.filter { script in
            (includeHiddenThemes && !script.showInApp) || selection == .saved(script.id) ||
                !presets.contains { $0.bundledTheme != nil && $0.script.source == script.source }
        }
    }
    private var draftSource: Binding<String> {
        Binding(get: { source }, set: {
            source = $0
            error = nil
            status = nil
        })
    }

    private var availableItems: [PreviewItem] {
        let theme = previewTheme?.source == source ? previewTheme : nil
        let rules = theme?.rules(isDark: isDark)
        let items = previewItems(for: rules)
        guard theme?.appearance != nil || rules?.speedLines != nil else { return items }
        let date = PreviewItem(id: "date.ordinary", name: "普通日期", category: .date, cell: nil)
        return [date] + items.filter { $0.scene != nil || $0.cell != nil || $0.category == .schedule }
    }

    private var previewRequest: PreviewRequest? {
        guard isSelected, playback.isVisible, !isEditing, previewMode == .month else { return nil }
        let items = availableItems
        guard let item = items.first(where: { $0.id == previewID }) ?? items.first,
              let scene = item.scene else { return nil }
        return PreviewRequest(selection: selection, itemID: item.id, scene: scene, reduceMotion: reduceMotion)
    }

    init(settings: CalendarSettings, model: CalendarModel, playback: CalendarScenePlayback, isSelected: Bool) {
        self.settings = settings
        self.model = model
        self.playback = playback
        self.isSelected = isSelected
    }

    var body: some View {
        let request = previewRequest
        return HStack(alignment: .top, spacing: 18) {
            sidebar
                .frame(width: 176)
            Divider()
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(selectedScript?.name ?? "系统样式")
                            .font(.title2.weight(.semibold)).lineLimit(1)
                            .help(selectedScript?.name ?? "系统样式")
                        if previewTheme?.source == source, previewTheme?.rules(isDark: isDark).containsLocalMovies == true {
                            Text(movieFolderBookmark.isEmpty ? "内置素材：\(CalendarMovieFolder.bundledDisplayName)" : "素材：自定义文件夹")
                                .font(.caption).foregroundStyle(.secondary)
                                .help("在左下角的文件夹菜单中选择素材目录。示例：festivals/springFestival.mp4、.png 或 .jpg。")
                        }
                    }
                    Spacer()
                    if let script = selectedScript {
                        if selection != .imported {
                            Toggle("在 App 中显示", isOn: Binding(get: { script.showInApp }, set: { value in
                                changeVisibility(value)
                            }))
                            .toggleStyle(.switch).controlSize(.small)
                            .disabled(hasEdits)
                            .help(hasEdits ? "请先保存 JSON 修改。" : "隐藏后不再列入可用主题，可在“管理隐藏主题”中恢复。")
                        }
                        Button(isEditing ? "返回预览" : "编辑 JSON") {
                            isEditing.toggle()
                            if !isEditing { prepare(apply: false) }
                        }
                    }
                }

                if isEditing {
                    scriptPanel
                } else {
                    preview
                }

                HStack(spacing: 10) {
                    if let error {
                        ScrollView {
                            Text(error).foregroundStyle(.red).textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 44)
                    } else if let status {
                        Text(status)
                    } else if hasEdits {
                        Text("主题有未应用的修改")
                    } else if selectedScript?.showInApp == false {
                        Text("已隐藏 · 开启显示后才可应用")
                    } else if isApplied {
                        Label("使用中", systemImage: "checkmark.circle")
                    } else {
                        Text("预览中 · 应用后才会切换主题")
                    }
                    Spacer(minLength: 8)
                    Button(hasEdits && previewTheme?.showInApp == false ? "保存隐藏主题" : "应用主题") { applySelection() }
                        .buttonStyle(.borderedProminent)
                        .disabled(isApplied || (!hasEdits && selectedScript?.showInApp == false))
                }
                .font(.callout)
                .foregroundStyle(.secondary)
            }
        }
        .onAppear {
            if !didLoad {
                loadThemes()
            } else if selection != .system, !isEditing, previewTheme?.source != source, error == nil {
                prepare(apply: false)
            }
        }
        .task(id: request) {
            guard !Task.isCancelled, request == previewRequest else { return }
            if let request {
                playback.play(request.scene, reduceMotion: request.reduceMotion)
            } else {
                playback.release(.previewChanged)
            }
        }
        .onDisappear { movieFolderRequest = nil; playback.release(.tabChanged) }
        .fileImporter(isPresented: $showingThemeImporter,
                      allowedContentTypes: (importingThemeFolder || importingMovieFolder) ? [.folder] : [.json]) { result in
            if importingMovieFolder {
                importingMovieFolder = false
                selectMovieFolder(result)
            } else if importingThemeFolder {
                selectThemeFolder(result)
            } else {
                importTheme(result)
            }
        }
        .fileExporter(isPresented: $showingLegacyExporter,
                      document: legacyExport.map { LegacyThemeExport(source: $0.source) },
                      contentType: .javaScript, defaultFilename: legacyExport?.name) { result in
            legacyExport = nil
            if case .failure(let failure) = result { error = failure.localizedDescription }
        }
        .alert("移除主题？", isPresented: Binding(
            get: { removal != nil },
            set: { if !$0 { removal = nil } }
        ), presenting: removal) { script in
            Button("取消", role: .cancel) {}
            Button("移除", role: .destructive) { removeScript(script) }
        } message: { script in
            Text("从主题列表移除「\(script.name)」。")
        }
        .padding(16)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("主题").font(.headline)
                Spacer()
                Button {
                    includeHiddenThemes.toggle()
                    if !includeHiddenThemes, selectedScript?.showInApp == false { choose(.system) }
                } label: {
                    Image(systemName: includeHiddenThemes ? "eye.slash.fill" : "eye.slash")
                }
                .buttonStyle(.plain)
                .help(includeHiddenThemes ? "仅显示可用主题" : "管理隐藏主题")
                .accessibilityLabel(includeHiddenThemes ? "仅显示可用主题" : "管理隐藏主题")
                .accessibilityAddTraits(includeHiddenThemes ? .isSelected : [])
                Button {
                    refreshThemes(from: settings.themeFolder)
                } label: {
                    Label("刷新主题", systemImage: "arrow.clockwise")
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    themeRow("系统样式", symbol: "calendar", choice: .system, applied: settings.customTheme == nil)
                    ForEach(presets.filter { includeHiddenThemes || $0.script.showInApp }) { preset in
                        themeRow(preset.script.name, symbol: preset.bundledTheme == nil ? "doc" : "sparkles",
                                 choice: .preset(preset.id), applied: isApplied(.preset(preset.id), source: preset.script.source),
                                 hidden: !preset.script.showInApp, file: preset.bundledTheme == nil ? preset.id : nil)
                    }
                    ForEach(savedScripts.filter { includeHiddenThemes || $0.showInApp }) { script in
                        let applied = isApplied(.saved(script.id), source: script.source)
                        themeRow(script.name, symbol: "doc", choice: .saved(script.id), applied: applied, hidden: !script.showInApp)
                            .contextMenu {
                                Button("移除主题…", role: .destructive) { removal = script }
                                    .disabled(applied)
                            }
                    }
                    if let importedScript {
                        themeRow(importedScript.name, symbol: "doc", choice: .imported, applied: false)
                    }
                }
            }
            HStack {
                Button {
                    importingMovieFolder = false
                    importingThemeFolder = false
                    showingThemeImporter = true
                } label: {
                    Label("导入主题…", systemImage: "square.and.arrow.down")
                }
                Spacer()
                Menu {
                    Button("打开主题文件夹", action: openThemeFolder)
                    Button("选择主题文件夹…") {
                        importingMovieFolder = false
                        importingThemeFolder = true
                        showingThemeImporter = true
                    }
                    if settings.themeFolder != nil {
                        Button("使用默认主题文件夹") {
                            refreshThemes(from: nil, updatingFolder: true)
                        }
                    }
                    Divider()
                    Button("选择本地素材文件夹…") {
                        importingMovieFolder = true
                        importingThemeFolder = false
                        showingThemeImporter = true
                    }
                    if !movieFolderBookmark.isEmpty {
                        Button("恢复内置素材「\(CalendarMovieFolder.bundledDisplayName)」") {
                            movieFolderRequest = nil
                            movieFolderBookmark = Data()
                            error = nil; status = "已恢复内置素材「\(CalendarMovieFolder.bundledDisplayName)」。"
                        }
                    }
                    let legacy = settings.legacyThemeScripts()
                    if !legacy.isEmpty {
                        Menu("导出旧版主题…") {
                            ForEach(legacy) { script in
                                Button(script.name) {
                                    legacyExport = script
                                    showingLegacyExporter = true
                                }
                            }
                        }
                    }
                } label: {
                    Label("主题文件夹", systemImage: "folder")
                        .labelStyle(.iconOnly)
                }
                .fixedSize()
                .help((settings.themeFolder ?? settings.defaultThemeFolder)?.path ?? "主题文件夹")
            }
        }
    }

    private func themeRow(_ name: String, symbol: String, choice: Selection, applied: Bool,
                         hidden: Bool = false, file: URL? = nil) -> some View {
        let tip = file.map { name + "\n" + $0.path } ?? name
        return Button {
            choose(choice)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: symbol).frame(width: 16)
                Text(name).lineLimit(1).help(name)
                Spacer(minLength: 3)
                if hidden {
                    Image(systemName: "eye.slash").foregroundStyle(.secondary).accessibilityLabel("已隐藏")
                }
                if applied {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.accentColor)
                        .accessibilityLabel("使用中")
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .background(selection == choice ? Color.accentColor.opacity(0.15) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(tip)
        .overlay { FullThemeNameTooltip(text: tip).accessibilityHidden(true) }
        .accessibilityLabel(Text(name))
        .accessibilityAddTraits(selection == choice ? .isSelected : [])
    }

    private var scriptPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("JSON").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Menu("规则参考") {
                    referenceMenu("节日 ID", entries: CalendarThemeRules.festivalNames)
                    referenceMenu("节气 ID", entries: CalendarThemeRules.solarTermNames)
                    scheduleMenu("插入日程规则", action: insertScheduleRule)
                    scheduleMenu("复制日程匹配条件") { schedule in
                        copy("\"match\": { \"id\": \"\(schedule.id.uuidString)\" }")
                    }
                }
            }
            ThemeScriptEditor(source: draftSource)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .border(Color.secondary.opacity(0.25))
        }
    }

    private var preview: some View {
        let items = availableItems
        let item = items.first { $0.id == previewID } ?? items.first
        let theme = previewTheme?.source == source ? previewTheme : nil
        let palette = CalendarPalette(isDark: isDark, theme: settings.theme, typography: theme?.typography ?? .system,
                                      appearance: theme?.appearance, speedLines: theme?.rules(isDark: isDark).speedLines)
        let canPreviewMonth = item?.scene != nil || palette.appearance != nil || palette.speedLines != nil
        let showMonth = canPreviewMonth && previewMode == .month
        let previewHeight: CGFloat = showMonth && palette.isAstronomy ? 312 : (showMonth && palette.isLacquer ? 285 : 190)

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                if let item {
                    previewPicker(items: items, selected: item)
                }
                Spacer(minLength: 6)
                Picker("预览范围", selection: Binding<PreviewMode>(
                    get: { showMonth ? .month : .cell },
                    set: { previewMode = $0 }
                )) {
                    ForEach(PreviewMode.allCases) { mode in Text(mode.rawValue).tag(mode) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 143)
                .disabled(!canPreviewMonth)
                Picker("预览外观", selection: $isDark) {
                    Text("浅色").tag(false)
                    Text("深色").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 104)
            }

            GeometryReader { geometry in
                previewStage(item, palette: palette, showMonth: showMonth, size: geometry.size)
            }
            .frame(minHeight: previewHeight)
        }
    }

    private func previewPicker(items: [PreviewItem], selected: PreviewItem) -> some View {
        Button {
            showingPreviewPicker = true
        } label: {
            HStack(spacing: 6) {
                Text(selected.category.rawValue).foregroundStyle(.secondary)
                Text(selected.name).lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: 152)
        }
        .help(selected.name)
        .accessibilityLabel("预览对象")
        .accessibilityValue("\(selected.category.rawValue) · \(selected.name)")
        .popover(isPresented: $showingPreviewPicker) {
            PreviewPicker(items: items, selected: selected) { item in
                let current = previewRequest
                previewID = item.id
                showingPreviewPicker = false
                if let current, current.itemID == item.id {
                    playback.play(current.scene, reduceMotion: current.reduceMotion)
                }
            }
        }
    }

    private struct PreviewPicker: View {
        let items: [PreviewItem]
        let selected: PreviewItem
        let onSelect: (PreviewItem) -> Void
        @State private var category: PreviewCategory
        @State private var search = ""
        @FocusState private var searchFocused: Bool

        init(items: [PreviewItem], selected: PreviewItem, onSelect: @escaping (PreviewItem) -> Void) {
            self.items = items
            self.selected = selected
            self.onSelect = onSelect
            _category = State(initialValue: selected.category)
        }

        var body: some View {
            let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
            let matches = items.filter { item in
                query.isEmpty ? item.category == category : item.name.localizedStandardContains(query)
            }
            let categories = PreviewCategory.allCases.filter { category in items.contains { $0.category == category } }

            VStack(spacing: 9) {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    TextField("搜索预览对象", text: $search)
                        .textFieldStyle(.plain)
                        .focused($searchFocused)
                        .onSubmit {
                            if matches.count == 1, let item = matches.first { onSelect(item) }
                        }
                    if !search.isEmpty {
                        Button {
                            search = ""
                            searchFocused = true
                        } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("清除搜索")
                    }
                }
                .padding(7)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                .overlay {
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color(nsColor: .separatorColor))
                        .allowsHitTesting(false)
                }

                if query.isEmpty, categories.count > 1 {
                    Picker("预览分类", selection: $category) {
                        ForEach(categories, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(matches) { item in
                            resultRow(item, showCategory: !query.isEmpty)
                        }
                    }
                    .padding(.trailing, 9)
                }
                .id(query.isEmpty ? category.rawValue : "")
                .frame(height: 214)
                .overlay {
                    if matches.isEmpty {
                        Text("没有匹配的预览对象").font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(10)
            .frame(width: 252)
            .background(Color(nsColor: NSColor.windowBackgroundColor.withAlphaComponent(1)))
            .onAppear { searchFocused = true }
        }

        private func resultRow(_ item: PreviewItem, showCategory: Bool) -> some View {
            let isSelected = item.id == selected.id
            return Button {
                onSelect(item)
            } label: {
                HStack(spacing: 7) {
                    Text(item.name).lineLimit(1)
                    Spacer()
                    if showCategory {
                        Text(item.category.rawValue)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 5)
                .background(isSelected ? Color.accentColor.opacity(0.13) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 5))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(item.name)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
    }

    private func previewStage(_ item: PreviewItem?, palette: CalendarPalette, showMonth: Bool, size: CGSize) -> some View {
        let cellSize = CGSize(width: 111, height: 64)
        let cell = CGRect(x: (size.width - cellSize.width) / 2, y: (size.height - cellSize.height) / 2,
                          width: cellSize.width, height: cellSize.height)
        let presentation = showMonth && playback.presentation?.scene == item?.scene ? playback.presentation : nil
        let containsLocalMovies = previewTheme?.source == source && previewTheme?.rules(isDark: palette.isDark).containsLocalMovies == true
        let request = presentation?.movieRequest(bookmark: movieFolderBookmark, reduceMotion: reduceMotion)
        let movieOpacity = CalendarMovieBackdrop.opacity(settings.movieBackdropPercent, for: request, failure: movieFailure)
        let shape = RoundedRectangle(cornerRadius: 11)
        return ZStack(alignment: .topLeading) {
            palette.surface
            if !showMonth {
                RoundedRectangle(cornerRadius: 7)
                    .fill(Color(themeHex: item?.cell?.background) ?? palette.background)
                    .frame(width: cell.width, height: cell.height)
                    .position(x: cell.midX, y: cell.midY)
            }
            if showMonth {
                CalendarMonthStage(presentation: presentation, containsLocalMovies: containsLocalMovies, request: request)
                if let lines = palette.speedLines { CalendarRedlineBackdrop(lines: lines) }
                sampleMonth(item, palette: palette, presentation: presentation, movieOpacity: movieOpacity)
            } else {
                previewCell(item, palette: palette)
                    .frame(width: cell.width, height: cell.height)
                    .position(x: cell.midX, y: cell.midY)
                previewDetails(item, palette: palette)
                    .frame(maxWidth: .infinity)
                    .padding(.top, cell.maxY + 14)
            }
        }
        .clipShape(shape)
        .overlay {
            if showMonth, palette.isLacquer {
                CalendarLacquerDecoration(placement: .border, month: 2, presentation: presentation)
            } else {
                shape.strokeBorder(palette.divider.opacity(0.8)).allowsHitTesting(false)
            }
        }
        .environment(\.calendarMoviePlateOpacity, movieOpacity)
        .onPreferenceChange(CalendarMovieFailureKey.self) { if movieFailure != $0 { movieFailure = $0 } }
        .environment(\.colorScheme, palette.isDark ? .dark : .light)
    }

    private func sampleMonth(_ item: PreviewItem?, palette: CalendarPalette,
                             presentation: CalendarScenePlayback.Presentation?, movieOpacity: Double?) -> some View {
        let firstWeekday = settings.firstWeekday - 1
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
        let scenePalette = presentation?.scene.palette
        let selectedDateBackground = Color(themeHex: scenePalette?.selectedDateBackground)
        let titleGlow = presentation?.hasCue(.monthTitle, effect: .glow) == true
        let buttonGlow = presentation?.hasCue(.buttons, effect: .glow) == true
        let sampleDate = palette.isAstronomy ? astronomyPreviewDate(for: item?.scene?.astronomyEvent) : nil
        let sampleDays = sampleDate.map { CalendarDay.month(containing: $0, startingOn: settings.firstWeekday) } ?? []
        let month = sampleDate.map { CalendarDates.gregorian.component(.month, from: $0) } ?? 2
        let friezeSpace = palette.isLacquer ? CalendarLacquerDecoration.friezeHeight + 8 : 0
        let gridPadding = palette.isLacquer ? CalendarLacquerDecoration.gridInset - 10 : 0
        return GeometryReader { geometry in
            let rowHeight = sampleDate == nil
                ? max(18, (geometry.size.height - 90 - friezeSpace) / 5)
                : max(24, (geometry.size.height - 144) / 6)
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    previewArrow("chevron.left", scenePalette: scenePalette, glow: buttonGlow)
                    Text(String(format: "%02d", month))
                        .font(.system(.headline, design: palette.typography.numberDesign).monospacedDigit())
                        .tracking(selectedDateBackground == nil ? 0 : 1)
                        .foregroundStyle(Color(themeHex: scenePalette?.monthTitle) ?? palette.primary)
                        .shadow(color: titleGlow ? (Color(themeHex: scenePalette?.accent) ?? .clear) : .clear, radius: 7)
                        .animation(.easeOut(duration: 0.16), value: titleGlow)
                        .calendarMovieHeading(scenePalette)
                    previewArrow("chevron.right", scenePalette: scenePalette, glow: buttonGlow)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 29)
                .background(movieOpacity == nil ? (Color(themeHex: scenePalette?.toolbarBackground) ?? palette.toolbar) : .clear,
                            in: RoundedRectangle(cornerRadius: 6))
                if let sampleDate {
                    CalendarAstronomyInstrument(lunarDate: LunarDate(date: sampleDate), presentation: presentation,
                                                height: CalendarAstronomyInstrument.compactHeight)
                }
                if palette.isLacquer {
                    CalendarLacquerDecoration(placement: .frieze, month: month, presentation: presentation)
                        .frame(height: CalendarLacquerDecoration.friezeHeight)
                }
                HStack(spacing: 4) {
                    ForEach(0..<7) { column in
                        let day = (column + firstWeekday) % 7
                        Text(CalendarDay.weekdayNames[day])
                            .font(palette.typography == .woodcut
                                  ? palette.typography.captionFont(size: 11, weight: .medium) : .caption.weight(.medium))
                            .foregroundStyle(Color(themeHex: scenePalette?.daySubtitle) ?? (day == 0 || day == 6 ? palette.weekend : palette.secondary))
                            .calendarSceneDateBackground(scenePalette)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, gridPadding)
                LazyVGrid(columns: columns, spacing: 3) {
                    ForEach(0..<(sampleDate == nil ? 31 : sampleDays.count), id: \.self) { index in
                        let sampleDay = sampleDate == nil ? nil : sampleDays[index]
                        let day = sampleDay?.day ?? index + 1
                        let selected = sampleDay.map { $0.date == sampleDate } ?? (day == 22)
                        let compact = (sampleDay != nil || palette.isLacquer) && rowHeight < 35
                        if selected {
                            previewCell(item, palette: palette, scenePalette: scenePalette,
                                        pulse: presentation?.hasCue(.selectedDate, effect: .pulse) == true,
                                        subtitleVisible: presentation?.selectedDateLabelVisible,
                                        day: day, lunarLabel: sampleDay?.lunarDate?.gridLabel,
                                        compact: compact)
                                .frame(maxWidth: .infinity)
                                .frame(height: rowHeight)
                                .background((selectedDateBackground ?? .clear).opacity(movieOpacity ?? 1), in: RoundedRectangle(cornerRadius: 7))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 7)
                                        .strokeBorder(Color(themeHex: scenePalette?.accent) ?? palette.selection,
                                                      lineWidth: selectedDateBackground == nil ? 1 : 1.4)
                                }
                        } else {
                            let weekday = (firstWeekday + index) % 7
                            let weekend = sampleDay?.isWeekend ?? (weekday == 0 || weekday == 6)
                            let themed = weekend ? scenePalette?.weekendNumber ?? scenePalette?.dayNumber : scenePalette?.dayNumber
                            VStack(spacing: 0) {
                                Text(day.formatted())
                                    .font(.system(size: compact ? 14 : 16, weight: palette.typography.numberWeight,
                                                  design: palette.typography.numberDesign).monospacedDigit())
                                    .foregroundStyle(Color(themeHex: themed) ?? (weekend ? palette.weekend : palette.primary))
                                    .calendarSceneDateBackground(scenePalette)
                                if let lunar = sampleDay?.lunarDate {
                                    Text(lunar.gridLabel)
                                        .font(.system(size: 9))
                                        .foregroundStyle(Color(themeHex: scenePalette?.daySubtitle) ?? palette.secondary)
                                }
                            }
                            .opacity(sampleDay?.isCurrentMonth == false ? 0.54 : 1)
                            .frame(maxWidth: .infinity)
                            .frame(height: rowHeight)
                        }
                    }
                }
                .padding(.horizontal, gridPadding)
            }
            .padding(10)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.map { "\($0.name)整月效果示例" } ?? "月历样式示例")
    }

    private func astronomyPreviewDate(for event: CalendarAstronomyEvent?) -> Date {
        let components: DateComponents
        switch event {
        case .midAutumn: components = DateComponents(year: 2026, month: 9, day: 25)
        case .winterSolstice: components = DateComponents(year: 2026, month: 12, day: 22)
        case nil: components = DateComponents(year: 2026, month: 9, day: 21)
        }
        return CalendarDates.gregorian.date(from: components) ?? model.selectedDate
    }

    private func previewArrow(_ symbol: String, scenePalette: CalendarThemeScene.Palette?, glow: Bool) -> some View {
        Button {} label: { Image(systemName: symbol).font(.caption.weight(.semibold)) }
            .calendarSceneButton(scenePalette, glow: glow, bordered: true)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func previewCell(_ item: PreviewItem?, palette: CalendarPalette,
                             scenePalette: CalendarThemeScene.Palette? = nil, pulse: Bool = false,
                             subtitleVisible: Bool? = nil, day: Int = 22, lunarLabel: String? = nil,
                             compact: Bool = false) -> some View {
        let focused = scenePalette?.selectedDateBackground != nil
        let number = focused ? scenePalette?.monthTitle : scenePalette?.dayNumber
        let subtitle = focused ? scenePalette?.accent : scenePalette?.daySubtitle
        let label = item?.category == .date ? lunarLabel : item?.name
        return VStack(spacing: compact ? 0 : 2) {
            Text(day.formatted()).font(.system(size: compact ? 15 : 18, weight: focused ? .semibold : palette.typography.numberWeight,
                                     design: palette.typography.numberDesign))
                .foregroundStyle(Color(themeHex: number ?? item?.cell?.numberColor) ?? palette.primary)
                .scaleEffect(pulse ? 1.12 : 1)
                .animation(.easeOut(duration: 0.16), value: pulse)
            Text(label ?? "廿二")
                .font(palette.typography.captionFont(size: compact ? 9 : 11, weight: focused ? .semibold : .regular))
                .tracking(focused ? 1 : 0)
                .lineLimit(1)
                .foregroundStyle(Color(themeHex: subtitle ?? item?.cell?.subtitleColor) ?? palette.secondary)
                .calendarSceneDateLabel(visible: subtitleVisible)
                .padding(.horizontal, 4)
        }
        .calendarSceneDateBackground(scenePalette)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topLeading) {
            if let dotColor = Color(themeHex: item?.dotColor) {
                Circle().fill(dotColor).frame(width: 4, height: 4).padding(4)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if scenePalette == nil, let symbol = item?.cell?.symbol {
                Image(systemName: symbol)
                    .font(.caption2)
                    .foregroundStyle(Color(themeHex: item?.cell?.numberColor) ?? palette.secondary)
                    .padding(5)
                    .accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder
    private func previewDetails(_ item: PreviewItem?, palette: CalendarPalette) -> some View {
        if let item, let badge = item.badge {
            let isSolarTerm = item.category == .solarTerm
            let festival = Festival(rawValue: String(item.id.dropFirst("festival.".count)))
            let fallbackIcon = isSolarTerm ? "leaf" : festival?.symbol ?? "flag.fill"
            let fallbackColor = isSolarTerm ? palette.solarTerm : festival.map(palette.festival) ?? palette.weekend
            let color = Color(themeHex: badge.color) ?? fallbackColor
            Label(item.name, systemImage: badge.icon ?? fallbackIcon)
                .font(.caption)
                .lineLimit(1)
                .foregroundStyle(color)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(color.opacity(0.14), in: Capsule())
        } else if let item, let row = item.row {
            HStack(spacing: 5) {
                if let icon = row.icon { Image(systemName: icon).accessibilityHidden(true) }
                Text(item.name).lineLimit(1)
            }
            .font(.caption)
            .foregroundStyle(Color(themeHex: row.titleColor) ?? palette.primary)
        }
    }

    private func previewItems(for rules: CalendarThemeRules?) -> [PreviewItem] {
        let festivals = CalendarThemeRules.festivalNames.sorted { $0.key < $1.key }.map { id, name in
            let style = rules?.festivals[id]
            return PreviewItem(id: "festival." + id, name: name, category: .festival,
                               cell: style?.cell, scene: style?.scene, badge: style?.badge)
        }
        let solarTerms = CalendarThemeRules.solarTermsInDateOrder.map { term in
            let style = rules?.solarTerms[term.id]
            return PreviewItem(id: "solarTerm." + term.id, name: term.name, category: .solarTerm,
                               cell: style?.cell, scene: style?.scene, badge: style?.badge)
        }
        let schedules = (rules?.identifiedSchedules ?? []).enumerated().map { index, entry in
            let (key, rule) = entry
            let name: String
            if let id = rule.match.id {
                name = model.schedules.first { $0.id == id }?.displayTitle ?? "日程规则 \(index + 1)"
            } else {
                name = rule.match.titleEquals ?? rule.match.titleContains ?? "日程规则 \(index + 1)"
            }
            return PreviewItem(id: key, name: name, category: .schedule, cell: rule.cell,
                               dotColor: rule.dotColor, row: rule.row)
        }
        return festivals + solarTerms + schedules
    }

    private func referenceMenu(_ label: String, entries: [String: String]) -> some View {
        Menu(label) {
            ForEach(entries.keys.sorted(), id: \.self) { id in
                Button("\(entries[id] ?? id) · \(id)") { copy(id) }
            }
        }
    }

    private func scheduleMenu(_ title: String, action: @escaping (CalendarSchedule) -> Void) -> some View {
        Menu(title) {
            ForEach(model.schedules) { schedule in
                let date = schedule.date.formatted(.dateTime.month().day().hour().minute())
                Button("\(schedule.displayTitle) · \(date)") { action(schedule) }
            }
        }
        .disabled(model.schedules.isEmpty)
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        status = "已复制 \(text)"
    }

    private func insertScheduleRule(_ schedule: CalendarSchedule) {
        do {
            guard var document = try JSONSerialization.jsonObject(with: Data(source.utf8)) as? [String: Any] else {
                throw CalendarThemeError.invalid("主题需要是 JSON 对象。")
            }
            for appearance in ["light", "dark"] {
                guard var rules = document[appearance] as? [String: Any] else {
                    throw CalendarThemeError.invalid("请先填写 \(appearance) 外观规则。")
                }
                guard var schedules = (rules["schedules"] ?? [[String: Any]]()) as? [[String: Any]] else {
                    throw CalendarThemeError.invalid("\(appearance).schedules 需要日程规则数组。")
                }
                schedules.append(["match": ["id": schedule.id.uuidString], "dotColor": "#B52D78"])
                rules["schedules"] = schedules
                document[appearance] = rules
            }
            var data = try JSONSerialization.data(withJSONObject: document, options: [.prettyPrinted, .sortedKeys])
            if data.count > CalendarCustomTheme.maximumSourceBytes {
                data = try JSONSerialization.data(withJSONObject: document, options: [.sortedKeys])
            }
            guard data.count <= CalendarCustomTheme.maximumSourceBytes else { throw ThemeFileError.tooLarge }
            draftSource.wrappedValue = String(decoding: data, as: UTF8.self)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private enum ThemeFileError: LocalizedError {
        case unsupportedFile, tooLarge, invalidEncoding, folderUnavailable

        var errorDescription: String? {
            switch self {
            case .unsupportedFile: return "请选择一个 v2 .json 主题文件。"
            case .tooLarge: return "主题配置最大为 64 KB。"
            case .invalidEncoding: return "主题文件需要使用 UTF-8 编码。"
            case .folderUnavailable: return "无法打开主题文件夹。"
            }
        }
    }

    private static func readThemeSource(from url: URL) throws -> String {
        guard url.pathExtension.lowercased() == "json", try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw ThemeFileError.unsupportedFile
        }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let data = try file.read(upToCount: CalendarCustomTheme.maximumSourceBytes + 1) ?? Data()
        guard data.count <= CalendarCustomTheme.maximumSourceBytes else { throw ThemeFileError.tooLarge }
        guard let source = String(data: data, encoding: .utf8) else { throw ThemeFileError.invalidEncoding }
        return source
    }

    private func loadThemes() {
        isDark = colorScheme == .dark
        didLoad = true
        refreshThemes(from: settings.themeFolder, initialLoad: true)
    }

    private static func bundledPresets(visibility: [String: Bool]) -> [Preset] {
        CalendarBundledTheme.allCases.compactMap { theme in
            guard let url = theme.url, let original = try? readThemeSource(from: url),
                  let source = try? CalendarThemeVisibility.overridden(original, key: CalendarThemeVisibility.resourceKey(theme.rawValue),
                                                                        values: visibility) else { return nil }
            return Preset(id: url.standardizedFileURL, script: CalendarThemeScript(name: theme.title, source: source),
                          bundledTheme: theme, originalSource: original)
        }
    }

    private static func folderPresets(from folder: URL, merging bundled: [Preset], visibility: [String: Bool]) throws
        -> (presets: [Preset], skipped: Int) {
        let granted = folder.startAccessingSecurityScopedResource()
        defer { if granted { folder.stopAccessingSecurityScopedResource() } }
        let files = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]
        ).filter { $0.pathExtension.lowercased() == "json" }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }

        var presets = bundled
        var skipped = 0
        for file in files {
            let id = file.standardizedFileURL
            guard !bundled.contains(where: { $0.id == id }) else { continue }
            guard let original = try? readThemeSource(from: file),
                  let source = try? CalendarThemeVisibility.overridden(original, key: CalendarThemeVisibility.fileKey(file),
                                                                        values: visibility),
                  let theme = try? CalendarCustomTheme(source: source) else {
                skipped += 1
                continue
            }
            let name = bundled.contains { $0.script.name == theme.name } ? "\(theme.name)（文件夹）" : theme.name
            presets.append(Preset(id: id, script: CalendarThemeScript(name: name, source: source), originalSource: original))
        }
        return (presets, skipped)
    }

    private func selectMovieFolder(_ result: Result<URL, Error>) {
        guard case let .success(url) = result else { return }
        let token = UUID()
        movieFolderRequest = token
        Task { @MainActor in
            do {
                let data = try await Task.detached(priority: .userInitiated) {
                    try CalendarMovieFolder.makeBookmark(url)
                }.value
                guard movieFolderRequest == token else { return }
                movieFolderBookmark = data
                error = nil; status = "素材：\(url.lastPathComponent)。同名 MP4、PNG 或 JPEG 均可；缺项使用该日期原画。"
            } catch {
                if movieFolderRequest == token { self.error = error.localizedDescription }
            }
        }
    }

    private func selectThemeFolder(_ result: Result<URL, Error>) {
        do {
            let folder = try result.get()
            refreshThemes(from: folder, updatingFolder: true)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func themeDirectory(for folder: URL?) throws -> URL {
        if let folder { return folder }
        guard let directory = settings.defaultThemeFolder else { throw ThemeFileError.folderUnavailable }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func openThemeFolder() {
        do {
            let directory = try themeDirectory(for: settings.themeFolder)
            guard NSWorkspace.shared.open(directory) else { throw ThemeFileError.folderUnavailable }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func refreshThemes(from folder: URL?, updatingFolder: Bool = false, initialLoad: Bool = false) {
        let previous = selectedScript
        let edited = hasEdits
        let bundled = Self.bundledPresets(visibility: settings.themeVisibility)
        var refreshed = bundled
        var skipped = 0
        var folderError: String?
        do {
            let directory = try themeDirectory(for: folder)
            (refreshed, skipped) = try Self.folderPresets(from: directory, merging: bundled, visibility: settings.themeVisibility)
        } catch {
            folderError = "读取主题文件夹失败。\(error.localizedDescription)"
            if !initialLoad {
                self.error = folderError
                return
            }
        }

        do {
            let update = try refreshAppliedFile(in: &refreshed)
            presets = refreshed
            if updatingFolder { settings.themeFolder = folder }
            let applied = try appliedThemeChoice()
            if initialLoad || (previous != nil && selectedScript == nil) {
                drafts[selection] = edited ? source : nil
                showTheme(previous.flatMap { choice(for: $0.source) } ?? applied)
            } else if !edited, let script = selectedScript, script.source != source {
                drafts[selection] = nil
                showTheme(selection, editing: isEditing)
            } else if !isEditing, !isApplied, selectedScript != nil, previewTheme?.source != source {
                prepare(apply: false)
            } else {
                error = nil
            }
            if let folderError { error = folderError }
            var messages = update.map { [$0] } ?? []
            if skipped > 0 { messages.append("跳过 \(skipped) 个无效主题文件。") }
            if edited, hasEdits { messages.append("保留未应用的 JSON 修改。") }
            if !messages.isEmpty { status = messages.joined() }
            else if !initialLoad { status = "主题已刷新。" }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func refreshAppliedFile(in refreshed: inout [Preset]) throws -> String? {
        guard let active = settings.customTheme else { return nil }
        if let file = settings.appliedThemeFile {
            guard let preset = refreshed.first(where: { $0.id == file }) else {
                refreshed.append(Preset(id: file, script: CalendarThemeScript(name: active.name + "（上次版本）",
                                                                             source: active.source)))
                return "当前主题文件不可用，保留上次应用的版本。"
            }
            guard preset.script.source != active.source else { return nil }
            let theme = try CalendarCustomTheme(source: preset.script.source)
            guard theme.showInApp else {
                settings.resetCustomTheme()
                return "当前主题已隐藏，已切换为系统样式。"
            }
            try settings.applyCustomTheme(theme, bundled: nil, file: file)
            return "正在使用的主题已更新。"
        }

        // Earlier versions saved only the source. Link it only when the file match is unambiguous.
        let matches = refreshed.filter { $0.script.source == active.source }
        if matches.count == 1, let preset = matches.first, preset.bundledTheme == nil,
           !settings.themeScripts.contains(where: { $0.source == active.source }) {
            try settings.applyCustomTheme(active, bundled: nil, file: preset.id)
        }
        return nil
    }

    private func appliedThemeChoice() throws -> Selection {
        guard let active = settings.customTheme else { return .system }
        if let file = settings.appliedThemeFile { return .preset(file) }
        if let id = settings.appliedThemeScriptID { return .saved(id) }
        if let bundled = presets.first(where: { $0.bundledTheme != nil && $0.script.source == active.source }) {
            return .preset(bundled.id)
        }
        if let saved = settings.themeScripts.first(where: { $0.source == active.source }) { return .saved(saved.id) }
        // Keep an applied snapshot whose original source could not be identified.
        let script = CalendarThemeScript(name: active.name + "（已应用副本）", source: active.source)
        try settings.saveThemeScript(script)
        return .saved(script.id)
    }

    private func choice(for source: String) -> Selection? {
        if let preset = presets.first(where: { $0.script.source == source }) { return .preset(preset.id) }
        if let saved = settings.themeScripts.first(where: { $0.source == source }) { return .saved(saved.id) }
        return nil
    }

    private func choose(_ next: Selection) {
        guard next != selection else { return }
        drafts[selection] = hasEdits ? source : nil
        showTheme(next)
    }

    private func showTheme(_ next: Selection, editing: Bool = false) {
        selection = next
        source = drafts[next] ?? selectedScript?.source ?? ""
        isEditing = editing
        previewTheme = nil
        error = nil
        status = nil
        if let active = settings.customTheme, active.source == source {
            previewTheme = active
        } else if !editing, selectedScript != nil {
            prepare(apply: false)
        }
    }

    /// Saved documents persist their flag. Bundles and watched-folder files are read-only: keep an origin-specific
    /// local override and present its effective v2 source in the editor. Never rewrite somebody else's file.
    private func storeVisibility(_ value: Bool, for choice: Selection) throws {
        switch choice {
        case .preset(let id):
            guard let i = presets.firstIndex(where: { $0.id == id }) else { return }
            let preset = presets[i]
            let original = preset.originalSource ?? preset.script.source
            let effective = try settings.setPresetVisibility(value, original: original, bundled: preset.bundledTheme, file: id)
            presets[i].originalSource = original
            presets[i].script = CalendarThemeScript(id: preset.script.id, name: preset.script.name, source: effective)
        case .saved(let id):
            guard let item = settings.themeScripts.first(where: { $0.id == id }) else { return }
            let effective = try CalendarThemeVisibility.setting(value, in: item.source)
            try settings.saveThemeScript(CalendarThemeScript(id: id, name: item.name, source: effective))
        case .system, .imported: break
        }
    }

    private func changeVisibility(_ value: Bool) {
        guard !hasEdits, selection != .system, selection != .imported else { return }
        let current = selection
        let wasApplied = isApplied
        do {
            try storeVisibility(value, for: current)
            showTheme(value || includeHiddenThemes ? current : .system)
            status = value ? "主题已显示，可按需应用。" :
                (wasApplied ? "主题已隐藏，已切换为系统样式。" : "已隐藏，可在“管理隐藏主题”中恢复。")
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func importTheme(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let granted = url.startAccessingSecurityScopedResource()
            defer { if granted { url.stopAccessingSecurityScopedResource() } }
            let incoming = try Self.readThemeSource(from: url)
            let text = try CalendarThemeVisibility.imported(incoming)
            _ = try CalendarCustomTheme(source: text) // Validate before changing saved state.
            let entries = presets.map { (Selection.preset($0.id), $0.script) } +
                settings.themeScripts.map { (Selection.saved($0.id), $0) }
            let signature = CalendarThemeVisibility.contentID(text)
            let matches = entries.filter {
                $0.1.source == text || (signature != nil && CalendarThemeVisibility.contentID($0.1.source) == signature)
            }
            let incomingVisible = try CalendarThemeVisibility.declared(incoming)
            let matched = matches.first { $0.0 == selection && $0.1.source == incoming } ??
                matches.first { $0.1.source == incoming } ??
                matches.first { $0.1.showInApp == incomingVisible } ?? matches.first
            if let (existing, script) = matched {
                let preserveDraft = existing == selection && hasEdits
                if !script.showInApp { try storeVisibility(true, for: existing) }
                if existing != selection { choose(existing) }
                else if !preserveDraft { showTheme(existing) }
                status = preserveDraft ? "已导入并显示此主题，未保存的编辑仍保留。" : "此主题已导入并显示。"
            } else {
                if selection == .imported { choose(.system) }
                drafts[.imported] = nil
                importedScript = CalendarThemeScript(name: url.deletingPathExtension().lastPathComponent, source: text)
                choose(.imported)
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func applySelection() {
        guard !isApplied else { return }
        if selection == .system {
            settings.resetCustomTheme()
            error = nil
            status = nil
        } else {
            isEditing = false
            prepare(apply: true)
        }
    }

    private func prepare(apply: Bool) {
        error = nil
        status = nil
        do {
            let theme: CalendarCustomTheme
            if let previewTheme, previewTheme.source == source {
                theme = previewTheme
            } else {
                theme = try CalendarCustomTheme(source: source)
                previewTheme = theme
            }
            if selection == .imported, let importedScript {
                let script = CalendarThemeScript(id: importedScript.id, name: theme.name, source: source)
                try settings.saveThemeScript(script)
                selection = .saved(script.id)
                drafts[.imported] = nil
                self.importedScript = nil
            }
            if apply { save(theme) }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func save(_ theme: CalendarCustomTheme) {
        do {
            if !theme.showInApp {
                guard let previous = selectedScript else { return }
                let wasApplied = isApplied(selection, source: previous.source)
                let current = selection
                let next: Selection
                if CalendarThemeVisibility.contentID(previous.source) == CalendarThemeVisibility.contentID(theme.source) {
                    try storeVisibility(false, for: current)
                    next = current
                } else {
                    // Editing a preset creates a personal document; never change the source preset on disk.
                    let id: UUID
                    if case .saved(let saved) = current { id = saved } else { id = UUID() }
                    try settings.saveThemeScript(CalendarThemeScript(id: id, name: theme.name, source: theme.source))
                    next = .saved(id)
                }
                if wasApplied { settings.resetCustomTheme() }
                drafts[current] = nil
                showTheme(includeHiddenThemes ? next : .system)
                status = wasApplied ? "主题已保存并隐藏，已切换为系统样式。" : "主题已保存并隐藏。"
                return
            }
            if let before = selectedScript, !before.showInApp,
               CalendarThemeVisibility.contentID(before.source) == CalendarThemeVisibility.contentID(theme.source) {
                let current = selection
                try storeVisibility(true, for: current)
                drafts[current] = nil
                showTheme(current)
                if let restored = selectedScript { save(try CalendarCustomTheme(source: restored.source)) }
                return
            }
            let existing = selectedScript?.source == theme.source ? selection : choice(for: theme.source)
            let script: CalendarThemeScript?
            if existing == nil, let selectedScript {
                switch selection {
                case .saved:
                    script = CalendarThemeScript(id: selectedScript.id, name: theme.name, source: theme.source)
                default:
                    script = CalendarThemeScript(name: selectedScript.name + "（自定义）", source: theme.source)
                }
            } else {
                script = nil
            }
            let preset = presets.first { existing == .preset($0.id) }
            let savedID: UUID?
            if case .saved(let id) = existing { savedID = id } else { savedID = script?.id }
            try settings.applyCustomTheme(theme, bundled: preset?.bundledTheme,
                                          file: preset?.bundledTheme == nil ? preset?.id : nil,
                                          saving: script, savedID: savedID)
            drafts[selection] = nil
            if let next = existing ?? script.map({ .saved($0.id) }) { selection = next }
            status = "主题已应用。"
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func removeScript(_ script: CalendarThemeScript) {
        do {
            try settings.removeThemeScript(script)
            let choice = Selection.saved(script.id)
            if selection == choice { choose(.system) }
            drafts[choice] = nil
        } catch {
            self.error = error.localizedDescription
        }
        removal = nil
    }

}

/// NSPopUp/SwiftUI rows can suppress label-level help when selected. Give the entire row
/// a native tooltip rect, including its icon, without intercepting clicks or context menus.
private struct FullThemeNameTooltip: NSViewRepresentable {
    final class Surface: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
    let text: String
    func makeNSView(context: Context) -> Surface {
        let view = Surface()
        view.toolTip = text
        return view
    }
    func updateNSView(_ view: Surface, context: Context) {
        if view.toolTip != text { view.toolTip = text }
    }
    static func dismantleNSView(_ view: Surface, coordinator: ()) { view.toolTip = nil }
}

private struct LegacyThemeExport: FileDocument {
    static var readableContentTypes: [UTType] { [.javaScript] }

    let source: String

    init(source: String) { self.source = source }

    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents,
              let text = String(data: contents, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        source = text
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(source.utf8))
    }
}

@MainActor
private struct ThemeScriptEditor: NSViewRepresentable {
    @Binding var source: String

    func makeCoordinator() -> Coordinator { Coordinator(source: $source) }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        guard let textView = scrollView.documentView as? NSTextView else { return scrollView }
        textView.string = source
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        textView.textContainerInset = NSSize(width: 4, height: 6)
        textView.setAccessibilityLabel("JSON 主题配置")
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        context.coordinator.source = $source
        if textView.string != source {
            textView.string = source
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var source: Binding<String>

        init(source: Binding<String>) { self.source = source }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView, source.wrappedValue != textView.string else { return }
            source.wrappedValue = textView.string
        }
    }
}
