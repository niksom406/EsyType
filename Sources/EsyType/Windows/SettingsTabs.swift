import AppKit
import EsyTypeCore
import ServiceManagement
import SwiftUI
import WhisperEngine

/// Whether the Settings panel is showing over the main window (the menu's Settings… and ⌘, open it too).
@MainActor @Observable
final class SettingsPresenter {
    private(set) var isOpen = false
    func open(_ pane: SettingsView.Pane? = nil) {
        if let pane { UserDefaults.standard.set(pane.rawValue, forKey: "settingsPane") } // else the section last open
        withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { isOpen = true }
    }
    func close() { withAnimation(.easeOut(duration: 0.2)) { isOpen = false } }
}

/// The Settings panel: a sidebar of sections on the left, the chosen section on the right as large cards of rows.
struct SettingsView: View {
    enum Pane: String, CaseIterable, Identifiable {
        case general, shortcuts, recording, speech, models, meetings, privacy, connections, permissions, help, about
        var id: Self { self }
        var title: String {
            switch self {
            case .privacy: "History & Privacy"
            case .help: "Help & contact"
            default: rawValue.capitalized
            }
        }
    }

    let permissions: Permissions
    let models: ModelLibrary
    let history: HistoryModel
    let calendar: CalendarConnection
    var deleteAllData: () -> Void = {}
    @AppStorage("settingsPane") private var pane = Pane.general
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Rectangle().fill(Brand.hairline).frame(width: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(pane == .connections ? "Connect your apps" : pane.title).font(.esyDisplay(34)).tracking(-0.8).accessibilityAddTraits(.isHeader)
                    content
                }
                .frame(maxWidth: 860, alignment: .leading)
                .padding(.horizontal, 36).padding(.top, 32).padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(pane) // each section starts at the top
        }
        .foregroundStyle(Brand.ink)
        .tint(Brand.accent)
        .onAppear { focused = true } // the page behind is disabled: without this, Tab has nowhere to start
    }

    @ViewBuilder private var content: some View {
        switch pane {
        case .general: GeneralTab()
        case .shortcuts: ShortcutsTab()
        case .recording: RecordingTab()
        case .speech: SpeechTab(models: models)
        case .models: ModelsView(models: models)
        case .meetings: MeetingsTab()
        case .privacy: PrivacyTab(history: history, deleteAllData: deleteAllData)
        case .connections: ConnectionsPane(calendar: calendar)
        case .permissions: PermissionsTab(permissions: permissions)
        case .help: HelpTab()
        case .about: AboutTab()
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            Eyebrow("Settings").padding(.horizontal, 12).padding(.bottom, 8)
            ForEach(Pane.allCases.filter { $0 != .about && $0 != .help }) { row($0) }
            Rectangle().fill(Brand.hairline).frame(height: 1).padding(.vertical, 12).padding(.horizontal, 6)
            Eyebrow("EsyType").padding(.horizontal, 12).padding(.bottom, 8)
            row(.help)
            row(.about)
            Spacer()
            VStack(alignment: .leading, spacing: 6) {
                Text("EsyType \(AboutTab.release)")
                Label("On this Mac", systemImage: "lock.fill").help("Speech is recognised on this Mac")
            }
            .font(.esy(12)).foregroundStyle(Brand.inkTertiary)
            .padding(.horizontal, 12)
        }
        .padding(.top, 24).padding(.horizontal, 12).padding(.bottom, 16)
        .frame(width: 216)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Brand.sidebar.opacity(0.35))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Settings sections")
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
    }

    private func row(_ item: Pane) -> some View {
        let on = pane == item
        return Button { pane = item } label: {
            Text(item.title).font(.esy(14, on ? .medium : .regular)).foregroundStyle(on ? Brand.ink : Brand.inkSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14).frame(height: 36)
                .background(on ? Brand.accentSoft : .clear, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(on ? Brand.hairline : .clear))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A Settings card: rows on glass, separated by `RowDivider()`.
struct SettingsCard<Content: View>: View {
    var title: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title { // inside the card, as on Windows
                Text(title).font(.esy(17, .semibold)).accessibilityAddTraits(.isHeader).padding(.top, 20).padding(.bottom, 2)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading) // every card is full width, text-only ones too
        .padding(.horizontal, 22).padding(.vertical, 4)
        .esyGlassCard(cornerRadius: 20, padded: false)
    }
}

/// One setting: name and a line of explanation on the left, its control on the right.
struct SettingRow<Control: View>: View {
    let title: String
    var detail: String?
    var warning = false
    @ViewBuilder let control: Control

    var body: some View {
        HStack(alignment: .center, spacing: 20) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.esy(14, .semibold))
                if let detail {
                    Text(detail).font(.esy(12.5)).foregroundStyle(warning ? Brand.warning : Brand.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 16)
            control.labelsHidden()
        }
        .padding(.vertical, 14)
    }
}

