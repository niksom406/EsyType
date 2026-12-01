import AppKit
import EsyTypeCore
import SwiftUI

/// Settings ▸ Connect your apps (ADR-30): Google Calendar, planned services, and the local MCP server for AI apps.
struct ConnectionsPane: View {
    let calendar: CalendarConnection
    @AppStorage(Pref.mcpSharing) private var sharing = false
    @AppStorage(Pref.mcpShareDetails) private var details = false
    @State private var confirmDisconnect = false
    @State private var setupApp = "Claude Desktop"
    @State private var copied = false

    private static let planned = [("Outlook Calendar", "calendar"), ("Gmail", "envelope"), ("Slack", "bubble.left.and.bubble.right"),
                                  ("Notion", "doc.text"), ("Fireflies", "waveform")]

    var body: some View {
        Text("Speech is still recognised on this Mac. Connecting an app lets EsyType read from that service over the internet, only when you open this page or press Refresh. Nothing syncs in the background, and you can disconnect at any time.")
            .font(.esy(13)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
            .task { calendar.load() }

        if calendar.available { calendarCard }

        SettingsCard(title: "Planned") {
            ForEach(Array(planned.enumerated()), id: \.offset) { index, item in
                if index > 0 { RowDivider() }
                HStack(spacing: 12) {
                    Image(systemName: item.1).frame(width: 18).foregroundStyle(Brand.inkTertiary).accessibilityHidden(true)
                    Text(item.0).font(.esy(14, .semibold)).foregroundStyle(Brand.inkSecondary)
                    Spacer()
                    Text("Planned — not connected").font(.esy(12)).foregroundStyle(Brand.inkTertiary)
                }
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
            }
        }

        // Sharing with AI apps needs a calendar to share, so it's shown only with one.
        if calendar.available { aiAppCards }
    }

    private var planned: [(String, String)] { (calendar.available ? [] : [("Google Calendar", "calendar")]) + Self.planned }

    private var calendarCard: some View {
        SettingsCard(title: "Calendar") {
            SettingRow(title: "Google Calendar", detail: calendarDetail, warning: calendar.message != nil) { calendarControls }
            if calendar.connected { upcoming }
        }
        .confirmationDialog("Disconnect Google Calendar?", isPresented: $confirmDisconnect) {
            Button("Disconnect", role: .destructive) { Task { await calendar.disconnect() } }
        } message: {
            Text("EsyType forgets its Google sign-in, deletes the events it holds and stops sharing them with AI apps straight away. It also asks Google to revoke access; if Google can’t be reached, you can remove EsyType in your Google Account’s third-party access settings.")
        }
    }

    @ViewBuilder private var aiAppCards: some View {
        SettingsCard(title: "AI apps (MCP)") {
            SettingToggle(title: "Share calendar with AI apps",
                          detail: calendar.connected
                              ? "AI apps you set up below can read your upcoming events’ titles and times. They can’t add, change or delete events, and can’t see your dictations, History, Dictionary, Snippets, Scratchpad or audio."
                              : "Connect Google Calendar first.",
                          isOn: $sharing)
                .disabled(!calendar.connected)
            RowDivider()
            SettingToggle(title: "Include event details",
                          detail: sharing ? "Also share location, notes, attendees and meeting links. These can be private." : "Turn on sharing first.",
                          isOn: $details)
                .disabled(!sharing || !calendar.connected)
            RowDivider()
            SettingRow(title: "What AI apps can see now", detail: sharedSummary) { EmptyView() }
        }
        .onChange(of: sharing) { calendar.updateShare() }
        .onChange(of: details) { calendar.updateShare() }

        SettingsCard(title: "Set up an AI app") {
            VStack(alignment: .leading, spacing: 12) {
                Picker("AI app", selection: $setupApp) {
                    ForEach(["Claude Desktop", "Claude Code", "Cursor"], id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
                Text(setupHint).font(.esy(12.5)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .top) {
                    Text(snippet).font(.esyMono(12)).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12).background(Brand.surfaceRaised, in: RoundedRectangle(cornerRadius: 10))
                        .accessibilityLabel("Configuration for \(setupApp)")
                    PillButton(title: copied ? "Copied" : "Copy", systemImage: "doc.on.doc") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(snippet, forType: .string)
                        copied = true
                    }
                    .accessibilityLabel("Copy configuration for \(setupApp)")
                }
                Text("The AI app starts EsyType’s server itself and talks to it directly on this Mac; nothing listens on the network. ChatGPT connects only to remote MCP servers, so it can’t use EsyType yet. Other apps work if they can launch a local (stdio) MCP server. If you move EsyType, copy this again.")
                    .font(.esy(12)).foregroundStyle(Brand.inkTertiary).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 14)
            .onChange(of: setupApp) { copied = false }
        }
    }

    private var calendarDetail: String {
        if let message = calendar.message { return message }
        if calendar.connected { return "Connected. Reads events on your calendars, read-only. EsyType can’t change them." }
        if calendar.connecting { return "Waiting for you to finish in your browser…" }
        return "Read-only access to your upcoming events (the next 7 days)."
    }

    @ViewBuilder private var calendarControls: some View {
        if calendar.connected {
            HStack(spacing: 8) {
                PillButton(title: calendar.loading ? "Refreshing…" : "Refresh", systemImage: "arrow.clockwise") {
                    Task { await calendar.refresh() }
                }
                .disabled(calendar.loading)
                PillButton(title: "Disconnect…", danger: true) { confirmDisconnect = true }
            }
        } else if calendar.connecting {
            PillButton(title: "Cancel") { calendar.cancelConnect() }
        } else {
            AccentButton(title: "Connect") { calendar.connect() }
                .accessibilityHint("Opens Google in your browser to allow read-only calendar access")
        }
    }

    private var upcoming: some View {
        VStack(alignment: .leading, spacing: 0) {
            RowDivider()
            if calendar.events.isEmpty {
                Text(calendar.loading ? "Loading…" : "No events in the next 7 days.")
                    .font(.esy(13)).foregroundStyle(Brand.inkTertiary).padding(.vertical, 14)
            }
            ForEach(calendar.events.prefix(8)) { event in
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    Text(when(event)).font(.esy(12.5)).foregroundStyle(Brand.inkTertiary).frame(width: 150, alignment: .leading)
                    Text(event.title).font(.esy(13.5)).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 8)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var sharedSummary: String {
        guard let file = calendar.shared else { return "Nothing. AI apps get a message that EsyType isn’t sharing." }
        let what = file.details ? "titles, times and details" : "titles and times only"
        return "\(file.events.count) upcoming event\(file.events.count == 1 ? "" : "s"), \(what), as of \(file.sharedAt.formatted(date: .omitted, time: .shortened)). Refresh to update."
    }

    private func when(_ event: CalendarEvent) -> String {
        event.allDay ? event.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) + " · all day"
            : event.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
    }

    private var executable: String { Bundle.main.executableURL?.path ?? "/Applications/EsyType.app/Contents/MacOS/EsyType" }
    private var snippet: String { MCPServer.setup(for: setupApp, executable: executable) }

    private var setupHint: String {
        switch setupApp {
        case "Claude Code": "Run this in Terminal. Add --scope user to use it in every project."
        case "Cursor": "Add this to ~/.cursor/mcp.json (merge with any servers already there), then restart Cursor."
        default: "In Claude, open Settings ▸ Developer ▸ Edit Config and add this to claude_desktop_config.json (merge with any servers already there). Then quit and reopen Claude."
        }
    }
}
