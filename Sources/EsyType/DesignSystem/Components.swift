import SwiftUI

// MARK: - Glass

extension View {
    /// EsyAI "liquid glass": native Liquid Glass on macOS 26, a material with a hairline edge on 14–15,
    /// and an opaque surface when Reduce Transparency is on.
    func esyGlass<S: Shape>(in shape: S, tint: Color? = nil) -> some View {
        modifier(GlassModifier(shape: shape, tint: tint))
    }

    /// The Windows card: panel colour, hairline edge, 16 pt corners, 18×20 padding.
    func esyCard() -> some View { esyGlassCard() }
}

extension EnvironmentValues {
    /// Draws the macOS 14–15 material instead of Liquid Glass (offscreen snapshots can't capture Liquid Glass).
    var esyGlassFallback: Bool {
        get { self[GlassFallbackKey.self] }
        set { self[GlassFallbackKey.self] = newValue }
    }
}

private struct GlassFallbackKey: EnvironmentKey { static let defaultValue = false }

private struct GlassModifier<S: Shape>: ViewModifier {
    let shape: S
    let tint: Color?
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.esyGlassFallback) private var forceFallback

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(Brand.surfaceRaised, in: shape)
                .overlay(shape.stroke(Brand.hairlineStrong, lineWidth: 1))
        } else if #available(macOS 26, *), !forceFallback {
            content.glassEffect(.regular.tint(tint), in: shape)
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .background(tint ?? .clear, in: shape)
                .overlay(shape.stroke(
                    LinearGradient(colors: [.white.opacity(0.35), .white.opacity(0.05), .white.opacity(0.2)],
                                   startPoint: .top, endPoint: .bottom),
                    lineWidth: 1))
        }
    }
}

// MARK: - Buttons

/// Solid light capsule, the site's "Get Started" style. One per screen, for the main action.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Styled(configuration: configuration) }

    private struct Styled: View {
        let configuration: Configuration
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.esy(13, .medium))
                .foregroundStyle(Brand.onAccent)
                .padding(.horizontal, 16)
                .frame(minHeight: 34)
                .background(Brand.accent, in: Capsule())
                .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
                .contentShape(Capsule())
        }
    }
}

/// Glass capsule for secondary actions.
struct GlassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Styled(configuration: configuration) }

    private struct Styled: View {
        let configuration: Configuration
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.esy(13, .medium))
                .padding(.horizontal, 16)
                .frame(minHeight: 32)
                .esyGlass(in: Capsule())
                .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
                .contentShape(Capsule())
        }
    }
}

// MARK: - Brand elements

/// Vertical light bars, the EsyAI mark. `levels` are 0...1 heights, oldest first.
/// The gradient spans the whole height, so short bars show the middle of the blue→amber range, like the mark.
struct LevelBars: View {
    var levels: [Float]
    var barWidth: CGFloat = 2
    var spacing: CGFloat = 2
    var height: CGFloat = 28
    var fill: AnyShapeStyle = AnyShapeStyle(Brand.markGradient)

    var body: some View {
        Rectangle()
            .fill(fill)
            .mask {
                HStack(alignment: .center, spacing: spacing) {
                    ForEach(levels.indices, id: \.self) { index in
                        Capsule().frame(width: barWidth, height: max(barWidth + 1, CGFloat(levels[index]) * height))
                    }
                }
            }
            .frame(width: CGFloat(levels.count) * (barWidth + spacing) - spacing, height: height)
            .accessibilityHidden(true)
    }
}

/// The static brand mark: a waveform envelope of bars.
struct BrandMark: View {
    var bars = 18
    var barWidth: CGFloat = 3
    var spacing: CGFloat = 3
    var height: CGFloat = 72

    var body: some View {
        LevelBars(levels: Self.envelope(count: bars), barWidth: barWidth, spacing: spacing, height: height)
    }

    static func envelope(count: Int) -> [Float] {
        (0..<count).map { i in
            let x = Double(i) / Double(max(count - 1, 1))
            return Float(0.2 + 0.8 * sin(x * .pi) * (0.72 + 0.28 * cos(Double(i) * 1.3)))
        }
    }
}

/// A keyboard key, for showing shortcuts.
struct KeyCap: View {
    let label: String

    init(_ label: String) { self.label = label }

    var body: some View {
        Text(label)
            .font(.esyMono(12, .semibold))
            .foregroundStyle(Brand.ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Brand.surfaceRaised, in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Brand.hairlineStrong))
    }
}

/// Small label above a section, in sentence case (Windows 0.11.0: no capital-letter labels).
struct Eyebrow: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.esy(12.5, .medium, relativeTo: .caption))
            .foregroundStyle(Brand.inkTertiary)
    }
}

