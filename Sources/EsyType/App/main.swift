import AppKit
import EsyTypeCore

// AppKit lifecycle (ARCHITECTURE ADR-10): explicit control of the status item, windows and overlay panel.
// Launched by an AI app as its local MCP server (ADR-30): stdio only, no windows, no network.
if CommandLine.arguments.dropFirst().first == "--mcp" {
    let server = MCPServer(share: .standard)
    while let line = readLine() {
        guard !line.isEmpty, let reply = server.reply(to: line) else { continue }
        FileHandle.standardOutput.write(Data((reply + "\n").utf8))
    }
    exit(0)
}

Pref.registerDefaults() // before anything reads a preference

#if DEBUG
if Snapshots.runIfRequested() || MeetingProbe.runIfRequested() { exit(0) }
#endif

let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.run()