struct RowDivider: View {
    var body: some View { Rectangle().fill(Brand.hairline).frame(height: 1) }
}

/// A switch on the right of a row.
struct SettingToggle: View {
    let title: String
    var detail: String?
    @Binding var isOn: Bool

    var body: some View {
        SettingRow(title: title, detail: detail) { Toggle(title, isOn: $isOn).toggleStyle(.wave) }
    }
}

private struct GeneralTab: View {
    @AppStorage(Appearance.defaultsKey) private var appearance = Appearance.system
    @AppStorage(OverlayController.hideFromCaptureKey) private var hideFromCapture = true
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @AppStorage(Pref.userName) private var userName = ""
    @AppStorage(Pref.typingWPM) private var typingWPM = 40.0
    @AppStorage(Pref.overlayGlass) private var glass = Pref.overlayGlassRecommended

    var body: some View {
        SettingsCard(title: "Appearance") {
            VStack(alignment: .leading, spacing: 12) {
                Segmented(selection: $appearance, options: Appearance.allCases.map { ($0, $0.title) }, symbols: Appearance.allCases.map(\.symbol))
                    .accessibilityElement(children: .contain).accessibilityLabel("Appearance")
                Text("Follow Mac switches with your Mac’s light and dark mode.")
                    .font(.esy(12.5)).foregroundStyle(Brand.inkSecondary)
                RowDivider().padding(.vertical, 4)
                HStack {
                    Text("Pill and prompt glass").font(.esy(14, .semibold))
                    Spacer()
                    let percent = Int((glass * 100).rounded())
                    Text(percent == 70 ? "70% · recommended" : "\(percent)%").font(.esy(13)).monospacedDigit()
                        .foregroundStyle(Brand.inkSecondary).accessibilityHidden(true)
                    if percent != 70 {
                        PillButton(title: "Use recommended") { glass = Pref.overlayGlassRecommended }
                    }
                }
                Slider(value: $glass, in: 0.4...1)
                    .accessibilityLabel("Pill and prompt glass")
                    .accessibilityValue("\(Int((glass * 100).rounded())) percent")
                GlassPreview(glass: glass)
                Text(glass < Pref.overlayGlassRecommended - 0.005
                     ? "Lower lets more of what’s behind show through; 100% is solid. Below 70%, text can be harder to read over bright windows."
                     : "Lower lets more of what’s behind show through; 100% is solid.")
                    .font(.esy(12.5)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 16)
            .onChange(of: appearance) { Appearance.apply() }
        }
        SettingsCard(title: "About you") {
            SettingRow(title: "Your name", detail: "Optional. Stored only on this Mac.") {
                TextField("Your name", text: $userName, prompt: Text("Optional")).frame(width: 220).accessibilityLabel("Your name")
            }
            RowDivider()
            SettingRow(title: "Your typing speed", detail: "Insights uses it to work out the time you save.") {
                HStack(spacing: 8) {
                    Text("\(Int(typingWPM)) wpm").font(.esy(13)).monospacedDigit().accessibilityHidden(true)
                    Stepper("Typing speed \(Int(typingWPM)) words a minute", value: $typingWPM, in: 10...150, step: 5)
                }
            }
        }
        SettingsCard(title: "Startup and screen sharing") {
            SettingToggle(title: "Open at login", detail: loginError ?? "Start EsyType when you log in, ready in the menu bar.",
                          isOn: $openAtLogin)
                .onChange(of: openAtLogin) { _, on in
                    guard on != (SMAppService.mainApp.status == .enabled) else { return }
                    do {
                        try on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                        loginError = nil
                    } catch {
                        loginError = error.localizedDescription
                        openAtLogin = SMAppService.mainApp.status == .enabled
                    }
                }
            RowDivider()
            SettingToggle(title: "Hide the recording pill from screen sharing",
                          detail: "People watching your screen won’t see it.", isOn: $hideFromCapture)
        }
    }
}

struct ShortcutsTab: View {
    @AppStorage(Pref.holdKey) private var holdKey = HoldKey.rightOption
    @AppStorage(Pref.toggleShortcut) private var toggle = ToggleShortcut.controlOptionSpace
    @AppStorage(Pref.doubleTap) private var doubleTap = true

