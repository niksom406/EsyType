import EsyTypeCore
import SwiftUI

struct MainWindowView: View {
    /// The sidebar, as in the Windows design: Dictation, EsyMeet, Insights; "Your words"; Settings at the bottom.
    enum Destination: String, CaseIterable, Identifiable {
        case dictation, meet, insights, history, dictionary, snippets, style, scratchpad, help, settings
        var id: Self { self }

        static let groups: [(title: String?, items: [Destination])] = [
            (nil, [.dictation, .meet, .insights]),
            ("Your words", [.history, .dictionary, .snippets, .style, .scratchpad]),
            (nil, [.help, .settings]),
        ]

        var title: String {
            switch self {
            case .dictation: "Dictation"
            case .meet: "EsyMeet"
            case .insights: "Insights"
            case .history: "History"
            case .dictionary: "Dictionary"
            case .snippets: "Snippets"
            case .style: "Style"
            case .scratchpad: "Scratchpad"
            case .help: "Help & contact"
            case .settings: "Settings"
            }
        }

        var symbol: String {
            switch self {
            case .dictation: "mic"
            case .meet: "person.2.wave.2"
            case .insights: "chart.bar"
            case .history: "clock.arrow.circlepath"
            case .dictionary: "character.book.closed"
            case .snippets: "text.badge.plus"
            case .style: "textformat"
            case .scratchpad: "square.and.pencil"
            case .help: "questionmark.circle"
            case .settings: "gearshape"
            }
        }
    }

