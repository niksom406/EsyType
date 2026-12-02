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
        case general, shortcuts, recording, speech, models, privacy, connections, permissions, about
        var id: Self { self }
        var title: String {
            switch self {
            case .privacy: "History & Privacy"
            case .connections: "Connections"
            default: rawValue.capitalized
            }
        }
        var symbol: String {
            switch self {
            case .general: "slider.horizontal.3"
            case .shortcuts: "keyboard"
            case .recording: "mic"
            case .speech: "waveform"
            case .models: "cpu"
            case .privacy: "lock.shield"
            case .connections: "link"
            case .permissions: "checkmark.shield"
            case .about: "info.circle"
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
        case .privacy: PrivacyTab(history: history, deleteAllData: deleteAllData)
        case .connections: ConnectionsPane(calendar: calendar)
        case .permissions: PermissionsTab(permissions: permissions)
        case .about: AboutTab()
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            Eyebrow("Settings").padding(.horizontal, 12).padding(.bottom, 8)
            ForEach(Pane.allCases.filter { $0 != .about }) { row($0) }
            Rectangle().fill(Brand.hairline).frame(height: 1).padding(.vertical, 12).padding(.horizontal, 6)
            Eyebrow("EsyType").padding(.horizontal, 12).padding(.bottom, 8)
            row(.about)
            Spacer()
            HStack(spacing: 8) {
                Text("EsyType \(AboutTab.version)").font(.esy(12)).foregroundStyle(Brand.inkTertiary)
                Spacer()
                Image(systemName: "lock.fill").font(.system(size: 13)).foregroundStyle(Brand.inkTertiary)
                    .help("Speech is recognised on this Mac").accessibilityLabel("Speech is recognised on this Mac")
            }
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
            HStack(spacing: 12) {
                Image(systemName: item.symbol).font(.system(size: 15)).frame(width: 18)
                    .foregroundStyle(on ? Brand.accentInk : Brand.inkSecondary)
                Text(item.title).font(.esy(14, on ? .semibold : .regular)).foregroundStyle(on ? Brand.ink : Brand.inkSecondary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).frame(height: 38)
            .background(on ? Brand.accentSoft : .clear, in: RoundedRectangle(cornerRadius: 10))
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
        VStack(alignment: .leading, spacing: 10) {
            if let title { Eyebrow(title).padding(.leading, 4) }
            VStack(alignment: .leading, spacing: 0) { content }
                .padding(.horizontal, 22).padding(.vertical, 4)
                .esyGlassCard(cornerRadius: 20, padded: false)
        }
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
        SettingRow(title: title, detail: detail) { Toggle(title, isOn: $isOn).toggleStyle(.switch) }
    }
}

private struct GeneralTab: View {
    @AppStorage(Appearance.defaultsKey) private var appearance = Appearance.system
    @AppStorage(OverlayController.hideFromCaptureKey) private var hideFromCapture = true
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @AppStorage(Pref.userName) private var userName = ""
    @AppStorage(Pref.meetingName) private var meetingName = ""
    @AppStorage(Pref.typingWPM) private var typingWPM = 40.0

    var body: some View {
        SettingsCard {
            SettingRow(title: "Theme", detail: "Follow Mac switches with your Mac’s light and dark mode.") {
                Picker("Theme", selection: $appearance) {
                    ForEach(Appearance.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented).fixedSize()
                .onChange(of: appearance) { Appearance.apply() }
            }
            RowDivider()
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
        SettingsCard(title: "About you") {
            SettingRow(title: "Your name", detail: "Optional. Stored only on this Mac.") {
                TextField("Your name", text: $userName, prompt: Text("Optional")).frame(width: 220).accessibilityLabel("Your name")
            }
            RowDivider()
            SettingRow(title: "Shown in meetings as", detail: "Labels your lines in meeting transcripts, in place of “You”. Not used to recognise your voice.") {
                TextField("Shown in meetings as", text: $meetingName, prompt: Text("You")).frame(width: 220).accessibilityLabel("Shown in meetings as")
            }
            RowDivider()
            SettingRow(title: "Your typing speed", detail: "Insights uses it to work out the time you save.") {
                HStack(spacing: 8) {
                    Text("\(Int(typingWPM)) wpm").font(.esy(13)).monospacedDigit().accessibilityHidden(true)
                    Stepper("Typing speed \(Int(typingWPM)) words a minute", value: $typingWPM, in: 10...150, step: 5)
                }
            }
        }
    }
}

struct ShortcutsTab: View {
    @AppStorage(Pref.holdKey) private var holdKey = HoldKey.rightOption
    @AppStorage(Pref.toggleShortcut) private var toggle = ToggleShortcut.controlOptionSpace
    @AppStorage(Pref.doubleTap) private var doubleTap = true

    var body: some View {
        SettingsCard {
            SettingRow(title: "Push to talk", detail: "Hold and speak; let go to type. Needs Input Monitoring. Pressed with other keys, it works as usual.") {
                Picker("Push to talk", selection: $holdKey) { ForEach(HoldKey.allCases) { Text($0.title).tag($0) } }.fixedSize()
            }
            RowDivider()
            SettingRow(title: "Hands-free", detail: "Press once to start and again to stop.") {
                Picker("Hands-free", selection: $toggle) { ForEach(ToggleShortcut.allCases) { Text($0.title).tag($0) } }.fixedSize()
            }
            RowDivider()
            SettingToggle(title: "Double-tap for hands-free", detail: "Tap the push-to-talk key twice to keep listening; tap it once to stop.", isOn: $doubleTap)
                .disabled(holdKey == .off)
        }
        SettingsCard(title: "Always on") {
            SettingRow(title: "Cancel while recording", detail: "Nothing is typed.") { KeyCap("Esc") }
            RowDivider()
            SettingRow(title: "Paste last transcript", detail: "Types your last dictation again.") { KeyCap("⌃⌘V") }
            RowDivider()
            SettingRow(title: "Undo last dictation", detail: "Only while the text is unchanged.") { KeyCap("⌃⌘Z") }
        }
    }
}

struct SpeechTab: View {
    let models: ModelLibrary
    @AppStorage(Pref.modelID) private var modelID = ""
    @AppStorage(Pref.language) private var language = ""
    @AppStorage(Pref.translate) private var translate = false

    var body: some View {
        SettingsCard {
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
        Text("Filler words, repeats, punctuation and per-app style are in EsyType ▸ Style.")
            .font(.esy(12)).foregroundStyle(Brand.inkTertiary).padding(.leading, 4)
    }
}

private struct PrivacyTab: View {
    let history: HistoryModel
    let deleteAllData: () -> Void
    @AppStorage(Pref.historyDays) private var days = 30
    @AppStorage(Pref.saveSourceApp) private var saveSourceApp = true
    @State private var confirmClear = false
    @State private var confirmDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your voice stays on this Mac.").font(.esyDisplay(24)).tracking(-0.6)
            Text("Your voice is transcribed on this Mac. EsyType has no account, no cloud service and no analytics. It connects to the internet only to download speech models and, if you connect Google Calendar in Settings ▸ Connections, to read your upcoming events. Audio is never saved.")
                .font(.esy(13)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
        }
        SettingsCard {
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
                Button("Clear History…", role: .destructive) { confirmClear = true }
            }
            RowDivider()
            SettingRow(title: "All your data", detail: "History, EsyMeet meetings, Insights’ totals, Dictionary, Snippets and Scratchpad notes. Settings and speech models stay.") {
                Button("Delete All Data…", role: .destructive) { confirmDelete = true }
            }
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
}

struct PermissionsTab: View {
    let permissions: Permissions

    var body: some View {
        SettingsCard {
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
                Button("Allow…", action: action).font(.esy(13))
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(granted ? "Allowed" : "Not allowed")
    }
}

struct AboutTab: View {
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

    /// "0.1.0 (20261126.2140)": the version and the build stamped by Scripts/build-app.sh.
    static var version: String {
        let info = Bundle.main.infoDictionary ?? [:]
        guard let short = info["CFBundleShortVersionString"] as? String else { return "development" }
        return (info["CFBundleVersion"] as? String).map { "\(short) (\($0))" } ?? short
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 60, height: 60).accessibilityHidden(true)
            Text("EsyType").font(.esyDisplay(26))
            Text("Version \(Self.version) · Beta").font(.esy(12)).foregroundStyle(.secondary)
            Text("Private voice typing by EsyAI. Make Life Esy.").font(.esy(13))
            Link("esyai.co.uk", destination: URL(string: "https://esyai.co.uk")!).font(.esy(13))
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
        .frame(maxWidth: .infinity)
        .padding(32)
        .esyGlassCard(cornerRadius: 20, padded: false)
    }
}