    var body: some View {
        SettingsCard(title: "Shortcuts") {
            SettingRow(title: "Start / stop") {
                Picker("Start / stop", selection: $toggle) { ForEach(ToggleShortcut.allCases) { Text($0.title).tag($0) } }.fixedSize()
            }
            RowDivider()
            SettingRow(title: "Undo last dictation", detail: "Only while the text is unchanged.") { KeyCap("⌃⌘Z") }
            RowDivider()
            SettingRow(title: "Paste last again", detail: "Types your last dictation again.") { KeyCap("⌃⌘V") }
            HStack(spacing: 6) {
                KeyCap("Esc")
                Text("always cancels a dictation.").font(.esy(12.5)).foregroundStyle(Brand.inkSecondary)
            }
            .padding(.top, 4).padding(.bottom, 18)
        }
        SettingsCard(title: "One key") {
            SettingRow(title: "Push to talk on one key", detail: "Hold it and speak; let go to type. Needs Input Monitoring. Pressed with other keys, it works as usual.") {
                Picker("Push to talk on one key", selection: $holdKey) { ForEach(HoldKey.allCases) { Text($0.title).tag($0) } }.fixedSize()
            }
            RowDivider()
            SettingToggle(title: "Double-tap for hands-free", detail: "Tap the key twice quickly to start; tap it once to stop and type.", isOn: $doubleTap)
                .disabled(holdKey == .off)
        }
    }
}

struct SpeechTab: View {
    let models: ModelLibrary
    @AppStorage(Pref.modelID) private var modelID = ""
    @AppStorage(Pref.language) private var language = ""
    @AppStorage(Pref.translate) private var translate = false

