import AppKit
import SwiftUI

struct CalendarPopoverView: View {
    private enum ResizeHandle {
        case divider
        case corner(CalendarPopoverLayout.Side)
    }
    private struct ResizeStart {
        let pointer: CGPoint
        let layout: CalendarPopoverLayout
    }
    @ObservedObject var model: CalendarModel
    @ObservedObject var settings: CalendarSettings
    @ObservedObject var playback: CalendarScenePlayback
    let availableSize: CGSize?
    let openSettings: () -> Void
    let openSchedule: (Date) -> Void
    let resize: (CGSize) -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var resizeStart: ResizeStart?
    @State private var resizePreview: CalendarPopoverLayout?
    @State private var isYearPickerOpen = false
    @State private var monthEffectDate: Date?
    @State private var movieFailure: CalendarMovieRequest?
    @AppStorage(CalendarMovieFolder.bookmarkKey) private var movieFolderBookmark = Data()

    private static let gridSpacing: CGFloat = 3
    private static let monthHeaderHeight: CGFloat = 40
    private static let monthHeaderInset: CGFloat = 12
    private let columns = Array(repeating: GridItem(.flexible(), spacing: CalendarPopoverView.gridSpacing), count: 7)
    private var weekdays: [String] {
        (0..<7).map { CalendarDay.weekdayNames[(settings.firstWeekday - 1 + $0) % 7] }
    }
    private var palette: CalendarPalette {
        CalendarPalette(isDark: colorScheme == .dark, theme: settings.theme,
                        typography: settings.customTheme?.typography ?? .system,
                        appearance: settings.customTheme?.appearance,
                        speedLines: settings.customTheme?.rules(isDark: colorScheme == .dark).speedLines)
    }
    private var themeRules: CalendarThemeRules? { settings.customTheme?.rules(isDark: palette.isDark) }
    private var movieRequest: CalendarMovieRequest? {
        playback.presentation?.movieRequest(bookmark: movieFolderBookmark, reduceMotion: reduceMotion)
    }
    private var movieBackdropOpacity: Double? {
        CalendarMovieBackdrop.opacity(settings.movieBackdropPercent, for: movieRequest, failure: movieFailure)
    }
    private var scenePalette: CalendarThemeScene.Palette? { playback.presentation?.scene.palette }
    private var titleGlow: Bool { playback.presentation?.hasCue(.monthTitle, effect: .glow) == true }
    private var buttonGlow: Bool { playback.presentation?.hasCue(.buttons, effect: .glow) == true }

    init(model: CalendarModel, settings: CalendarSettings, playback: CalendarScenePlayback, availableSize: CGSize?,
         openSettings: @escaping () -> Void, openSchedule: @escaping (Date) -> Void,
         resize: @escaping (CGSize) -> Void) {
        self.model = model
        self.settings = settings
        self.playback = playback
        self.availableSize = availableSize
        self.openSettings = openSettings
        self.openSchedule = openSchedule
        self.resize = resize
    }

    var body: some View {
        let layout = resizePreview ?? settings.popoverLayout.fitted(in: availableSize)
        let days = model.days(startingOn: settings.firstWeekday)
        let holidays = settings.holidays
        let years = Set(days.map { CalendarDates.gregorian.component(.year, from: $0.date) })
        let scheduleDays = Dictionary(grouping: model.schedules) { CalendarDates.localDay(at: $0.date) }
        let selectedSchedules = scheduleDays[model.selectedDate] ?? []
        let details = detailsPane(day: days.first { $0.date == model.selectedDate }, holidays: holidays,
                                  schedules: selectedSchedules, width: layout.detailsWidth)
        let instrumentHeight = layout.height < 365 ? CalendarAstronomyInstrument.compactHeight
                                                 : CalendarAstronomyInstrument.regularHeight
        let calendar = calendarGrid(days, holidays: holidays, scheduleDays: scheduleDays, instrumentHeight: instrumentHeight)
            .frame(width: CGFloat(layout.calendarWidth))
        HStack(alignment: .top, spacing: 0) {
            if layout.detailsSide == .left {
                details
                paneDivider(enabled: layout.allowsDragResize)
                calendar
            } else {
                calendar
                paneDivider(enabled: layout.allowsDragResize)
                details
            }
        }
        .padding(CalendarPopoverLayout.outerPadding)
        .frame(width: layout.size.width, height: layout.size.height, alignment: .top)
        .background(palette.background)
        .overlay(alignment: .bottomLeading) {
            if layout.allowsDragResize { cornerHandle(.left, detailsSide: layout.detailsSide) }
        }
        .overlay(alignment: .bottomTrailing) {
            if layout.allowsDragResize { cornerHandle(.right, detailsSide: layout.detailsSide) }
        }
        .overlay(alignment: .topLeading) {
            if isYearPickerOpen {
                let calendarLeading = layout.detailsSide == .left
                    ? CGFloat(layout.detailsWidth) + CalendarPopoverLayout.dividerWidth : 0
                ZStack(alignment: .topLeading) {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { isYearPickerOpen = false }
                        .accessibilityHidden(true)
                    yearDropdown
                        .padding(.leading, CalendarPopoverLayout.outerPadding + calendarLeading + Self.monthHeaderInset)
                        .padding(.top, CalendarPopoverLayout.outerPadding + Self.monthHeaderHeight - 4)
                }
            }
        }
        .onAppear { loadYears(years) }
        .onDisappear { releaseScene(.closed) }
        .onChange(of: years) { loadYears($0) }
        .onChange(of: model.selectedDate) { date in
            if monthEffectDate != date { releaseScene(.dateChanged) }
        }
        .onChange(of: settings.customTheme) { _ in releaseScene(.themeChanged) }
        .onChange(of: colorScheme) { _ in releaseScene(.appearanceChanged) }
        .onChange(of: reduceMotion) { reduced in
            if let scene = playback.presentation?.scene { playback.play(scene, reduceMotion: reduced) }
        }
    }