    let models: ModelLibrary
    let history: HistoryModel
    let dictionary: DictionaryModel
    let snippets: SnippetModel
    let insights: InsightsModel
    let permissions: Permissions
    let settings: SettingsPresenter
    let meeting: MeetingModel
    @AppStorage(Pref.modelID) private var modelID = "" // redraws the engine line when Settings changes the model
    @AppStorage("mainWindowSection") private var remembered = Destination.dictation.rawValue
    @State private var selection: Destination?
    @State private var notes = NotesModel()
    @State private var calendar = CalendarConnection()
    @AppStorage("sidebarCollapsed") private var collapsed = false // Hide sidebar: icons only (Windows, 10 Dec 2026)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Rectangle().fill(Brand.hairline).frame(width: 1)
            ScrollView {
                Group {
                    switch selection ?? .dictation {
                    case .dictation, .settings, .help:
                        DictationHome(models: models, permissions: permissions, insights: insights, history: history,
                                      dictionary: dictionary, snippets: snippets) { select($0) }
                    case .meet: EsyMeetPage(meeting: meeting)
                    case .insights: InsightsView(insights: insights, meetings: meeting.pastTotal)
                    case .history: HistoryView(history: history) { settings.open(.privacy) }
                    case .dictionary: DictionaryPage(model: dictionary)
                    case .snippets: SnippetsView(model: snippets)
                    case .style: StylePage(history: history)
                    case .scratchpad: ScratchpadView(notes: notes)
                    }
                }
                .frame(maxWidth: 1240, alignment: .leading) // grows with the window, readable on very wide screens
                .padding(.horizontal, 40).padding(.top, 44).padding(.bottom, 30)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(selection) // each page starts at the top
        }
        .foregroundStyle(Brand.ink)
        .tint(Brand.accent)
        .accessibilityHidden(settings.isOpen) // Settings is modal: VoiceOver and the keyboard stay in it
        .disabled(settings.isOpen)
        .overlay { settingsPanel }
        .onAppear { selection = Destination(rawValue: remembered).flatMap { $0 == .settings || $0 == .help ? nil : $0 } ?? .dictation }
    }

    /// Settings floats over the window, smaller than it; a click anywhere outside it, or Esc, closes it.
    @ViewBuilder private var settingsPanel: some View {
        if settings.isOpen {
            GeometryReader { geo in
                ZStack {
                    Color.black.opacity(0.45).contentShape(Rectangle())
                        .onTapGesture { settings.close() }
                        .accessibilityLabel("Close Settings").accessibilityAddTraits(.isButton)
                        .accessibilityAction { settings.close() }
                    SettingsView(permissions: permissions, models: models, history: history, calendar: calendar, deleteAllData: deleteAllData)
                        .frame(width: min(geo.size.width * 0.82, 1040), height: min(geo.size.height * 0.86, 760))
                        .background(Brand.surface, in: RoundedRectangle(cornerRadius: 20))
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Brand.hairlineStrong))
                        .shadow(color: .black.opacity(0.35), radius: 40, y: 16)
                    Button("Close Settings") { settings.close() }.keyboardShortcut(.cancelAction).hidden()
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .ignoresSafeArea()
            .transition(.opacity)
        }
    }

    /// The Windows sidebar: wordmark, three primary pages, "Your words", Settings at the bottom, engine status.
    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                if !collapsed {
                    Text("EsyType.").font(.esyDisplay(25)).tracking(-0.25).fixedSize()
                        .accessibilityLabel("EsyType").accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                }
                Button {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.26)) { collapsed.toggle() }
                } label: {
                    Image(systemName: "sidebar.left").font(.system(size: 15)).foregroundStyle(Brand.inkSecondary)
                        .frame(width: 32, height: 32).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(collapsed ? "Show sidebar" : "Hide sidebar")
                .accessibilityLabel(collapsed ? "Show sidebar" : "Hide sidebar")
            }
            .padding(.leading, collapsed ? 4 : 12).padding(.bottom, 18)
            ForEach(Destination.groups.indices, id: \.self) { index in
                let group = Destination.groups[index]
                if group.items.contains(.settings) { Spacer(minLength: 12) }
                if let title = group.title {
                    if collapsed {
                        Rectangle().fill(Brand.hairline).frame(height: 1).padding(.vertical, 12).padding(.horizontal, 8)
                    } else {
                        Text(title).font(.esy(12.5, .medium)).foregroundStyle(Brand.inkTertiary)
                            .padding(.horizontal, 12).padding(.top, 16).padding(.bottom, 8)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                ForEach(group.items) { item in navRow(item) }
            }
            Button { settings.open(.models) } label: {
                // The old green pill, refined (Windows 0.11.0): glass capsule, a soft green dot, the text in ink.
                HStack(spacing: 8) {
                    Circle().fill(Brand.success).frame(width: 8, height: 8)
                        .background(Circle().fill(Brand.success.opacity(0.18)).padding(-3))
                    if !collapsed { Text(engineSummary).font(.esy(12.5)).foregroundStyle(Brand.inkSecondary).fixedSize() }
                }
                .padding(.leading, 12).padding(.trailing, collapsed ? 12 : 14).frame(height: 32)
                .esyGlass(in: Capsule())
            }
            .buttonStyle(.plain)
            .help(engineSummary)
            .accessibilityLabel(engineSummary)
            .accessibilityHint("Opens Settings, Models")
            .padding(.top, 10).padding(.leading, 4)
        }
        .padding(.top, 40).padding(.horizontal, 12).padding(.bottom, 14) // room for the window buttons
        .frame(width: collapsed ? 76 : 240)
        .clipped()
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Brand.sidebar.opacity(0.35)) // the window's glass shows through, as on Windows
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.downArrow) { move(1) }
        .onKeyPress(.upArrow) { move(-1) }
    }

    private func navRow(_ item: Destination) -> some View {
        let on = (selection ?? .dictation) == item && item != .settings && item != .help
        return Button { select(item) } label: {
            HStack(spacing: 12) {
                Image(systemName: item.symbol).font(.system(size: 17, weight: on ? .medium : .regular)).frame(width: 20)
                    .foregroundStyle(on ? AnyShapeStyle(LinearGradient(colors: [Brand.markAmber, Brand.markMid, Brand.markBlue], startPoint: .top, endPoint: .bottom))
                                     : AnyShapeStyle(Brand.inkSecondary)) // the selected page's icon, lit by the wave
                if !collapsed {
                    Text(item.title).font(.esy(15, on ? .medium : .regular)).fixedSize()
                        .foregroundStyle(on ? Brand.ink : Brand.inkSecondary)
                    Spacer(minLength: 0)
                }
                if item == .meet, meeting.state == .recording {
                    Circle().fill(Brand.recording).frame(width: 8, height: 8).accessibilityLabel("recording")
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 40)
            .background(on ? Brand.accentSoft : .clear, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(on ? Brand.hairline : .clear))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .help(collapsed ? item.title : "")
        .accessibilityLabel(item.title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func deleteAllData() {
        history.clearAll()
        insights.clear()
        dictionary.change { $0.deleteAll() }
        snippets.change { $0.deleteAll() }
        notes.deleteAll()
        meeting.deleteAllPast()
        ProblemLog.shared.clear()
    }

    private func select(_ item: Destination) {
        if item == .settings { return settings.open() } // a panel over the page: stay where we were
        if item == .help { return settings.open(.help) }
        selection = item
        remembered = item.rawValue
    }

    private func move(_ step: Int) -> KeyPress.Result {
        let pages = Destination.allCases.filter { $0 != .settings && $0 != .help }
        guard let index = pages.firstIndex(of: selection ?? .dictation) else { return .ignored }
        select(pages[(index + step + pages.count) % pages.count])
        return .handled
    }

    /// "Local · Small · Metal", like the Windows sidebar's engine line.
    private var engineSummary: String {
        _ = modelID // `activeModel` reads the preference itself, which SwiftUI can't see
        let model = models.activeModel.map { $0.name.replacingOccurrences(of: "Whisper ", with: "") } ?? "no model"
        let engine = HardwareDetector.current().isAppleSilicon ? "Metal" : "\(HardwareDetector.physicalCores) threads"
        return "Local · \(model) · \(engine)"
    }
}

struct PageTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.esyDisplay(40)).tracking(-1).accessibilityAddTraits(.isHeader) }
}