    var body: some View {
        SettingsCard(title: "Language") {
            SettingRow(title: "Model", detail: models.activeModel.map { "Using \($0.name) · \($0.quantisation). Download more in Models." }
                       ?? "No model installed yet. Download one in Models.") {
                Picker("Model", selection: $modelID) {
                    Text("Recommended (\(models.recommendedModel.name))").tag("")
                    ForEach(ModelCatalog.all.filter(models.isInstalled)) { Text("\($0.name) · \($0.quantisation)").tag($0.id) }
                }
                .fixedSize()
            }
            RowDivider()
            SettingRow(title: "Language", detail: "Auto-detect works for most people. Pick one if you only speak one language.") {
                Picker("Language", selection: $language) {
                    Text("Auto-detect").tag("")
                    ForEach(WhisperCppEngine.languages, id: \.code) { Text($0.name).tag($0.code) }
                }
                .fixedSize()
            }
            RowDivider()
            SettingToggle(title: "Translate to English", detail: "Speak any language; English is typed.", isOn: $translate)
        }
        SettingsCard(title: "Text") {
            Text("Clean or Verbatim, Clean’s options and per-app style are on the Style page.")
                .font(.esy(12.5)).foregroundStyle(Brand.inkSecondary).padding(.top, 6).padding(.bottom, 18)
        }
    }
}

private struct PrivacyTab: View {
    let history: HistoryModel
    let deleteAllData: () -> Void
    @AppStorage(Pref.historyDays) private var days = 30
    @AppStorage(Pref.saveSourceApp) private var saveSourceApp = true
    @State private var confirmClear = false
    @State private var confirmDelete = false
    @State private var sizes: (data: String, models: String)?
    private let models = ModelStore.defaultDirectory
    private var dataFolder: URL { models.deletingLastPathComponent() }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) { // the statement above the cards, as on Windows
            Text("Nothing leaves this Mac.").font(.esyDisplay(24)).tracking(-0.6).accessibilityAddTraits(.isHeader)
            Text("No account, no cloud, no analytics. Your voice is turned into text on this Mac and never recorded to disk; History, Dictionary, Snippets and notes stay in EsyType’s folder until you delete them.")
                .font(.esy(12.5)).foregroundStyle(Brand.inkSecondary).frame(maxWidth: 620, alignment: .leading).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, 4).padding(.bottom, 4)
        SettingsCard(title: "Data and privacy") {
            Label("Dictation runs on this Mac. Your voice is never recorded to disk, and nothing you say or write is sent anywhere.", systemImage: "lock.fill")
                .font(.esy(13)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 14)
            RowDivider()
            SettingRow(title: "History, meetings, Dictionary, Snippets, notes" + (sizes.map { " · \($0.data)" } ?? ""), detail: (dataFolder.path as NSString).abbreviatingWithTildeInPath) {
                PillButton(title: "Open folder") { NSWorkspace.shared.open(dataFolder) }.accessibilityLabel("Open data folder")
            }
            RowDivider()
            SettingRow(title: "Speech models" + (sizes.map { " · \($0.models)" } ?? ""), detail: (models.path as NSString).abbreviatingWithTildeInPath) {
                PillButton(title: "Open folder") { NSWorkspace.shared.open(models) }.accessibilityLabel("Open speech models folder")
            }
        }
        .task { sizes = (Self.size(of: dataFolder, skipping: models), Self.size(of: models, skipping: nil)) }
        SettingsCard(title: "History") {
            SettingRow(title: "Keep history", detail: "Covers EsyMeet meetings too. A shorter limit removes older dictations straight away, and older meetings when EsyMeet opens.") {
                Picker("Keep history", selection: $days) {
                    Text("Forever").tag(0)
                    Text("30 days").tag(30)
                    Text("7 days").tag(7)
                    Text("Don’t keep history").tag(-1)
                }
                .fixedSize()
                .onChange(of: days) { history.reload() } // applies a shorter limit straight away
            }
            RowDivider()
            SettingToggle(title: "Remember which app you dictated into", detail: "Used for History filters and Insights’ kinds of app. Off: new dictations count as Other.",
                          isOn: $saveSourceApp)
            RowDivider()
            SettingRow(title: "Saved dictations", detail: "\(history.entries.count.formatted()) on this Mac. Clearing them keeps Insights’ totals.") {
                PillButton(title: "Clear History…", danger: true) { confirmClear = true }
            }
        }
        SettingsCard(title: "Internet use") {
            Text("EsyType connects to the internet only to download a speech model you choose: one file from huggingface.co/ggerganov/whisper.cpp at a fixed version, checked by its SHA-256 fingerprint before it is used; once a day to read the latest version number from GitHub, if Check for updates is on (About); and, if you connect Google Calendar, to read your upcoming events. Nothing you say or write is sent anywhere. No account, no analytics.")
                .font(.esy(13)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 14)
        }
        SettingsCard(title: "Delete all EsyType data") {
            VStack(alignment: .leading, spacing: 12) {
                Text("History, EsyMeet meetings, Insights’ totals, Dictionary, Snippets, Scratchpad notes and the problem log, from this Mac. Settings and speech models stay.")
                    .font(.esy(13)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
                PillButton(title: "Delete all EsyType data…", danger: true) { confirmDelete = true }
            }
            .padding(.vertical, 16)
        }
        .confirmationDialog("Delete all your EsyType data?", isPresented: $confirmDelete) {
            Button("Delete All Data", role: .destructive, action: deleteAllData)
        } message: {
            Text("Your History, EsyMeet meetings, Insights totals, Dictionary, Snippets and Scratchpad notes are deleted from this Mac. This can’t be undone. Export anything you want to keep first.")
        }
        .confirmationDialog("Delete all dictation history?", isPresented: $confirmClear) {
            Button("Delete All", role: .destructive) { history.clearAll() }
        } message: {
            Text("This can’t be undone.")
        }
    }

