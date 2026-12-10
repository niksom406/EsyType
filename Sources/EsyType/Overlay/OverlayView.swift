import SwiftUI

struct OverlayView: View {
    let model: OverlayModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var copied = false

    var body: some View {
        ZStack {
            if model.isVisible {
                pill.transition(reduceMotion ? .opacity : .scale(scale: 0.9).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.colorScheme, .dark)
    }

    private var pill: some View {
        HStack(spacing: 12) {
            StatusDot(color: dotColor, pulsing: isRecording && !reduceMotion)
            content
            if model.phase == .handsFree {
                CircleButton(label: "Stop and insert", action: model.onStop) {
                    RoundedRectangle(cornerRadius: 2).fill(Brand.recording).frame(width: 9, height: 9)
                }
            }
            if let cancelLabel {
                CircleButton(label: cancelLabel, action: model.onCancel) {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
                }
            }
        }
        .font(.esy(13, .medium))
        .foregroundStyle(Brand.ink)
        .padding(.leading, 16)
        .padding(.trailing, cancelLabel == nil ? 18 : 7)
        .frame(height: 46)
        .background { PillGlass() }
        .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.85), value: model.phase)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("EsyType")
    }

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .listening, .handsFree:
            LevelBars(levels: reduceMotion ? BrandMark.envelope(count: 28) : model.levels.values)
            if let notice = model.notice {
                Text(notice).font(.esy(12, .semibold)).foregroundStyle(Brand.warning)
            } else if model.phase == .handsFree {
                Text("Hands-free").font(.esy(12)).foregroundStyle(Brand.inkSecondary)
            }
            Text(timer).font(.esyMono(12)).foregroundStyle(Brand.inkSecondary)
                .accessibilityLabel("Recording time \(timer)")
        case .transcribing:
            TranscribingBars(paused: reduceMotion)
            Text("Transcribing…")
        case .typed(let app):
            Text("Typed into \(app)").lineLimit(1)
            HStack(spacing: 6) {
                CapsuleButton(title: copied ? "Copied" : "Copy") {
                    model.onCopy()
                    copied = true
                    Task { try? await Task.sleep(for: .seconds(1.5)); copied = false }
                }
                if model.hasOriginal {
                    CapsuleButton(title: "Use original", action: model.onOriginal)
                        .accessibilityHint("Replaces the text with exactly what the speech engine heard")
                }
                CapsuleButton(title: "Undo", prominent: true, action: model.onUndo)
                    .accessibilityHint("Removes the text EsyType just typed")
            }
            .fixedSize()
        case .undone:
            Text("Dictation undone")
        case .suggest(let wanted):
            Text("Add “\(wanted)” to your dictionary?").lineLimit(1)
            CapsuleButton(title: "Add", prominent: true, action: model.onAdd).fixedSize()
                .accessibilityHint("Adds the word you fixed, so it’s spelled your way next time")
        case .added:
            Text("Added to your dictionary")
        case .copied:
            Text("Copied. Press ⌘V to paste")
        case .error(let message):
            Text(message)
        }
    }

    private var isRecording: Bool { model.phase == .listening || model.phase == .handsFree }

    private var dotColor: Color {
        switch model.phase {
        case .listening, .handsFree: Brand.recording
        case .transcribing: Brand.inkSecondary
        case .typed, .undone, .added: Brand.success
        case .suggest: Brand.accent
        case .copied, .error: Brand.warning
        }
    }

    private var cancelLabel: String? {
        switch model.phase {
        case .listening, .handsFree, .transcribing: "Cancel dictation"
        case .copied, .error: "Dismiss"
        case .undone, .added: nil
        case .suggest: "Not now"
        case .typed: "Dismiss"
        }
    }

    private var timer: String {
        let seconds = Int(model.elapsed)
        return "\(seconds / 60):" + String(format: "%02d", seconds % 60)
    }
}

