import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct CalendarThemeEditor: View {
    @ObservedObject var settings: CalendarSettings
    @ObservedObject var model: CalendarModel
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
    @State private var previewTheme: CalendarCustomTheme?
    @State private var validation: Validation?
    @State private var application: ApplicationPreview?
    @State private var isDark = false
    @State private var previewMode: PreviewMode = .month
    @State private var previewID = "festival.springFestival"
    @State private var showingPreviewPicker = false
    @State private var error: String?
    @State private var status: String?
    @State private var previewFailure: String?
    @State private var previewCanvasUnavailable = false
    @State private var previewRevision = UUID()
    @State private var showingThemeImporter = false
    @State private var importingThemeFolder = false
    @StateObject private var scriptEditor = ThemeScriptEditorController()

    private static let maximumSourceBytes = 65_536
    private static let bundledThemes = [
        (resource: "CalendarDefaultTheme", name: "节日与节气"),
        (resource: "CalendarPrismTheme", name: "四季流光"),
        (resource: "CalendarWoodcutTheme", name: "四时版画"),
        (resource: "CalendarDioramaTheme", name: "桌上四季"),
        (resource: "CalendarTransitTheme", name: "四季线路图")
    ]

    private struct Preset: Identifiable {
        let id: URL
        let script: CalendarThemeScript
    }

    private enum Selection: Hashable {
        case system, preset(URL), saved(UUID), imported
    }

    private enum PreviewMode: String, CaseIterable, Identifiable {
        case month = "整月效果"
        case cell = "日期格"
        var id: Self { self }
    }

    private struct Validation: Identifiable {
        let id = UUID()
        let source: String
        let monthSize: CGSize?
    }

    private struct ApplicationPreview: Identifiable {
        let id = UUID()
        let theme: CalendarCustomTheme
        let isDark: Bool
        let remainingAppearances: [Bool]
    }

    private enum PreviewCategory: String, CaseIterable {
        case festival = "节日"
        case solarTerm = "节气"
        case schedule = "日程"
    }

    private struct PreviewItem: Identifiable {
        let id: String
        let name: String
        let category: PreviewCategory
        let background: CalendarThemeRules.Background?
        var subtitleColor: String? = nil
        var badge: CalendarThemeRules.BadgeStyle? = nil
        var dotColor: String? = nil
        var row: CalendarThemeRules.ScheduleRule.RowStyle? = nil
    }

    private var isBusy: Bool { validation != nil || application != nil }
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
        selection == .system ? settings.customTheme == nil : settings.customTheme?.source == source
    }
    private var savedScripts: [CalendarThemeScript] {
        settings.themeScripts.filter { script in
            selection == .saved(script.id) || !presets.contains { $0.script.source == script.source }
        }
    }
    private var draftSource: Binding<String> {
        Binding(get: { source }, set: {
            source = $0
            error = nil
            status = nil
        })
    }

    init(settings: CalendarSettings, model: CalendarModel) {
        self.settings = settings
        self.model = model
    }

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            sidebar
                .frame(width: 176)
            Divider()
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Text(selectedScript?.name ?? "系统样式")
                        .font(.title2.weight(.semibold))
                        .lineLimit(1)
                    Spacer()
                    if selectedScript != nil {
                        Button(isEditing ? "返回预览" : "编辑脚本") {
                            isEditing.toggle()
                            if !isEditing { prepare(apply: false) }
                        }
                        .disabled(isBusy)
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
                    } else if let application {
                        Text(application.isDark ? "正在检查深色动效…" : "正在检查浅色动效…")
                    } else if validation != nil {
                        Text("正在检查主题…")
                    } else if let status {
                        Text(status)
                    } else if hasEdits {
                        Text("脚本有未应用的修改")
                    } else if isApplied {
                        Label("使用中", systemImage: "checkmark.circle")
                    } else {
                        Text("预览中 · 应用后才会切换主题")
                    }
                    Spacer(minLength: 8)
                    if isBusy { ProgressView().controlSize(.small) }
                    Button("应用主题") { applySelection() }
                        .buttonStyle(.borderedProminent)
                        .disabled(isBusy || isApplied)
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
        .onDisappear { cancelPendingWork() }
        .fileImporter(isPresented: $showingThemeImporter,
                      allowedContentTypes: importingThemeFolder ? [.folder] : [.javaScript]) { result in
            if importingThemeFolder {
                selectThemeFolder(result)
            } else {
                importTheme(result)
            }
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
        .task(id: application?.id) {
            guard let application else { return }
            do { try await Task.sleep(nanoseconds: 10_000_000_000) } catch { return }
            guard !Task.isCancelled else { return }
            previewFailed("预览绘制超时，请重试。", source: application.theme.source, application: application, fatal: true)
        }
        .padding(16)
        .background {
            if let validation {
                CalendarThemeCanvas(
                    request: .validate(validation.source, monthSize: validation.monthSize),
                    onValidation: { rules in validated(rules, request: validation) },
                    onFailure: { message in
                        guard self.validation?.id == validation.id else { return }
                        self.validation = nil
                        error = message
                    }
                )
                .id(validation.id)
                .frame(width: 1, height: 1)
                .allowsHitTesting(false)
            }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("主题").font(.headline)
                Spacer()
                Button {
                    refreshThemes(from: settings.themeFolder)
                } label: {
                    Label("刷新主题", systemImage: "arrow.clockwise")
                }
                .disabled(isBusy)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    themeRow("系统样式", symbol: "calendar", choice: .system, applied: settings.customTheme == nil)
                    ForEach(presets) { preset in
                        themeRow(preset.script.name, symbol: "sparkles", choice: .preset(preset.id),
                                 applied: settings.customTheme?.source == preset.script.source)
                    }
                    ForEach(savedScripts) { script in
                        let applied = settings.customTheme?.source == script.source
                        themeRow(script.name, symbol: "doc", choice: .saved(script.id), applied: applied)
                            .contextMenu {
                                Button("移除主题…", role: .destructive) { removal = script }
                                    .disabled(applied || isBusy)
                            }
                    }
                    if let importedScript {
                        themeRow(importedScript.name, symbol: "doc", choice: .imported, applied: false)
                    }
                }
            }
            HStack {
                Button {
                    importingThemeFolder = false
                    showingThemeImporter = true
                } label: {
                    Label("导入主题…", systemImage: "square.and.arrow.down")
                }
                Spacer()
                Menu {
                    Button("选择主题文件夹…") {
                        importingThemeFolder = true
                        showingThemeImporter = true
                    }
                    if let folder = settings.themeFolder {
                        Button("停用「\(folder.lastPathComponent)」") {
                            refreshThemes(from: nil, updatingFolder: true)
                        }
                    }
                } label: {
                    Label("主题文件夹", systemImage: "folder")
                        .labelStyle(.iconOnly)
                }
                .fixedSize()
                .help(settings.themeFolder?.path ?? "选择主题文件夹")
            }
            .disabled(isBusy)
            Divider()
            Text("日历强调色").font(.headline)
            HStack(spacing: 9) {
                ForEach(CalendarTheme.allCases) { theme in
                    Button { settings.theme = theme } label: {
                        Circle()
                            .fill(theme.fill)
                            .frame(width: 23, height: 23)
                            .overlay {
                                if settings.theme == theme {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(Color(hex: 0x20242A))
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .help("\(theme.label) · 立即生效")
                    .accessibilityLabel(Text(theme.label))
                    .accessibilityAddTraits(settings.theme == theme ? .isSelected : [])
                }
            }
        }
    }

    private func themeRow(_ name: String, symbol: String, choice: Selection, applied: Bool) -> some View {
        Button {
            choose(choice)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: symbol).frame(width: 16)
                Text(name).lineLimit(1)
                Spacer(minLength: 3)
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
        .help(name)
        .accessibilityAddTraits(selection == choice ? .isSelected : [])
        .disabled(isBusy)
    }

    private var scriptPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("JavaScript").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Menu("规则参考") {
                    referenceMenu("节日 ID", entries: CalendarThemeRules.festivalNames)
                    referenceMenu("节气 ID", entries: CalendarThemeRules.solarTermNames)
                    scheduleMenu("插入日程规则", action: insertScheduleRule)
                    scheduleMenu("复制日程匹配条件") { schedule in
                        copy("match: { id: \"\(schedule.id.uuidString)\" }")
                    }
                }
                .disabled(isBusy)
            }
            ThemeScriptEditor(source: draftSource, isEditable: !isBusy, controller: scriptEditor)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .border(Color.secondary.opacity(0.25))
        }
    }

    private var preview: some View {
        let application = application
        let dark = application?.isDark ?? isDark
        let theme = application?.theme ?? (previewTheme?.source == source ? previewTheme : nil)
        let allItems: [PreviewItem] = theme.map { previewItems(for: $0.rules(isDark: dark)) } ?? []
        let items = application == nil ? allItems : allItems.filter { $0.background?.painter != nil }
        let item = items.first { $0.id == previewID } ?? items.first
        let palette = CalendarPalette(isDark: dark, theme: settings.theme)
        let canPreviewMonth = item.map {
            $0.background?.painter != nil && $0.category != .schedule
        } ?? true
        let showMonth = canPreviewMonth && previewMode == .month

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
                Picker("预览外观", selection: Binding(get: { dark }, set: { isDark = $0 })) {
                    Text("浅色").tag(false)
                    Text("深色").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 104)
            }
            .disabled(isBusy)

            GeometryReader { geometry in
                previewStage(item, theme: theme, items: items, application: application,
                             palette: palette, showMonth: showMonth, size: geometry.size)
            }
            .frame(minHeight: 190)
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
        .accessibilityLabel("预览对象")
        .accessibilityValue("\(selected.category.rawValue) · \(selected.name)")
        .popover(isPresented: $showingPreviewPicker) {
            PreviewPicker(items: items, selected: selected) { item in
                previewID = item.id
                showingPreviewPicker = false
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
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))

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
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
    }

    private func previewStage(_ item: PreviewItem?, theme: CalendarCustomTheme?, items: [PreviewItem],
                              application: ApplicationPreview?, palette: CalendarPalette,
                              showMonth: Bool, size: CGSize) -> some View {
        let cellSize = CGSize(width: 111, height: 64)
        let cell = CGRect(x: (size.width - cellSize.width) / 2, y: (size.height - cellSize.height) / 2,
                          width: cellSize.width, height: cellSize.height)
        let target = showMonth ? CGRect(origin: .zero, size: size) : cell
        let shape = RoundedRectangle(cornerRadius: 11)
        return ZStack(alignment: .topLeading) {
            palette.surface
            if !showMonth {
                RoundedRectangle(cornerRadius: 7)
                    .fill(item?.background?.swiftUIColor ?? palette.background)
                    .frame(width: cell.width, height: cell.height)
                    .position(x: cell.midX, y: cell.midY)
            }
            if !previewCanvasUnavailable, let theme, let item, let painter = item.background?.painter {
                previewCanvas(theme, item: item, painter: painter, items: items,
                              application: application, isDark: palette.isDark, target: target, sampleCell: cell)
                    .frame(width: size.width, height: size.height)
            }
            if showMonth {
                sampleMonth(item, palette: palette)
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
        .overlay { shape.strokeBorder(palette.divider.opacity(0.8)).allowsHitTesting(false) }
        .environment(\.colorScheme, palette.isDark ? .dark : .light)
    }

    private func sampleMonth(_ item: PreviewItem?, palette: CalendarPalette) -> some View {
        let firstWeekday = settings.firstWeekday - 1
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
        return GeometryReader { geometry in
            let rowHeight = max(18, (geometry.size.height - 56) / 5)
            VStack(spacing: 8) {
                HStack(spacing: 4) {
                    ForEach(0..<7) { column in
                        let day = (column + firstWeekday) % 7
                        Text(CalendarDay.weekdayNames[day])
                            .font(.caption.weight(.medium))
                            .foregroundStyle(day == 0 || day == 6 ? palette.weekend : palette.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                LazyVGrid(columns: columns, spacing: 3) {
                    ForEach(1...31, id: \.self) { day in
                        if day == 22 {
                            previewCell(item, palette: palette)
                                .frame(maxWidth: .infinity)
                                .frame(height: rowHeight)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 7)
                                        .strokeBorder(palette.selection, lineWidth: 1)
                                }
                        } else {
                            let weekday = (firstWeekday + day - 1) % 7
                            Text(day.formatted())
                                .font(.system(size: 16).monospacedDigit())
                                .foregroundStyle(weekday == 0 || weekday == 6 ? palette.weekend : palette.primary)
                                .frame(maxWidth: .infinity)
                                .frame(height: rowHeight)
                        }
                    }
                }
            }
            .padding(10)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.map { "\($0.name)整月效果示例" } ?? "月历样式示例")
    }

    private func previewCell(_ item: PreviewItem?, palette: CalendarPalette) -> some View {
        VStack(spacing: 2) {
            Text("22").font(.system(size: 18)).foregroundStyle(palette.primary)
            Text(item?.name ?? "廿二")
                .font(.system(size: 11))
                .lineLimit(1)
                .foregroundStyle(Color(themeHex: item?.subtitleColor) ?? palette.secondary)
                .padding(.horizontal, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topLeading) {
            if let dotColor = Color(themeHex: item?.dotColor) {
                Circle().fill(dotColor).frame(width: 4, height: 4).padding(4)
            }
        }
    }

    private func previewCanvas(_ theme: CalendarCustomTheme, item: PreviewItem, painter: String, items: [PreviewItem],
                               application: ApplicationPreview?, isDark: Bool, target: CGRect, sampleCell: CGRect) -> some View {
        let showMonth = target != sampleCell
        // 日期格切到整月时，使用独立的绘制对象来启动整月动画。
        let visibleID = showMonth ? "month." + item.id : item.id
        let visibleTile = CalendarThemeTile(id: visibleID, painter: painter, frame: target)
        var tiles = [visibleTile]
        if application != nil {
            tiles += items.compactMap { entry in
                guard let painter = entry.background?.painter, showMonth || entry.id != item.id else { return nil }
                return CalendarThemeTile(id: entry.id, painter: painter, frame: sampleCell)
            }
        }

        return CalendarThemeCanvas(
            request: .draw(theme, .init(
                tiles: tiles, isDark: isDark, reduceMotion: reduceMotion,
                previewTileID: application == nil ? nil : visibleID
            )),
            onFailure: { previewFailed($0, source: theme.source, application: application, fatal: true) },
            onDrawingError: { key, message in
                let name = key.id == visibleID ? item.name : items.first { $0.id == key.id }?.name
                let details = name.map { "\($0)绘制失败：\(message)" } ?? message
                previewFailed(details, source: theme.source, application: application, fatal: false)
            },
            onPreviewPassed: {
                if let application { applicationPreviewPassed(application) }
            }
        )
        .id(application?.id ?? previewRevision)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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

    private func previewItems(for rules: CalendarThemeRules) -> [PreviewItem] {
        let festivals = rules.festivals.keys.sorted().compactMap { id -> PreviewItem? in
            guard let style = rules.festivals[id] else { return nil }
            return PreviewItem(id: "festival." + id, name: CalendarThemeRules.festivalNames[id] ?? id,
                               category: .festival, background: style.background,
                               subtitleColor: style.subtitleColor, badge: style.badge)
        }
        let solarTerms = CalendarThemeRules.solarTermsInDateOrder.compactMap { term -> PreviewItem? in
            guard let style = rules.solarTerms[term.id] else { return nil }
            return PreviewItem(id: "solarTerm." + term.id, name: term.name, category: .solarTerm,
                               background: style.background, subtitleColor: style.subtitleColor, badge: style.badge)
        }
        let schedules = rules.identifiedSchedules.enumerated().map { index, entry in
            let (key, rule) = entry
            let name: String
            if let id = rule.match.id {
                name = model.schedules.first { $0.id == id }?.displayTitle ?? "日程规则 \(index + 1)"
            } else {
                name = rule.match.titleEquals ?? rule.match.titleContains ?? "日程规则 \(index + 1)"
            }
            return PreviewItem(id: key, name: name, category: .schedule, background: rule.background,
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
        let rule = "      { match: { id: \"\(schedule.id.uuidString)\" }, dotColor: \"#B52D78\" },\n"
        if scriptEditor.insert(rule, before: "// 在此插入日程规则") {
            error = nil
        } else {
            error = "无法插入日程规则。请将光标放在 schedules 数组内后重试。"
        }
    }

    private enum ThemeFileError: LocalizedError {
        case unsupportedFile, tooLarge, invalidEncoding

        var errorDescription: String? {
            switch self {
            case .unsupportedFile: return "请选择一个 .js 主题文件。"
            case .tooLarge: return "主题脚本最大为 64 KB。"
            case .invalidEncoding: return "主题文件需要使用 UTF-8 编码。"
            }
        }
    }

    private static func readThemeSource(from url: URL) throws -> String {
        guard url.pathExtension.lowercased() == "js", try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw ThemeFileError.unsupportedFile
        }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let data = try file.read(upToCount: maximumSourceBytes + 1) ?? Data()
        guard data.count <= maximumSourceBytes else { throw ThemeFileError.tooLarge }
        guard let source = String(data: data, encoding: .utf8) else { throw ThemeFileError.invalidEncoding }
        return source
    }

    private func loadThemes() {
        isDark = colorScheme == .dark
        didLoad = true
        refreshThemes(from: settings.themeFolder, initialLoad: true)
    }

    private static func bundledPresets() -> [Preset] {
        bundledThemes.compactMap { resource, name in
            guard let url = Bundle.main.url(forResource: resource, withExtension: "js"),
                  let source = try? readThemeSource(from: url) else { return nil }
            return Preset(id: url.standardizedFileURL, script: CalendarThemeScript(name: name, source: source))
        }
    }

    private static func folderPresets(from folder: URL, merging bundled: [Preset]) throws
        -> (presets: [Preset], skipped: Int) {
        let files = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]
        ).filter { $0.pathExtension.lowercased() == "js" }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }

        var presets = bundled
        var sources = Set(bundled.map(\.script.source))
        var skipped = 0
        for file in files {
            guard let source = try? readThemeSource(from: file) else {
                skipped += 1
                continue
            }
            guard sources.insert(source).inserted else { continue }
            let basename = file.deletingPathExtension().lastPathComponent
            let bundledName = bundledThemes.first { $0.resource == basename }?.name
            let name = bundledName.map { "\($0)（文件夹）" } ?? basename
            presets.append(Preset(id: file.standardizedFileURL, script: CalendarThemeScript(name: name, source: source)))
        }
        return (presets, skipped)
    }

    private func selectThemeFolder(_ result: Result<URL, Error>) {
        do {
            let folder = try result.get()
            let granted = folder.startAccessingSecurityScopedResource()
            defer { if granted { folder.stopAccessingSecurityScopedResource() } }
            refreshThemes(from: folder, updatingFolder: true)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func refreshThemes(from folder: URL?, updatingFolder: Bool = false, initialLoad: Bool = false) {
        guard !isBusy else { return }
        let previous = selectedScript
        let edited = hasEdits
        let bundled = Self.bundledPresets()
        var refreshed = bundled
        var skipped = 0
        var folderError: String?
        if let folder {
            do {
                (refreshed, skipped) = try Self.folderPresets(from: folder, merging: bundled)
            } catch {
                folderError = "无法读取主题文件夹「\(folder.lastPathComponent)」。\(error.localizedDescription)"
                if !initialLoad {
                    self.error = folderError
                    return
                }
            }
        }

        presets = refreshed
        if updatingFolder { settings.themeFolder = folder }
        do {
            let applied = try appliedThemeChoice()
            if initialLoad || (previous != nil && selectedScript == nil) {
                drafts[selection] = edited ? source : nil
                showTheme(previous.flatMap { choice(for: $0.source) } ?? applied)
            } else if !edited, let script = selectedScript, script.source != source {
                drafts[selection] = nil
                showTheme(selection, editing: isEditing)
            } else if !isEditing, !isApplied, selectedScript != nil,
                      previewTheme?.source != source || previewFailure != nil {
                prepare(apply: false)
            } else {
                error = nil
            }
            if let folderError { error = folderError }
            if skipped > 0 {
                status = "主题已刷新，跳过 \(skipped) 个无法读取的文件。"
            } else if edited, hasEdits {
                status = "主题已刷新，保留未应用的脚本修改。"
            } else if !initialLoad {
                status = "主题已刷新。"
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func appliedThemeChoice() throws -> Selection {
        guard let active = settings.customTheme else { return .system }
        if let existing = choice(for: active.source) { return existing }
        // 文件更新或移除后，仍保留实际使用中的脚本。
        let script = CalendarThemeScript(name: "原有主题", source: active.source)
        try settings.saveThemeScript(script)
        return .saved(script.id)
    }

    private func choice(for source: String) -> Selection? {
        if let preset = presets.first(where: { $0.script.source == source }) { return .preset(preset.id) }
        if let saved = settings.themeScripts.first(where: { $0.source == source }) { return .saved(saved.id) }
        return nil
    }

    private func choose(_ next: Selection) {
        guard !isBusy, next != selection else { return }
        drafts[selection] = hasEdits ? source : nil
        showTheme(next)
    }

    private func showTheme(_ next: Selection, editing: Bool = false) {
        selection = next
        source = drafts[next] ?? selectedScript?.source ?? ""
        isEditing = editing
        previewTheme = nil
        previewFailure = nil
        previewCanvasUnavailable = false
        previewRevision = UUID()
        error = nil
        status = nil
        if let active = settings.customTheme, active.source == source {
            previewTheme = active
        } else if !editing, selectedScript != nil {
            prepare(apply: false)
        }
    }

    private func importTheme(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let granted = url.startAccessingSecurityScopedResource()
            defer { if granted { url.stopAccessingSecurityScopedResource() } }
            let text = try Self.readThemeSource(from: url)
            if let existing = choice(for: text) {
                choose(existing)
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
        guard !isBusy, !isApplied else { return }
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
        guard !isBusy else { return }
        error = nil
        status = nil
        guard source.utf8.count <= Self.maximumSourceBytes else {
            error = ThemeFileError.tooLarge.localizedDescription
            return
        }
        if !apply, previewTheme?.source == source, previewFailure == nil { return }
        let monthSize = apply ? applicationMonthSize : nil
        validation = Validation(source: source, monthSize: monthSize)
    }

    private var applicationMonthSize: CGSize {
        let layout = NSScreen.main.map { screen in
            let available = CGSize(width: screen.visibleFrame.width - 16, height: screen.visibleFrame.height - 24)
            return settings.popoverLayout.fitted(in: available)
        } ?? CalendarPopoverLayout()
        return CGSize(width: CGFloat(layout.calendarWidth), height: CGFloat(layout.height) - 2 * CalendarPopoverLayout.outerPadding)
    }

    private func validated(_ rules: CalendarThemeAppearances, request: Validation) {
        guard validation?.id == request.id else { return }
        validation = nil
        guard source == request.source else { return }
        let theme = CalendarCustomTheme(source: source, rules: rules)
        previewTheme = theme
        previewFailure = nil
        previewCanvasUnavailable = false
        previewRevision = UUID()
        if selection == .imported, let importedScript {
            do {
                if let existing = choice(for: source) {
                    selection = existing
                } else {
                    let script = CalendarThemeScript(id: importedScript.id, name: importedScript.name, source: source)
                    try settings.saveThemeScript(script)
                    selection = .saved(script.id)
                }
                drafts[.imported] = nil
                self.importedScript = nil
            } catch {
                self.error = error.localizedDescription
                return
            }
        }
        if request.monthSize != nil {
            beginApplicationPreview(theme)
        }
    }

    private func beginApplicationPreview(_ theme: CalendarCustomTheme) {
        let appearances = [false, true].filter { dark in
            previewItems(for: theme.rules(isDark: dark)).contains { $0.background?.painter != nil }
        }
        advanceApplicationPreview(theme, appearances: appearances)
    }

    private func advanceApplicationPreview(_ theme: CalendarCustomTheme, appearances: [Bool]) {
        if let appearance = appearances.first {
            application = ApplicationPreview(theme: theme, isDark: appearance,
                                             remainingAppearances: Array(appearances.dropFirst()))
        } else {
            application = nil
            save(theme)
        }
    }

    private func applicationPreviewPassed(_ attempt: ApplicationPreview) {
        guard application?.id == attempt.id, source == attempt.theme.source else { return }
        advanceApplicationPreview(attempt.theme, appearances: attempt.remainingAppearances)
    }

    private func previewFailed(_ message: String, source: String, application attempt: ApplicationPreview?, fatal: Bool) {
        guard validation == nil, previewTheme?.source == source, application?.id == attempt?.id else { return }
        application = nil
        if fatal || attempt != nil { previewCanvasUnavailable = true }
        let appearance = attempt.map { $0.isDark ? "深色预览：" : "浅色预览：" } ?? ""
        let message = appearance + message
        previewFailure = message
        if self.source == source {
            error = message
            status = nil
        }
    }

    private func save(_ theme: CalendarCustomTheme) {
        do {
            let existing = choice(for: theme.source)
            let script: CalendarThemeScript?
            if existing == nil, let selectedScript {
                switch selection {
                case .saved:
                    script = CalendarThemeScript(id: selectedScript.id, name: selectedScript.name, source: theme.source)
                default:
                    script = CalendarThemeScript(name: selectedScript.name + "（自定义）", source: theme.source)
                }
            } else {
                script = nil
            }
            try settings.applyCustomTheme(theme, saving: script)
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

    private func cancelPendingWork() {
        validation = nil
        application = nil
    }
}

@MainActor
private final class ThemeScriptEditorController: ObservableObject {
    weak var textView: NSTextView?

    func insert(_ rule: String, before marker: String) -> Bool {
        guard let textView, textView.isEditable, let storage = textView.textStorage else { return false }
        let text = textView.string as NSString
        let markerRange = text.range(of: marker)
        let offset: Int
        if markerRange.location != NSNotFound {
            offset = text.lineRange(for: markerRange).location
        } else {
            offset = textView.selectedRange().location
        }
        guard offset <= text.length else { return false }

        let lineStart = offset == 0 || text.character(at: offset - 1) == 10
        let insertion = lineStart ? rule : "\n" + rule
        let range = NSRange(location: offset, length: 0)
        guard textView.shouldChangeText(in: range, replacementString: insertion) else { return false }
        storage.replaceCharacters(in: range, with: insertion)
        let caret = NSRange(location: offset + insertion.utf16.count, length: 0)
        textView.setSelectedRange(caret)
        textView.didChangeText()
        textView.window?.makeFirstResponder(textView)
        textView.scrollRangeToVisible(caret)
        return true
    }
}

@MainActor
private struct ThemeScriptEditor: NSViewRepresentable {
    @Binding var source: String
    let isEditable: Bool
    let controller: ThemeScriptEditorController

    func makeCoordinator() -> Coordinator { Coordinator(source: $source) }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        guard let textView = scrollView.documentView as? NSTextView else { return scrollView }
        textView.string = source
        textView.delegate = context.coordinator
        textView.isEditable = isEditable
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        textView.textContainerInset = NSSize(width: 4, height: 6)
        textView.setAccessibilityLabel("JavaScript 主题代码")
        controller.textView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        context.coordinator.source = $source
        if textView.isEditable != isEditable { textView.isEditable = isEditable }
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