    /// Bytes on disk under `folder`, leaving out `skipping` (the models live inside the data folder).
    static func size(of folder: URL, skipping: URL?) -> String {
        var total = 0
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.totalFileAllocatedSizeKey])
        while let file = files?.nextObject() as? URL {
            if let skipping, file.standardizedFileURL.path == skipping.standardizedFileURL.path { files?.skipDescendants(); continue }
            total += (try? file.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize) ?? 0
        }
        let formatter = ByteCountFormatter()
        formatter.allowsNonnumericFormatting = false // "0 KB", not "Zero KB"
        return formatter.string(fromByteCount: Int64(total))
    }
}

/// The pill and the meeting prompt over a light and a dark window, at the chosen glass (Settings ▸ General).
private struct GlassPreview: View {
    let glass: Double
    private static let levels: [Float] = (0..<22).map { Float(0.3 + 0.65 * abs(sin(Double($0) * 0.7))) }

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                stripes(Color(white: 0.96), line: .black.opacity(0.07))
                stripes(Color(hex: 0x1F2B45), line: .white.opacity(0.1))
            }
            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    Circle().fill(Brand.recording).frame(width: 8, height: 8)
                    LevelBars(levels: Self.levels, height: 22)
                    Text("Listening").font(.esy(13, .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18).frame(height: 46)
                .background(PillGlass.tint.opacity(glass), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.25)))
                HStack(spacing: 12) {
                    Text("Meeting detected · Zoom").font(.esy(13, .semibold))
                    HStack(spacing: 6) {
                        Text("Start transcription").foregroundStyle(Brand.canvas).padding(.horizontal, 13).frame(height: 32).background(.white, in: Capsule())
                        Text("Not now").padding(.horizontal, 13).frame(height: 32).background(.white.opacity(0.12), in: Capsule())
                    }
                    .font(.esy(13, .semibold))
                }
                .foregroundStyle(.white)
                .padding(.leading, 18).padding(.trailing, 7).frame(height: 46)
                .background(PillGlass.tint.opacity(glass), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.25)))
            }
        }
        .frame(height: 170)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Brand.hairline))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of the recording pill and meeting prompt")
    }

    private func stripes(_ fill: Color, line: Color) -> some View {
        VStack(spacing: 14) { ForEach(0..<12, id: \.self) { _ in Rectangle().fill(line).frame(height: 2) } }
            .frame(maxWidth: .infinity, maxHeight: .infinity).background(fill).clipped()
    }
}

/// Settings ▸ Meetings: when EsyType offers to transcribe a call (ADR-35), and what it reads to know.
private struct MeetingsTab: View {
    @AppStorage(Pref.detectMeetings) private var detect = true
    @AppStorage(Pref.meetingName) private var meetingName = ""
    @AppStorage(Pref.meetingEndCountdown) private var countdown = 15
    @AppStorage(Pref.meetingEndAsk) private var askEnd = true
    @AppStorage(Pref.meetingQuietMinutes) private var quietMinutes = 3

    /// A preset, or 0 for Custom (which starts at 20 s).
    private var preset: Binding<Int> {
        Binding(get: { MeetingEndCheck.countdowns.contains(countdown) ? countdown : 0 },
                set: { countdown = $0 != 0 ? $0 : MeetingEndCheck.countdowns.contains(countdown) ? 20 : countdown })
    }