/// The Dictation home: a welcome, an animated hero, your numbers, and recent dictations by day.
private struct DictationHome: View {
    let models: ModelLibrary
    let permissions: Permissions
    let insights: InsightsModel
    let history: HistoryModel
    let dictionary: DictionaryModel
    let snippets: SnippetModel
    let open: (MainWindowView.Destination) -> Void
    @AppStorage(Pref.userName) private var userName = ""
    @AppStorage(Pref.holdKey) private var holdKey = HoldKey.rightOption
    @AppStorage(Pref.toggleShortcut) private var toggle = ToggleShortcut.controlOptionSpace
    @AppStorage(Pref.historyDays) private var historyDays = 30
    @AppStorage(Pref.typingWPM) private var typingWPM = 40.0

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Text(welcome).font(.esyDisplay(40)).accessibilityAddTraits(.isHeader)
                Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide))).font(.esy(14)).foregroundStyle(Brand.inkSecondary)
            }

            if let version = Updates.shared.offered {
                HStack(spacing: 10) {
                    Text("EsyType \(version) is available").font(.esy(14, .semibold))
                    Spacer()
                    PillButton(title: "What’s new") { Updates.shared.whatsNew() }
                    PillButton(title: "Not now") { Updates.shared.dismiss() }
                    AccentButton(title: "Download") { Updates.shared.download() }
                }
                .esyCard()
            }

            // Permissions are tied to the app's signature, so they can silently go missing after an update.
            let needsHold = holdKey != .off && !permissions.inputMonitoring
            if permissions.microphone != .allowed || !permissions.accessibility || needsHold {
                VStack(alignment: .leading, spacing: 10) {
                    Text("EsyType needs your permission").font(.esy(16, .semibold))
                    Text("If System Settings already shows EsyType switched on, select it, remove it with –, then allow it again here.")
                        .font(.esy(12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if permissions.microphone != .allowed {
                        PermissionRow(title: "Microphone", detail: "Needed to hear you",
                                      granted: false, action: { Task { await permissions.requestMicrophone() } })
                    }
                    if !permissions.accessibility {
                        PermissionRow(title: "Accessibility", detail: "Needed to type into your apps (otherwise text is copied)",
                                      granted: false, action: permissions.requestAccessibility)
                    }
                    if needsHold {
                        PermissionRow(title: "Input Monitoring", detail: "Needed for holding \(holdKey.keyCap ?? "the key") to talk",
                                      granted: false, action: permissions.requestInputMonitoring)
                    }
                }
                .esyCard()
                .task {
                    while !Task.isCancelled {
                        permissions.refresh()
                        try? await Task.sleep(for: .seconds(1))
                    }
                }
            }

            HStack(alignment: .top, spacing: 22) { // the numbers stay on the right at every window size
                hero
                numbers.frame(width: 280)
            }
            .fixedSize(horizontal: false, vertical: true) // both cards as tall as the taller one (Windows 0.13)
            recent
        }
    }

    private var welcome: String {
        let first = userName.split(separator: " ").first.map(String.init) ?? ""
        return first.isEmpty ? "Welcome back" : "Welcome back, \(first)"
    }

    private var shortcutLine: String {
        let hold = holdKey.keyCap.map { "Hold \($0) in any app and speak." }
        let press = toggle.keyCap.map { "Or press \($0) to start and stop." }
        return ([hold ?? press] + (hold != nil ? [press] : [])).compactMap { $0 }.joined(separator: " ")
            + " It all stays on this Mac."
    }

    /// The shared page banner (no ✕ here: this is home).
    private var hero: some View {
        PageHero("dictation", headline: Text("Your voice, typed anywhere"),
                 message: shortcutLine, dismissible: false, fillHeight: true) {
            HeroButton("Set your style") { open(.style) }
        }
    }

    /// Total words, speed and streak, each with a small meter (Windows 0.11.0); then your words.
    private var numbers: some View {
        let all = insights.log.summary(), streak = insights.log.streak()
        let days = insights.log.wordsPerDay(count: 18 * 7).map(\.words)
        let weeks = stride(from: 0, to: days.count, by: 7).map { days[$0..<min($0 + 7, days.count)].reduce(0, +) }
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                stat(all.words.formatted(), "words in total") { WaveMeter(values: weeks) }
                stat("\(all.wordsPerMinute)", "words per minute") { VersusBars(speaking: all.wordsPerMinute, typing: Int(typingWPM)) }
                stat("\(streak)", "day streak") { StreakMeter(days: streak) }
            }
            .padding(.horizontal, 24).padding(.top, 22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { open(.insights) }
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Opens Insights")
            Spacer(minLength: 0)
            Button { open(.dictionary) } label: { // "Your words", as on Windows
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your words").font(.esy(17, .semibold))
                    Text("\(dictionary.dictionary.activeCount) in your dictionary · \(snippets.library.activeCount) \(snippets.library.activeCount == 1 ? "snippet" : "snippets")")
                        .font(.esy(13)).foregroundStyle(Brand.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24).padding(.bottom, 22)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .esyGlassCard(cornerRadius: 20, padded: false)
    }

    private func stat(_ value: String, _ label: String, @ViewBuilder meter: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(value).font(.esy(30, .medium)).monospacedDigit()
                Text(label).font(.esy(13)).foregroundStyle(Brand.inkSecondary)
            }
            .accessibilityElement(children: .combine)
            meter()
        }
        .padding(.bottom, 14)
        .overlay(alignment: .bottom) { Rectangle().fill(Brand.hairline).frame(height: 1) }
        .padding(.bottom, 14)
    }

    /// Recent dictations grouped by day, newest first.
    private var recent: some View {
        let groups = Dictionary(grouping: history.entries.prefix(40)) { Calendar.current.startOfDay(for: $0.createdAt) }
            .sorted { $0.key > $1.key }
        return VStack(alignment: .leading, spacing: 14) {
            if groups.isEmpty {
                Eyebrow("Today")
                Text(historyDays < 0 ? "History is off, so your dictations aren’t listed. They still count in your totals."
                     : "Your dictations appear here. Hold \(holdKey.keyCap ?? "your shortcut") in any app and speak.")
                    .font(.esy(14)).foregroundStyle(Brand.inkTertiary)
            }
            ForEach(Array(groups.enumerated()), id: \.element.key) { index, group in
                HStack {
                    Eyebrow(dayTitle(group.key))
                    Spacer()
                    if index == 0 {
                        Button { open(.history) } label: { Image(systemName: "magnifyingglass").font(.system(size: 15)).frame(width: 32, height: 32).contentShape(Rectangle()) }
                            .buttonStyle(.plain).foregroundStyle(Brand.inkSecondary).accessibilityLabel("Search history")
                    }
                }
                .padding(.top, index == 0 ? 0 : 10)
                VStack(spacing: 0) {
                    ForEach(Array(group.value.enumerated()), id: \.element.id) { row, entry in
                        if row > 0 { Rectangle().fill(Brand.hairline).frame(height: 1) }
                        HStack(alignment: .firstTextBaseline, spacing: 18) {
                            Text(entry.createdAt.formatted(date: .omitted, time: .shortened))
                                .font(.esy(13)).foregroundStyle(Brand.inkTertiary).frame(width: 90, alignment: .leading)
                            Text(entry.text).font(.esy(15)).lineLimit(3).textSelection(.enabled)
                            Spacer(minLength: 0)
                            if let id = entry.appBundleID, let name = AppInfo.name(id) { // the program you spoke into (Windows 0.13.0)
                                HStack(spacing: 8) {
                                    Text(name).font(.esy(13)).foregroundStyle(Brand.inkTertiary).lineLimit(1)
                                    AppLogo(bundleID: id, name: name, size: 18)
                                }
                                .fixedSize()
                            }
                        }
                        .padding(.horizontal, 28).padding(.vertical, 18)
                    }
                }
                .esyGlassCard(cornerRadius: 18, padded: false)
            }
        }
    }

    private func dayTitle(_ day: Date) -> String {
        if Calendar.current.isDateInToday(day) { return "Today" }
        if Calendar.current.isDateInYesterday(day) { return "Yesterday" }
        return day.formatted(.dateTime.month(.wide).day().year())
    }
}

struct EmptyStateView: View {
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            BrandMark(bars: 12, barWidth: 3, spacing: 3, height: 44).opacity(0.8)
            Text(title).font(.esyDisplay(40)).tracking(-1).accessibilityAddTraits(.isHeader)
            Text(message).font(.esy(15, .light)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 40)
    }
}