/// The Liquid Glass switch from Windows 0.11.0: a glass capsule knob on a blue-to-amber track when on.
struct WaveSwitchStyle: ToggleStyle {
    /// Off for switches in rows that already show their title; the label is still read by VoiceOver.
    var showsLabel = false

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 10) {
                if showsLabel { configuration.label }
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule().fill(configuration.isOn ? AnyShapeStyle(Brand.waveFlat) : AnyShapeStyle(Brand.accentSoft))
                        .overlay(Capsule().strokeBorder(configuration.isOn ? Color.black.opacity(0.15) : Brand.hairline))
                    Capsule().fill(LinearGradient(colors: [.white, Color(hex: 0xEEF0F3)], startPoint: .top, endPoint: .bottom))
                        .frame(width: 32, height: 24)
                        .shadow(color: .black.opacity(0.3), radius: 2.5, y: 1)
                        .padding(3)
                }
                .frame(width: 52, height: 30)
                .animation(.spring(response: 0.25, dampingFraction: 0.8), value: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

extension ToggleStyle where Self == WaveSwitchStyle {
    static var wave: WaveSwitchStyle { WaveSwitchStyle() }
    static var waveLabelled: WaveSwitchStyle { WaveSwitchStyle(showsLabel: true) }
}

/// Marks placeholder content in this preview build so it is never mistaken for real data.
struct PreviewBadge: View {
    var text = "Preview"

    var body: some View {
        Text(text.uppercased())
            .font(.esy(10, .semibold, relativeTo: .caption2))
            .tracking(0.5)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .foregroundStyle(Brand.warning)
            .overlay(Capsule().stroke(Brand.warning.opacity(0.6)))
            .accessibilityLabel(text == "Preview" ? "Preview, not real data" : text) // "Beta" and "Soon" read as themselves
    }
}

// MARK: - Glass and motion

/// macOS's behind-window blur, the Mac counterpart of Windows' Mica: the desktop shows softly through the window.
struct WindowGlass: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

/// A looping waveform in the brand gradient, like a speaking voice. Still when Reduce Motion is on or EsyType is in
/// the background (so it costs nothing while you dictate into another app).
struct SpeakingWave: NSViewRepresentable {
    var bars = 36
    var barWidth: CGFloat = 4
    var spacing: CGFloat = 4
    var height: CGFloat = 120
    var fadeEdges = false

    func makeNSView(context: Context) -> WaveView { WaveView() }

    func updateNSView(_ view: WaveView, context: Context) {
        (view.bars, view.barWidth, view.spacing, view.waveHeight, view.fadeEdges) = (bars, barWidth, spacing, height, fadeEdges)
        view.appearance = NSAppearance(named: context.environment.colorScheme == .dark ? .darkAqua : .aqua) // e.g. the dark hero
        view.needsLayout = true
        view.needsDisplay = true
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: WaveView, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? CGFloat(bars) * (barWidth + spacing), height: height)
    }
}

/// Draws the wave itself. Plain AppKit drawing on a display link: a frame repaints only these pixels and never
/// makes SwiftUI lay out or re-render the page around it (that made long pages lag).
final class WaveView: NSView {
    var bars = 36, barWidth: CGFloat = 4, spacing: CGFloat = 4, waveHeight: CGFloat = 120, fadeEdges = false
    private var link: CADisplayLink?
    private let fade = CAGradientLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        fade.startPoint = CGPoint(x: 0, y: 0.5)
        fade.endPoint = CGPoint(x: 1, y: 0.5)
        fade.colors = [NSColor.clear.cgColor, NSColor.black.cgColor, NSColor.black.cgColor, NSColor.clear.cgColor]
    }

    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? { nil } // clicks go to whatever is underneath

    override func viewDidMoveToWindow() {
        link?.invalidate()
        link = nil
        guard window != nil else { return }
        let link = displayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    private var animating: Bool {
        NSApp.isActive && window?.occlusionState.contains(.visible) == true
            && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    @objc private func tick() { if animating { needsDisplay = true } }

    override func layout() {
        super.layout()
        fade.frame = bounds
        layer?.mask = fadeEdges ? fade : nil
    }

    override func draw(_ dirtyRect: NSRect) {
        let t = animating ? CACurrentMediaTime() : 1.3
        // As many bars as fit, so the wave fills its space at any window size.
        let count = max(8, min(bars * 3, Int((bounds.width + spacing) / (barWidth + spacing))))
        let left = (bounds.width - CGFloat(count) * (barWidth + spacing) + spacing) / 2
        let path = NSBezierPath()
        for i in 0..<count {
            let x = Double(i) / Double(count)
            // Syllable-sized ripples inside slower phrases, fading towards both ends.
            let phrase = 0.55 + 0.45 * sin(t * 1.1 + x * 5)
            let syllable = 0.5 + 0.5 * sin(t * 6.3 + x * 19)
            let h = waveHeight * max(0.08, sin(x * .pi) * (0.25 + 0.75 * phrase * syllable))
            path.appendRoundedRect(NSRect(x: left + CGFloat(i) * (barWidth + spacing), y: (bounds.height - h) / 2, width: barWidth, height: h),
                                   xRadius: barWidth / 2, yRadius: barWidth / 2)
        }
        path.addClip()
        // Amber at the top, the accent in the middle, blue at the bottom.
        NSGradient(colors: [NSColor(Brand.markAmber), NSColor(Brand.markMid), NSColor(Brand.markBlue)])?
            .draw(in: NSRect(x: 0, y: (bounds.height - waveHeight) / 2, width: bounds.width, height: waveHeight), angle: -90)
    }
}

/// The window's background: frosted glass tinted with the theme colour, solid when Reduce Transparency is on.
struct WindowBackground: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if reduceTransparency {
            ZStack { Brand.canvas; WindowGlow() }
        } else {
            ZStack { WindowGlass(); Brand.canvas.opacity(0.62); WindowGlow() }
        }
    }
}