    private func releaseScene(_ reason: CalendarScenePlayback.Exit) {
        if monthEffectDate != nil { monthEffectDate = nil }
        playback.release(reason)
    }

    private func cornerHandle(_ side: CalendarPopoverLayout.Side, detailsSide: CalendarPopoverLayout.Side) -> some View {
        let pane = side == detailsSide ? "详情栏" : "月历"
        let label = "拖动调整\(pane)宽度和弹窗高度"
        return Image(systemName: "arrow.up.left.and.arrow.down.right")
            .font(.system(size: 9, weight: .medium))
            .foregroundStyle(palette.secondary)
            .scaleEffect(x: side == .left ? -1 : 1, y: 1)
            .frame(width: 24, height: 16)
            .contentShape(Rectangle())
            .gesture(resizeGesture(.corner(side)))
            .accessibilityLabel(Text(label))
            .help(label)
            .padding(2)
    }

    private func detailsPane(day: CalendarDay?, holidays: HolidayCalendar, schedules: [CalendarSchedule], width: Int) -> some View {
        let compact = width < 158
        return ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let day {
                    dateDetail(for: day, holidays: holidays, compact: compact)
                    Divider()
                }

                CalendarCountdownView(holiday: holidays.nextStatutoryDay(from: model.today),
                                      solarTerm: holidays.solarTerms.next(from: model.today), today: model.today,
                                      schedules: model.schedules, palette: palette, showsDates: !compact) {
                    openSchedule(model.selectedDate)
                }

                if !schedules.isEmpty {
                    Divider()
                    daySchedules(schedules)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: CGFloat(width))
    }

    @ViewBuilder
    private func paneDivider(enabled: Bool) -> some View {
        let area = Color.clear.frame(width: CalendarPopoverLayout.dividerWidth).frame(maxHeight: .infinity)
        if enabled {
            area.overlay {
                Capsule().fill(palette.muted.opacity(0.45)).frame(width: 2, height: 24)
            }
            .contentShape(Rectangle())
            .gesture(resizeGesture(.divider))
            .accessibilityLabel("拖动调整两栏比例")
            .help("拖动调整两栏比例")
        } else {
            area.allowsHitTesting(false)
        }
    }