    var body: some View {
        SettingsCard(title: "Meeting prompt") {
            SettingToggle(title: "Detect meetings",
                          detail: "When Zoom, Teams, FaceTime, Slack or a browser starts using your microphone, EsyType offers to transcribe the meeting. It never records until you press Start.",
                          isOn: $detect)
        }
        SettingsCard(title: "When a meeting ends") {
            SettingToggle(title: "Ask “Meeting finished?”",
                          detail: "While EsyMeet transcribes, it asks when the call ends or no one has spoken for a while, so a forgotten meeting doesn’t run on.",
                          isOn: $askEnd)
            RowDivider()
            SettingRow(title: "No one speaking for", detail: "Neither you nor the others.") {
                Picker("No one speaking for", selection: $quietMinutes) {
                    ForEach(MeetingEndCheck.quietMinutes, id: \.self) { Text($0 == 1 ? "1 minute" : "\($0) minutes").tag($0) }
                }
                .fixedSize()
            }
            .disabled(!askEnd)
            RowDivider()
            SettingRow(title: "End meeting countdown",
                       detail: "Stop transcription fills up over this countdown and then stops the meeting like the Stop button, unless you choose Not finished.") {
                HStack(spacing: 8) {
                    Picker("End meeting countdown", selection: preset) {
                        ForEach(MeetingEndCheck.countdowns, id: \.self) { Text($0 == 60 ? "1 minute" : "\($0) seconds").tag($0) }
                        Text("Custom").tag(0)
                    }
                    .fixedSize()
                    if preset.wrappedValue == 0 {
                        TextField("Seconds", value: $countdown, format: .number).frame(width: 50).multilineTextAlignment(.trailing)
                            .accessibilityLabel("Custom countdown in seconds")
                            .onChange(of: countdown) { // typed values stay in range
                                let range = MeetingEndCheck.countdownRange
                                countdown = min(max(countdown, range.lowerBound), range.upperBound)
                            }
                        Stepper("Custom countdown \(countdown) seconds", value: $countdown, in: MeetingEndCheck.countdownRange, step: 5)
                            .labelsHidden()
                    }
                }
            }
            .disabled(!askEnd)
        }
        SettingsCard(title: "Names in transcripts") {
            SettingRow(title: "Your name in meetings", detail: "Kept for meeting transcripts. They still show “You” and “Others” for now.") {
                TextField("Your name in meetings", text: $meetingName, prompt: Text("You")).frame(width: 220).accessibilityLabel("Your name in meetings")
            }
        }
        SettingsCard(title: "Meeting history") {
            SettingRow(title: "Keep meetings", detail: "Meetings follow Keep history in History & Privacy. Transcripts are kept on this Mac only. No meeting audio is ever kept.") { EmptyView() }
        }
        SettingsCard(title: "What EsyType reads") {
            Text("Only which app is using the microphone, from macOS’s audio system. Never window titles, meeting names or who is in the meeting. Nothing is recorded or saved until you press Start.")
                .font(.esy(13)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 14)
        }
    }
}

struct PermissionsTab: View {
    let permissions: Permissions