/// Low bars with a highlight sweeping left to right: EsyAI's shimmer, used while transcribing.
private struct TranscribingBars: View {
    let paused: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: paused)) { context in
            let sweep = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.4) / 1.4
            LevelBars(levels: (0..<28).map { i in Float(0.18 + 0.4 * max(0, 1 - abs(Double(i) / 27 - sweep) * 5)) },
                      fill: AnyShapeStyle(Brand.inkTertiary))
        }
    }
}

private struct StatusDot: View {
    let color: Color
    let pulsing: Bool
    @State private var dim = false

    var body: some View {
        Circle().fill(color).frame(width: 8, height: 8)
            .opacity(pulsing && dim ? 0.6 : 1)
            .animation(pulsing ? .easeInOut(duration: 0.8).repeatForever() : .default, value: dim)
            .onAppear { dim = true }
            .accessibilityHidden(true)
    }
}

private struct CircleButton<Icon: View>: View {
    let label: String
    let action: () -> Void
    @ViewBuilder let icon: Icon

    var body: some View {
        Button(action: action) { icon.frame(width: 32, height: 32).background(.white.opacity(0.1), in: Circle()).overlay(Circle().stroke(.white.opacity(0.12))).contentShape(Circle()) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .help(label)
    }
}

struct CapsuleButton: View {
    let title: String
    var prominent = false
    /// 0...1: a countdown filling the button from the left in the wave's colours (prominent buttons; ADR-41).
    var fill: Double = 0
    let action: () -> Void
    /// The wave's amber, white and blue, light enough that the dark label stays readable over them.
    private static let waveFill = LinearGradient(colors: [Brand.markAmber.opacity(0.6), .white, Brand.markBlue.opacity(0.45)],
                                                 startPoint: .leading, endPoint: .trailing)

    var body: some View {
        Button(action: action) {
            Text(title).font(.esy(13, .semibold)).foregroundStyle(prominent ? Brand.canvas : Brand.ink)
                .padding(.horizontal, 13).frame(height: 32)
                .background {
                    if fill > 0 {
                        // Stretched over the filled part only, so its edge is always the blue and never lost in the white.
                        GeometryReader { box in Rectangle().fill(Self.waveFill).frame(width: box.size.width * min(1, fill)) }
                    }
                }
                .background(prominent ? Brand.ink : .white.opacity(0.12))
                .clipShape(Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// The pill's surface (owner decision, 25 Nov 2026): a capsule with a light frost. Mostly dark over a real blur of
/// what's behind, a faint top sheen, a thin light edge, and a shadow only outside it (inside, it would grey the glass).
struct PillGlass: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @AppStorage(Pref.overlayGlass) private var glass = Pref.overlayGlassRecommended
    static let tint = Color(hex: 0x101015)

    var body: some View {
        ZStack {
            Capsule().fill(.black).shadow(color: .black.opacity(0.4), radius: 14, y: 6)
                .mask { Rectangle().padding(-60).overlay { Capsule().blendMode(.destinationOut) }.compositingGroup() }
            if reduceTransparency {
                Capsule().fill(Self.tint)
            } else {
                // The blur is dark grey itself: below the recommended glass it fades too, or the pill hardly lightens.
                BehindWindowBlur(alpha: min(1, glass / Pref.overlayGlassRecommended))
                // Settings ▸ General ▸ Pill and prompt glass; the recommended 70% keeps 4.5:1 text over a white window.
                Capsule().fill(Self.tint.opacity(glass))
            }
            Capsule().fill(LinearGradient(colors: [.white.opacity(0.14), .white.opacity(0.02)], startPoint: .top, endPoint: .center))
            Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.42), .white.opacity(0.14)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
        }
        .allowsHitTesting(false)
    }
}

/// macOS's own blur of whatever is behind the pill's window, cut to a capsule.
private struct BehindWindowBlur: NSViewRepresentable {
    var alpha = 1.0

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        let radius = 23.0 // half the pill's height; the middle stretches
        let mask = NSImage(size: NSSize(width: radius * 2 + 1, height: radius * 2), flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        mask.capInsets = NSEdgeInsets(top: 0, left: radius, bottom: 0, right: radius)
        mask.resizingMode = .stretch
        view.maskImage = mask
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) { view.alphaValue = alpha }
}