    private func resizeGesture(_ handle: ResizeHandle) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                // NSPopover 会随尺寸重新锚定，使用屏幕坐标以免窗口移动干扰位移。
                let pointer = NSEvent.mouseLocation
                let origin = resizeStart ?? ResizeStart(
                    pointer: CGPoint(x: pointer.x - value.translation.width, y: pointer.y + value.translation.height),
                    layout: settings.popoverLayout.fitted(in: availableSize)
                )
                if resizeStart == nil { resizeStart = origin }
                let horizontal = Int((pointer.x - origin.pointer.x).rounded())
                var next = origin.layout
                switch handle {
                case .divider:
                    let adjustment = origin.layout.detailsSide == .left ? horizontal : -horizontal
                    let delta = min(max(adjustment, CalendarPopoverLayout.minimumDetailsWidth - next.detailsWidth),
                                    next.calendarWidth - CalendarPopoverLayout.minimumCalendarWidth)
                    next.detailsWidth += delta
                    next.calendarWidth -= delta
                case .corner(let side):
                    next = origin.layout.resizingColumn(
                        on: side, widthChange: side == .left ? -horizontal : horizontal,
                        heightChange: Int((origin.pointer.y - pointer.y).rounded()), in: availableSize
                    )
                }
                let previous = resizePreview ?? origin.layout
                guard next != previous else { return }
                resizePreview = next
                if next.size != previous.size { resize(next.size) }
            }
            .onEnded { _ in
                if let resizePreview, resizePreview != resizeStart?.layout { settings.popoverLayout = resizePreview }
                resizePreview = nil
                resizeStart = nil
            }
    }

    private func loadYears(_ years: Set<Int>) {
        Task { await settings.loadCalendarYears(years) }
    }

    private func calendarGrid(_ days: [CalendarDay], holidays: HolidayCalendar,
                              scheduleDays: [Date: [CalendarSchedule]], instrumentHeight: CGFloat) -> some View {
        let panelShape = RoundedRectangle(cornerRadius: 11)
        let gridInset = palette.isLacquer ? CalendarLacquerDecoration.gridInset : 8
        let month = CalendarDates.gregorian.component(.month, from: model.selectedDate)
        return VStack(alignment: .leading, spacing: 0) {
            monthHeader
                .padding(.horizontal, Self.monthHeaderInset)
                .frame(height: Self.monthHeaderHeight)
                .background(movieBackdropOpacity == nil ? (Color(themeHex: scenePalette?.toolbarBackground) ?? palette.toolbar) : .clear)

            if palette.isAstronomy {
                CalendarAstronomyInstrument(lunarDate: LunarDate(date: model.selectedDate),
                                            presentation: playback.presentation, height: instrumentHeight)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
            }
            if palette.isLacquer {
                CalendarLacquerDecoration(placement: .frieze, month: month, presentation: playback.presentation)
                    .frame(height: CalendarLacquerDecoration.friezeHeight)
            }

            weekdayHeader
                .padding(.horizontal, gridInset)
                .frame(height: 20)

            Rectangle()
                .fill(Color(themeHex: scenePalette?.accent)?.opacity(0.32) ?? palette.divider)
                .frame(height: 1)
                .padding(.horizontal, gridInset + 1)

            GeometryReader { geometry in
                let rowHeight = max(1, (geometry.size.height - 5 * Self.gridSpacing) / 6)
                LazyVGrid(columns: columns, spacing: Self.gridSpacing) {
                    ForEach(days) { day in
                        dayCell(day, holidays: holidays, schedules: scheduleDays[day.date] ?? [], height: rowHeight)
                    }
                }
            }
            .padding(.horizontal, gridInset)
            .padding(.top, 3)
            .padding(.bottom, 6)
        }
        .background {
            ZStack {
                CalendarMonthStage(presentation: playback.presentation, containsLocalMovies: themeRules?.containsLocalMovies == true,
                                   request: movieRequest)
                if let lines = palette.speedLines {
                    CalendarRedlineBackdrop(lines: lines)
                }
            }
        }
        .background(palette.surface)
        .environment(\.calendarMoviePlateOpacity, movieBackdropOpacity)
        .onPreferenceChange(CalendarMovieFailureKey.self) { if movieFailure != $0 { movieFailure = $0 } }
        .clipShape(panelShape)
        .overlay {
            if palette.isLacquer {
                CalendarLacquerDecoration(placement: .border, month: month, presentation: playback.presentation)
            } else {
                panelShape.strokeBorder(palette.divider.opacity(0.65)).allowsHitTesting(false)
            }
        }
    }

    private func dayCell(_ day: CalendarDay, holidays: HolidayCalendar, schedules: [CalendarSchedule],
                         height: CGFloat) -> some View {
        let date = day.date
        let solarTerm = holidays.solarTerms.name(on: date)
        let holiday = holidays[date]
        let statutoryName = holidays.statutoryOccasion(on: date)?.name
        let festival = day.festival(solarTerm: solarTerm)
        let rules = day.isCurrentMonth ? themeRules : nil
        let festivals: [String: CalendarThemeRules.OccasionStyle] = rules?.festivalStyles(for: day, festival: festival) ?? [:]
        let extraName = festivals.keys.sorted().first { festivals[$0]?.subtitleColor != nil }
        let foreignName = settings.showForeignFestivals ? day.foreignFestivalName : nil
        let name = festival == .springFestivalEve
            ? Festival.springFestivalEve.name
            : statutoryName ?? festival?.name ?? solarTerm ?? extraName ?? foreignName
        let festivalColor = occasionNames(name).compactMap { festivals[$0]?.subtitleColor }.first
        let dotColor = schedules.compactMap { rules?.scheduleRule(for: $0)?.dotColor }.first
        let cellStyle = rules?.cellStyle(for: day, solarTerm: solarTerm, schedules: schedules)
        let cell = CalendarDayCell(
            day: day, isToday: date == model.today, isSelected: date == model.selectedDate,
            holiday: holiday, statutoryName: statutoryName, festival: festival, solarTerm: solarTerm,
            foreignName: foreignName, hasSchedule: !schedules.isEmpty, customStyle: cellStyle, occasionName: name,
            customSubtitleColor: Color(themeHex: festivalColor ?? cellStyle?.subtitleColor),
            scheduleDotColor: Color(themeHex: dotColor), height: height, palette: palette,
            scenePalette: scenePalette, pulse: date == model.selectedDate &&
                playback.presentation?.hasCue(.selectedDate, effect: .pulse) == true,
            subtitleVisible: date == model.selectedDate ? playback.presentation?.selectedDateLabelVisible : nil,
            action: {
                if let scene = themeRules?.scene(for: day, solarTerm: solarTerm) {
                    if scene.localVideo != nil, monthEffectDate == date,
                       playback.presentation?.scene == scene { return }
                    monthEffectDate = date
                    model.select(date)
                    playback.play(scene, reduceMotion: reduceMotion)
                } else {
                    if monthEffectDate != nil || playback.presentation != nil { releaseScene(.dateChanged) }
                    model.select(date)
                }
            }
        )

        return cell.contextMenu {
            Button {
                openSchedule(date)
            } label: {
                Label("添加日程…", systemImage: "calendar.badge.plus")
            }
        }
    }

    private var monthHeader: some View {
        HStack(spacing: 5) {
            yearPicker

            Spacer(minLength: 4)

            HStack(spacing: 8) {
                monthArrow("chevron.left", label: "上个月", offset: -1)
                Text(model.monthDayTitle)
                    .font(.system(size: 15, weight: .semibold, design: palette.typography.numberDesign))
                    .monospacedDigit()
                    .tracking(scenePalette?.selectedDateBackground == nil ? 0 : 1)
                    .foregroundStyle(Color(themeHex: scenePalette?.monthTitle) ?? palette.primary)
                    .shadow(color: titleGlow ? (Color(themeHex: scenePalette?.accent) ?? .clear) : .clear, radius: 7)
                    .animation(.easeOut(duration: 0.16), value: titleGlow)
                    .fixedSize()
                    .calendarMovieHeading(scenePalette)
                    .accessibilityAddTraits(.isHeader)
                monthArrow("chevron.right", label: "下个月", offset: 1)
            }

            Spacer(minLength: 4)

            Button {
                releaseScene(.dateChanged)
                model.goToToday()
            } label: {
                Text("回今天")
                    .font(palette.typography.captionFont(size: 12, weight: .medium))
                    .foregroundStyle(Color(themeHex: scenePalette?.buttonForeground) ?? palette.secondary)
                    .frame(height: 16)
            }
            .calendarSceneButton(scenePalette, glow: buttonGlow, bordered: true)
            .accessibilityLabel("返回今天")
            .help("返回今天")

            Button(action: openSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color(themeHex: scenePalette?.buttonForeground) ?? palette.secondary)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .calendarSceneButton(scenePalette, glow: buttonGlow)
            .accessibilityLabel("设置")
            .help("设置")
        }
    }

    private var yearPicker: some View {
        let shape = RoundedRectangle(cornerRadius: 6)
        return Button {
            isYearPickerOpen.toggle()
        } label: {
            HStack(spacing: 6) {
                Text("\(String(model.selectedYear))年")
                    .font(.system(size: 14, weight: .semibold, design: palette.typography.numberDesign))
                    .monospacedDigit()
                    .foregroundStyle(Color(themeHex: scenePalette?.buttonForeground) ?? palette.primary)
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Color(themeHex: scenePalette?.buttonForeground) ?? palette.secondary)
            }
            .padding(.horizontal, 8)
            .frame(height: 24)
            .shadow(color: (Color(themeHex: scenePalette?.buttonBackground) ?? .clear).opacity(1 - (movieBackdropOpacity ?? 1)), radius: 1)
            .background((Color(themeHex: scenePalette?.buttonBackground) ?? palette.surface.opacity(0.75))
                .opacity(movieBackdropOpacity == nil ? 1 : (isYearPickerOpen ? 0.12 : 0)), in: shape)
            .overlay {
                if movieBackdropOpacity == nil || isYearPickerOpen || buttonGlow {
                    shape.strokeBorder(Color(themeHex: scenePalette?.accent)?.opacity(buttonGlow ? 0.96 : 0.32) ?? palette.divider)
                }
            }
            .shadow(color: buttonGlow ? (Color(themeHex: scenePalette?.accent)?.opacity(0.56) ?? .clear) : .clear, radius: 4)
            .animation(.easeOut(duration: 0.16), value: buttonGlow)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel("选择年份")
        .accessibilityValue(Text(String(model.selectedYear)))
        .help("选择年份")
    }

    private var yearDropdown: some View {
        let supported = SolarTerms.supportedYears
        let selectedYear = model.selectedYear
        let years = min(supported.lowerBound, selectedYear)...max(supported.upperBound, selectedYear)
        let rowHeight: CGFloat = 25
        let shape = RoundedRectangle(cornerRadius: 8)

        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(years.reversed()), id: \.self) { year in
                        let isSelected = year == selectedYear
                        Button {
                            isYearPickerOpen = false
                            guard !isSelected else { return }
                            releaseScene(.monthChanged)
                            model.goToYear(year)
                            Task { _ = try? await settings.refreshDefaultHolidays(force: false, years: [year]) }
                        } label: {
                            HStack {
                                Text("\(String(year))年").monospacedDigit()
                                Spacer(minLength: 8)
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 9, weight: .semibold))
                                        .accessibilityHidden(true)
                                }
                            }
                            .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                            .foregroundStyle(palette.primary)
                            .padding(.horizontal, 8)
                            .frame(height: rowHeight)
                            .background(isSelected ? palette.toolbar : Color.clear, in: RoundedRectangle(cornerRadius: 4))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                        .id(year)
                    }
                }
            }
            .frame(width: 104, height: 7 * rowHeight)
            .onAppear { proxy.scrollTo(selectedYear, anchor: .center) }
        }
        .padding(4)
        .background(palette.surface, in: shape)
        .overlay { shape.strokeBorder(palette.divider) }
        .shadow(color: .black.opacity(0.16), radius: 6, y: 3)
    }

    private func monthArrow(_ symbol: String, label: String, offset: Int) -> some View {
        Button {
            releaseScene(.monthChanged)
            model.moveMonth(by: offset)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color(themeHex: scenePalette?.buttonForeground) ?? palette.secondary)
                .frame(width: 11, height: 16)
        }
        .calendarSceneButton(scenePalette, glow: buttonGlow, bordered: true)
        .accessibilityLabel(Text(label))
        .help(label)
    }

    private var weekdayHeader: some View {
        HStack(spacing: Self.gridSpacing) {
            ForEach(weekdays, id: \.self) { weekday in
                Text("周\(weekday)")
                    .font(palette.typography.captionFont(size: 11, weight: .medium))
                    .foregroundStyle(weekday == "六" || weekday == "日"
                                     ? (Color(themeHex: scenePalette?.weekendNumber ?? scenePalette?.daySubtitle) ?? palette.weekend)
                                     : (Color(themeHex: scenePalette?.daySubtitle) ?? palette.secondary))
                    .calendarSceneDateBackground(scenePalette)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }

    private func dateDetail(for day: CalendarDay, holidays: HolidayCalendar, compact: Bool) -> some View {
        let solarTerm = holidays.solarTerms.name(on: day.date)
        let holiday = holidays[day.date]
        let festival = day.festival(solarTerm: solarTerm)
        let isToday = day.date == model.today
        let year = CalendarDates.gregorian.component(.year, from: day.date)
        let missing = [holidays.covers(day.date) ? nil : "调休未收录",
                       holidays.solarTerms.years.contains(year) ? nil : "节气未收录"].compactMap { $0 }
        return VStack(alignment: .leading, spacing: 5) {
            if compact {
                Text("\(day.month)月\(day.day)日 · 周\(day.weekdayName)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(palette.primary)
                Text(lunarDescription(day.lunarDate))
                    .font(.system(size: 12))
                    .foregroundStyle(palette.secondary)
            } else {
                HStack(spacing: 8) {
                    Text("\(day.day)")
                        .font(.system(size: 30, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(isToday ? palette.todayText : palette.primary)
                        .frame(width: 42, height: 44)
                        .background(isToday ? palette.today : palette.surface, in: RoundedRectangle(cornerRadius: 8))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(day.month)月 · 星期\(day.weekdayName)")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(palette.primary)
                            .accessibilityLabel("\(day.month)月\(day.day)日，星期\(day.weekdayName)")
                        Text(lunarDescription(day.lunarDate))
                            .font(.system(size: 12))
                            .foregroundStyle(palette.secondary)
                    }
                }
            }

            occasionBadges(for: day, holiday: holiday, festival: festival, solarTerm: solarTerm)

            if !missing.isEmpty {
                Text(missing.joined(separator: " · "))
                    .font(.system(size: 11))
                    .foregroundStyle(palette.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func occasionBadges(for day: CalendarDay, holiday: HolidayDay?, festival: Festival?, solarTerm: String?) -> some View {
        let styles: [String: CalendarThemeRules.OccasionStyle] = themeRules?.festivalStyles(for: day, festival: festival) ?? [:]
        let holidayNames = occasionNames(holiday?.name)
        let extraFestivals = styles.keys.sorted().filter {
            $0 != festival?.name && !holidayNames.contains($0) && styles[$0]?.badge != nil
        }
        let foreignName = settings.showForeignFestivals ? day.foreignFestivalName : nil
        if holiday != nil || festival != nil || solarTerm != nil || !extraFestivals.isEmpty || foreignName != nil {
            HStack(spacing: 5) {
                if let holiday {
                    let status = holiday.isOffDay ? "休" : "班"
                    let style = holidayNames.compactMap { styles[$0]?.badge }.first
                    detailBadge("\(holiday.name) · \(status)", symbol: holiday.isOffDay ? "flag.fill" : "briefcase",
                                color: palette.holiday(holiday), style: style)
                }
                if let festival, festival.name != holiday?.name {
                    detailBadge(festival.name, symbol: festival.symbol, color: palette.festival(festival),
                                style: styles[festival.name]?.badge)
                }
                ForEach(extraFestivals, id: \.self) { name in
                    detailBadge(name, symbol: "flag.fill", color: palette.weekend, style: styles[name]?.badge)
                }
                if let foreignName, !holidayNames.contains(foreignName), !extraFestivals.contains(foreignName) {
                    detailBadge(foreignName, symbol: "globe", color: palette.weekend, style: nil)
                }
                if let solarTerm {
                    detailBadge(solarTerm, symbol: "leaf", color: palette.solarTerm,
                                style: themeRules?.solarTermStyle(named: solarTerm)?.badge)
                }
            }
        }
    }

    private func occasionNames(_ name: String?) -> [String] {
        name?.split(separator: "、").map { String($0).trimmingCharacters(in: .whitespaces) } ?? []
    }

    private func daySchedules(_ schedules: [CalendarSchedule]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("当天日程")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(palette.primary)
                .accessibilityAddTraits(.isHeader)

            LazyVStack(spacing: 0) {
                ForEach(schedules) { schedule in
                    let style = themeRules?.scheduleRule(for: schedule)?.row
                    let titleColor = Color(themeHex: style?.titleColor) ?? palette.primary
                    HStack(spacing: 8) {
                        Text(schedule.date.formatted(.dateTime.hour().minute().locale(Locale(identifier: "zh_CN"))))
                            .foregroundStyle(palette.secondary)
                            .monospacedDigit()
                            .fixedSize()
                        if let icon = style?.icon {
                            Image(systemName: icon)
                                .foregroundStyle(titleColor)
                                .accessibilityHidden(true)
                        }
                        Text(schedule.displayTitle)
                            .foregroundStyle(titleColor)
                            .lineLimit(1)
                            .help(schedule.displayTitle)
                        Spacer(minLength: 0)
                    }
                    .font(.system(size: 13))
                    .foregroundStyle(palette.primary)
                    .frame(height: 20)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func lunarDescription(_ lunar: LunarDate?) -> String {
        guard let lunar else { return "农历日期不可用" }
        let description = "农历\(lunar.monthName)\(lunar.dayName)"
        return lunar.zodiac.map { "\(description) · \($0)年" } ?? description
    }

    private func detailBadge(_ text: String, symbol: String, color: Color, style: CalendarThemeRules.BadgeStyle?) -> some View {
        let tint = Color(themeHex: style?.color) ?? color
        return Label(text, systemImage: style?.icon ?? symbol)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(tint)
            .lineLimit(1)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(tint.opacity(0.14), in: Capsule())
    }
}

private struct CalendarDayCell: View {
    let day: CalendarDay
    let isToday: Bool
    let isSelected: Bool
    let holiday: HolidayDay?
    let statutoryName: String?
    let festival: Festival?
    let solarTerm: String?
    let foreignName: String?
    let hasSchedule: Bool
    let customStyle: CalendarThemeRules.CellStyle?
    let occasionName: String?
    let customSubtitleColor: Color?
    let scheduleDotColor: Color?
    let height: CGFloat
    let palette: CalendarPalette
    let scenePalette: CalendarThemeScene.Palette?
    let pulse: Bool
    let subtitleVisible: Bool?
    let action: () -> Void

    @State private var isHovered = false
    @Environment(\.calendarMoviePlateOpacity) private var movieOpacity

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 7) }
    private var festivalColor: Color? { festival.map(palette.festival) }
    private var selectedDateBackground: Color? {
        isSelected ? Color(themeHex: scenePalette?.selectedDateBackground) : nil
    }
    private var compactDate: Bool { (palette.isAstronomy || palette.isLacquer) && height < 35 }

    var body: some View {
        Button(action: action) {
            VStack(spacing: compactDate ? 1 : 2) {
                Text("\(day.day)")
                    .font(.system(size: compactDate ? 15 : 18,
                                  weight: isToday || isSelected ? .semibold : palette.typography.numberWeight,
                                  design: palette.typography.numberDesign))
                    .monospacedDigit()
                    .foregroundStyle(dayColor)
                    .scaleEffect(pulse ? 1.12 : 1)
                    .animation(.easeOut(duration: 0.16), value: pulse)
                Text(occasionName ?? day.lunarDate?.gridLabel ?? "—")
                    .font(palette.typography.captionFont(size: compactDate ? 9 : 11, weight: subtitleWeight))
                    .tracking(selectedDateBackground == nil ? 0 : 1)
                    .foregroundStyle(subtitleColor)
                    .lineLimit(1)
                    .calendarSceneDateLabel(visible: subtitleVisible)
            }
            .calendarSceneDateBackground(isToday ? nil : scenePalette)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(highlight, in: shape)
            .overlay {
                if isSelected {
                    shape.strokeBorder(selectionBorder, lineWidth: selectedDateBackground == nil ? 1 : 1.4)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .topTrailing) {
                if let holiday {
                    Text(holiday.isOffDay ? "休" : "班")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(holidayColor(holiday))
                        .padding(3)
                }
            }
            .overlay(alignment: .topLeading) {
                if hasSchedule {
                    Circle().fill(scheduleDotColor ?? (selectedDateBackground != nil ? subtitleColor : (isToday ? palette.todayText : palette.selection)))
                        .frame(width: 4, height: 4)
                        .padding(4)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if scenePalette == nil, !isToday, let symbol = customStyle?.symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 7, weight: .semibold))
                        .foregroundStyle(dayColor.opacity(0.72))
                        .padding(3)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel(Text(accessibilityDescription))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var dayColor: Color {
        if selectedDateBackground != nil, let color = Color(themeHex: scenePalette?.monthTitle) { return color }
        if isToday { return palette.todayText }
        if let scenePalette, let number = Color(themeHex: scenePalette.dayNumber) {
            if !day.isCurrentMonth { return number.opacity(0.58) }
            if day.isWeekend || holiday?.isOffDay == true {
                return Color(themeHex: scenePalette.weekendNumber) ?? number
            }
            return number
        }
        if !day.isCurrentMonth { return palette.muted }
        if let themeNumber = Color(themeHex: customStyle?.numberColor) { return themeNumber }
        if let holiday { return holiday.isOffDay ? palette.holiday(holiday) : palette.primary }
        return day.isWeekend ? palette.weekend : palette.primary
    }

    private var subtitleColor: Color {
        if selectedDateBackground != nil, let color = Color(themeHex: scenePalette?.accent) { return color }
        if isToday { return palette.todaySubtitle }
        if let color = Color(themeHex: scenePalette?.daySubtitle) {
            return day.isCurrentMonth ? color : color.opacity(0.56)
        }
        if let customSubtitleColor { return customSubtitleColor }
        if !day.isCurrentMonth { return palette.muted }
        if let festivalColor { return festivalColor }
        if statutoryName != nil, let holiday { return palette.holiday(holiday) }
        return solarTerm == nil ? palette.secondary : palette.solarTerm
    }

    private var highlight: Color {
        if let selectedDateBackground { return selectedDateBackground.opacity(isToday ? 1 : (movieOpacity ?? 1)) }
        if isToday { return palette.today }
        if let scenePalette {
            let accent = Color(themeHex: scenePalette.accent) ?? palette.selection
            if isSelected { return accent.opacity(0.19) }
            if isHovered { return accent.opacity(0.10) }
            return .clear
        }
        if let color = Color(themeHex: customStyle?.background) { return color }
        if isSelected { return palette.selection.opacity(palette.isDark ? 0.16 : 0.09) }
        if isHovered { return palette.primary.opacity(0.06) }
        guard day.isCurrentMonth else { return .clear }
        if let festivalColor { return festivalColor.opacity(palette.isDark ? 0.16 : 0.075) }
        if statutoryName != nil, let holiday { return palette.holiday(holiday).opacity(palette.isDark ? 0.14 : 0.065) }
        return solarTerm == nil ? .clear : palette.solarTerm.opacity(palette.isDark ? 0.11 : 0.045)
    }

    private var subtitleWeight: Font.Weight {
        if selectedDateBackground != nil { return .semibold }
        return occasionName == nil ? .regular : .medium
    }

    private var selectionBorder: Color {
        if isToday, selectedDateBackground == nil { return palette.todayText.opacity(0.4) }
        return Color(themeHex: scenePalette?.accent) ?? palette.selection
    }

    private func holidayColor(_ holiday: HolidayDay) -> Color {
        if selectedDateBackground != nil { return subtitleColor }
        if isToday { return palette.todayText }
        return Color(themeHex: scenePalette?.weekendNumber ?? scenePalette?.daySubtitle) ?? palette.holiday(holiday)
    }

    private var accessibilityDescription: String {
        var description = "\(day.month)月\(day.day)日，星期\(day.weekdayName)"
        if isToday { description += "，今天" }
        if let lunarDate = day.lunarDate { description += "，农历\(lunarDate.monthName)\(lunarDate.dayName)" }
        if let festival { description += "，\(festival.name)" }
        if let solarTerm { description += "，\(solarTerm)" }
        if let foreignName, holiday?.name != foreignName { description += "，\(foreignName)" }
        if let holiday { description += holiday.isOffDay ? "，\(holiday.name)放假" : "，\(holiday.name)调休上班" }
        if hasSchedule { description += "，有日程" }
        return description
    }
}

struct CalendarPalette {
    let isDark: Bool
    let theme: CalendarTheme
    let typography: CalendarThemeTypography
    let appearance: CalendarCustomTheme.Appearance?
    let speedLines: CalendarThemeRules.SpeedLines?

    var isAstronomy: Bool { appearance == .astronomy }
    var isLacquer: Bool { appearance == .lacquer }

    var background: Color {
        if isLacquer { return color(0x271A21, 0x100D13) }
        return isAstronomy ? color(0x19283A, 0x0D1624) : color(0xF4F5F6, 0x23252A)
    }
    var surface: Color {
        if isLacquer { return color(0x302029, 0x1B131D) }
        if let color = Color(themeHex: speedLines?.surface) { return color }
        return isAstronomy ? color(0x1C2C41, 0x111D2E) : color(0xFFFFFF, 0x2B2D32)
    }
    var toolbar: Color {
        if isLacquer { return color(0x592733, 0x401D2B) }
        if let stripe = Color(themeHex: speedLines?.stripe) { return stripe.opacity(isDark ? 0.19 : 0.10) }
        return isAstronomy ? color(0x2D425C, 0x21354E) : theme.fill.opacity(isDark ? 0.10 : 0.13)
    }
    var divider: Color {
        if isLacquer { return Color(hex: 0x89674F) }
        return isAstronomy ? color(0x6A6A69, 0x5E584E) : color(0xDCDFE4, 0x41444C)
    }
    var primary: Color {
        if isLacquer { return Color(hex: 0xFFF0DB) }
        return isAstronomy ? Color(hex: 0xF7EED9) : color(0x303640, 0xF2F3F6)
    }
    var secondary: Color {
        if isLacquer { return Color(hex: 0xD4B9B5) }
        return isAstronomy ? Color(hex: 0xB1C4D6) : color(0x616976, 0xB9C0CA)
    }
    var muted: Color {
        if isLacquer { return Color(hex: 0xAD9197) }
        return isAstronomy ? Color(hex: 0x8499AF) : color(0x707884, 0x9DA5B3)
    }
    var weekend: Color {
        if isLacquer { return Color(hex: 0xF1BE89) }
        return isAstronomy ? Color(hex: 0xE8BD80) : color(0xB73E38, 0xFF918B)
    }
    var selection: Color {
        if isLacquer { return Color(hex: 0xE8BA79) }
        if let stripe = Color(themeHex: speedLines?.stripe) { return stripe }
        return isAstronomy ? Color(hex: 0xD8AD73) : (isDark ? theme.fill : theme.outline)
    }
    var today: Color {
        if isLacquer { return Color(hex: 0xEBC697) }
        if let highlight = Color(themeHex: speedLines?.highlight) { return highlight }
        return isAstronomy ? Color(hex: 0xE3C594) : theme.fill
    }
    var todayText: Color { Color(hex: 0x24242A) }
    var todaySubtitle: Color { Color(hex: 0x47404A) }
    var solarTerm: Color {
        if isLacquer { return Color(hex: 0x9CCAC1) }
        return isAstronomy ? Color(hex: 0x9ACFC8) : color(0x287153, 0x8AD0AA)
    }

    func holiday(_ holiday: HolidayDay) -> Color {
        if isLacquer { return holiday.isOffDay ? weekend : solarTerm }
        if isAstronomy { return holiday.isOffDay ? weekend : Color(hex: 0xABCFF4) }
        return holiday.isOffDay ? weekend : color(0x286799, 0x9ABFF0)
    }

    func festival(_ festival: Festival) -> Color {
        if isAstronomy || isLacquer { return weekend }
        switch festival {
        case .springFestival, .springFestivalEve, .lanternFestival: return color(0xAD3733, 0xFF9B93)
        case .dragonBoatFestival, .qingming: return color(0x276C51, 0x82CBA9)
        case .midAutumnFestival: return color(0x8C5A19, 0xEBC47A)
        }
    }

    private func color(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(hex: isDark ? dark : light)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