    var body: some View {
        SettingsCard(title: "Permissions") {
            PermissionRow(title: "Microphone", detail: "Hears you only while you dictate or transcribe a meeting",
                          granted: permissions.microphone == .allowed,
                          action: { Task { await permissions.requestMicrophone() } })
                .padding(.vertical, 14)
            RowDivider()
            PermissionRow(title: "Accessibility", detail: "Pastes your text into the app you’re using",
                          granted: permissions.accessibility, action: permissions.requestAccessibility)
                .padding(.vertical, 14)
            RowDivider()
            PermissionRow(title: "Input Monitoring (optional)", detail: "Only for single-key shortcuts like Right ⌥",
                          granted: permissions.inputMonitoring, action: permissions.requestInputMonitoring)
                .padding(.vertical, 14)
        }
        .task {
            while !Task.isCancelled {
                permissions.refresh()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}

struct PermissionRow: View {
    let title: String
    let detail: String
    let granted: Bool
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: granted ? "checkmark.circle.fill" : "circle.dashed")
                .foregroundStyle(granted ? Brand.success : .secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.esy(14))
                Text(detail).font(.esy(12)).foregroundStyle(.secondary)
            }
            Spacer()
            if granted {
                Text("Allowed").font(.esy(12)).foregroundStyle(Brand.success)
            } else {
                PillButton(title: "Allow…", action: action)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(granted ? "Allowed" : "Not allowed")
    }
}

/// Help & contact (from Windows 0.10.0, ADR-42): write to EsyAI, with the problem report if you choose.
private struct HelpTab: View {
    @AppStorage(Pref.userName) private var name = ""
    @AppStorage("contactEmail") private var email = ""
    @State private var topic = "problem"
    @State private var text = ""
    @State private var attach = true
    @State private var sending = false
    @State private var result = ""
    @State private var report = ProblemReport.text()