/// The window's light (Windows 0.13.0): soft blue at the top left, amber at the bottom right; cards and sidebar let it through.
struct WindowGlow: View {
    var body: some View {
        ZStack {
            EllipticalGradient(colors: [Color(light: 0xBCD3EA, dark: 0x24476B, lightAlpha: 0.28, darkAlpha: 0.3), .clear],
                               center: UnitPoint(x: 0.08, y: 0.12), endRadiusFraction: 0.65)
            EllipticalGradient(colors: [Color(light: 0xEFD6BD, dark: 0x6A4626, lightAlpha: 0.28, darkAlpha: 0.26), .clear],
                               center: UnitPoint(x: 0.9, y: 0.88), endRadiusFraction: 0.6)
        }
        .allowsHitTesting(false)
    }
}

private struct GlassCard: ViewModifier {
    let cornerRadius: CGFloat
    let padded: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        content
            .padding(.vertical, padded ? 18 : 0).padding(.horizontal, padded ? 20 : 0)
            .background(reduceTransparency ? Brand.surface : Brand.glassStrong, in: shape)
            .overlay(shape.stroke(reduceTransparency ? Brand.hairline : Brand.glassEdge))
            .overlay(shape.stroke(Brand.hairline)) // keeps the edge visible on light glass
            .shadow(color: .black.opacity(0.06), radius: 10, y: 3)
    }
}

extension View {
    /// A Windows-style glass panel: translucent tint, bright edge, 16 pt corners.
    func esyGlassCard(cornerRadius: CGFloat = 16, padded: Bool = true) -> some View {
        modifier(GlassCard(cornerRadius: cornerRadius, padded: padded))
    }
}

// MARK: - Meters (Windows 0.11.0: small meters in the wave's colours beside your numbers)

/// Bars for a run of totals, oldest first, lit by the wave; an empty period is a faint stub.
struct WaveMeter: View {
    let values: [Int]
    var height: CGFloat = 20

    var body: some View {
        let top = CGFloat(max(1, values.max() ?? 1))
        Brand.waveBar // one gradient under all the bars, so short bars stay blue
            .mask {
                HStack(alignment: .bottom, spacing: 2) {
                    ForEach(values.indices, id: \.self) { index in
                        let value = CGFloat(values[index])
                        RoundedRectangle(cornerRadius: 1.5)
                            .frame(height: value > 0 ? max(height * 0.12, height * value / top) : height * 0.08)
                            .opacity(value > 0 ? 1 : 0.3)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .frame(height: height)
            .accessibilityHidden(true)
    }
}

/// "Speaking 143 / Typing 40": your dictation speed against your typing speed.
struct VersusBars: View {
    let speaking: Int
    let typing: Int

    var body: some View {
        let top = CGFloat(max(1, speaking, typing))
        VStack(spacing: 6) {
            row("Speaking", speaking, Brand.waveFlat, CGFloat(speaking) / top)
            row("Typing", typing, Brand.accentSoft, CGFloat(typing) / top)
        }
        .accessibilityHidden(true)
    }

    private func row(_ label: String, _ value: Int, _ fill: some ShapeStyle, _ share: CGFloat) -> some View {
        HStack(spacing: 8) {
            Text(label).frame(width: 56, alignment: .leading)
            GeometryReader { box in Capsule().fill(fill).frame(width: max(6, box.size.width * share)) }.frame(height: 6)
            Text("\(value)").fontWeight(.medium).foregroundStyle(Brand.inkSecondary).frame(width: 30, alignment: .trailing)
        }
        .font(.esy(11.5)).foregroundStyle(Brand.inkTertiary).monospacedDigit()
    }
}

/// Seven short capsules, lit along the wave for each day of the streak (up to a week).
struct StreakMeter: View {
    let days: Int

    var body: some View {
        Brand.waveFlat.mask {
            HStack(spacing: 3) { ForEach(0..<7, id: \.self) { Capsule().opacity($0 < days ? 1 : 0.15) } }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}