    var body: some View {
        SettingsCard(title: "Contact EsyAI") {
            VStack(alignment: .leading, spacing: 14) {
                Text("Report a problem, ask a question or suggest an idea. Your message goes to EsyAI (info@esyai.co.uk) through the EsyAI website, and the reply comes to your email. EsyType sends what you write here only when you press Send. Email instead opens the same message in your mail app, for you to send.")
                    .font(.esy(13)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
                Picker("What is it about?", selection: $topic) {
                    ForEach(Contact.topics, id: \.0) { Text($0.1).tag($0.0) }
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
                HStack(spacing: 12) {
                    TextField("Your name", text: $name).textContentType(.name).accessibilityLabel("Your name")
                    TextField("Your email", text: $email).textContentType(.emailAddress).accessibilityLabel("Your email")
                }
                .textFieldStyle(.roundedBorder)
                Text(topic == "problem" ? "What happened?" : "Message").font(.esy(13, .medium))
                TextEditor(text: $text).font(.esy(13)).frame(height: 120).scrollContentBackground(.hidden).padding(6)
                    .background(Brand.surfaceRaised, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(alignment: .topLeading) {
                        if text.isEmpty, topic == "problem" {
                            Text("What were you doing, what did you expect, and what happened instead?")
                                .font(.esy(13)).foregroundStyle(Brand.inkTertiary).padding(.horizontal, 11).padding(.vertical, 6).allowsHitTesting(false)
                        }
                    }
                    .accessibilityLabel(topic == "problem" ? "What happened?" : "Message")
                if topic == "problem" { Toggle("Include the problem report (shown below)", isOn: $attach).font(.esy(13)) }
                HStack(spacing: 12) {
                    AccentButton(title: sending ? "Sending…" : "Send", enabled: !sending, action: send)
                    PillButton(title: "Email instead", systemImage: "envelope") { // opens a draft in Mail; you send it
                        NSWorkspace.shared.open(Contact.email(topic: topic, text: text, report: topic == "problem" && attach ? report : nil,
                                                              version: AboutTab.release))
                    }
                    .help("Opens a new email to info@esyai.co.uk in your mail app, with your message and the problem report")
                    Text(result).font(.esy(12.5)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.updatesFrequently)
                }
            }
            .padding(.vertical, 16)
        }
        SettingsCard(title: "Problem report") {
            VStack(alignment: .leading, spacing: 12) {
                Text("EsyType’s version, macOS, the chip, memory, speech model, main settings and EsyType’s own recent error messages. None of your dictations, meetings, notes, file paths or device names.")
                    .font(.esy(13)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
                PillButton(title: "Copy problem report") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(report, forType: .string)
                    result = "Problem report copied."
                }
                DisclosureGroup("See what is in it") {
                    Text(report).font(.esyMono(11.5)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
                }
                .font(.esy(13))
            }
            .padding(.vertical, 16)
        }
        .onAppear { report = ProblemReport.text() }
    }

    private func send() {
        let message: [String: String]
        do {
            message = try Contact.message(name: name, email: email, topic: topic, text: text,
                                          report: topic == "problem" && attach ? report : nil, version: AboutTab.release)
        } catch { return result = error.localizedDescription }
        sending = true
        result = ""
        Task {
            do {
                try await Contact.send(message)
                result = "Sent. Thank you: EsyAI will reply to \(email.trimmingCharacters(in: .whitespaces))."
                text = ""
            } catch { result = error.localizedDescription }
            sending = false
        }
    }
}

struct AboutTab: View {
    @AppStorage(Pref.checkUpdates) private var checkUpdates = true
    /// Licence texts shipped in the app bundle (Scripts/build-app.sh copies them).
    private static let acknowledgements: String = {
        let notices = [("whisper.cpp, the speech engine", "Licences", "whisper.cpp-LICENSE"),
                       ("Barlow font", "Fonts", "OFL-Barlow"),
                       ("Instrument Serif font", "Fonts", "OFL-InstrumentSerif")]
        let models = "Speech models: OpenAI Whisper (MIT licence), in the ggml format published by the whisper.cpp project. They are downloaded from Hugging Face when you choose them and are not part of this app."
        return ([models] + notices.map { title, folder, name in
            let text = Bundle.main.url(forResource: name, withExtension: "txt", subdirectory: folder)
                .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "(licence file missing from this build)"
            return "\(title)\n\n\(text)"
        }).joined(separator: "\n\n――――――――\n\n")
    }()

    /// "0.1.1": the release number, as the sidebar shows it.
    static var release: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "development" }

    /// "0.1.0 (20261126.2140)": the version and the build stamped by Scripts/build-app.sh.
    static var version: String {
        let info = Bundle.main.infoDictionary ?? [:]
        guard let short = info["CFBundleShortVersionString"] as? String else { return "development" }
        return (info["CFBundleVersion"] as? String).map { "\(short) (\($0))" } ?? short
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 60, height: 60).accessibilityHidden(true)
            Text("EsyType").font(.esyDisplay(26))
            Text("Version \(Self.version) · Beta").font(.esy(13, .semibold))
            Text("Private voice typing by EsyAI. Make Life Esy.").font(.esy(13, .semibold))
            Link("esyai.co.uk", destination: URL(string: "https://esyai.co.uk")!).font(.esy(13))
            Text("Runs on this Mac, with no account. It goes online only to download the speech models you choose, checked before use, to check for updates, and to read Google Calendar if you connect it.")
                .font(.esy(13)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
            Toggle("Check for updates", isOn: $checkUpdates).toggleStyle(.waveLabelled).font(.esy(13, .medium)).padding(.top, 4)
            Text("Once a day EsyType reads the latest version number from GitHub and tells you when a newer one is out. It never downloads or installs anything by itself.")
                .font(.esy(12.5)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                PillButton(title: "Check now") { Task { await Updates.shared.checkNow() } }
                Text(Updates.shared.status).font(.esy(12.5)).foregroundStyle(Brand.inkSecondary)
                if Updates.shared.latest != nil { PillButton(title: "Download") { Updates.shared.download() } }
            }
            PillButton(title: "Run setup again") { (NSApp.delegate as? AppDelegate)?.openOnboarding() }
                .padding(.top, 4)
            Text("Walks through the first-run steps with your current choices. Nothing is deleted or reset.")
                .font(.esy(12.5)).foregroundStyle(Brand.inkSecondary)
            Text("Fonts: Barlow and Instrument Serif, SIL Open Font License 1.1.")
                .font(.esy(11)).foregroundStyle(.secondary)
            DisclosureGroup {
                ScrollView {
                    Text(Self.acknowledgements)
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 220)
            } label: {
                Text("Acknowledgements").frame(minHeight: 32)
            }
            .font(.esy(13))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(28)
        .esyGlassCard(cornerRadius: 20, padded: false)
    }
}
