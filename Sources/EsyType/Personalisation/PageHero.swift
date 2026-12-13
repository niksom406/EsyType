import SwiftUI

/// The poster banner at the top of each page: serif headline, one line of text, actions, and the voice wave.
/// Always the dark brand card (like the Dictation page). Its switch folds it into a small wave pill beside the page
/// title (and back); the choice is remembered per page.
struct PageHero<Actions: View>: View {
    let title: String?
    let headline: Text
    let message: String
    var dismissible = true
    var fillHeight = false
    @ViewBuilder let actions: Actions
    @AppStorage private var dismissed: Bool
    @Namespace private var space
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ id: String, title: String? = nil, headline: Text, message: String,
         dismissible: Bool = true, fillHeight: Bool = false, @ViewBuilder actions: () -> Actions) {
        self.title = title
        self.headline = headline
        self.message = message
        self.dismissible = dismissible
        self.fillHeight = fillHeight
        self.actions = actions()
        _dismissed = AppStorage(wrappedValue: false, "hero.dismissed.\(id)")
    }

    private var collapsed: Bool { dismissible && dismissed }

    private var shown: Binding<Bool> {
        Binding(get: { !dismissed }, set: { on in
            withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.55, dampingFraction: 0.82)) { dismissed = !on }
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if title != nil || collapsed {
                HStack(alignment: .center, spacing: 12) {
                    if let title { PageTitle(title) }
                    Spacer(minLength: 12)
                    if collapsed { pill }
                }
            }
            if !collapsed { card }
        }
    }

    /// The folded banner: a small wave and the switch to open it again.
    private var pill: some View {
        HStack(spacing: 10) {
            SpeakingWave(bars: 10, barWidth: 3, spacing: 3, height: 18).frame(width: 66)
            toggle.controlSize(.small)
        }
        .padding(.leading, 16).padding(.trailing, 10).frame(height: 40)
        .background { background.clipShape(Capsule()).matchedGeometryEffect(id: "hero", in: space) }
        .overlay(Capsule().stroke(.white.opacity(0.1)))
        .environment(\.colorScheme, .dark)
        .transition(.opacity.combined(with: .scale(scale: 0.6, anchor: .trailing)))
    }

    private var toggle: some View {
        Toggle("Show banner", isOn: shown).labelsHidden().toggleStyle(.wave)
            .help(dismissed ? "Show the banner" : "Fold the banner away")
    }

    private var background: some View {
        ZStack {
            // A recording booth at night (Windows 0.11.0): dark stage, the wave's blue and amber as soft light.
            LinearGradient(colors: [Color(hex: 0x161618), Color(hex: 0x0B0B0C)], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Brand.markBlue.opacity(0.28), .clear], center: .init(x: 0.82, y: 0.5), startRadius: 0, endRadius: 260)
            RadialGradient(colors: [Brand.markAmber.opacity(0.16), .clear], center: .init(x: 0.9, y: 0.3), startRadius: 0, endRadius: 200)
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 12) {
            headline.font(.esyDisplay(34)).tracking(-0.3).fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(message).font(.esy(14)).foregroundStyle(.white.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
            FlowRow(spacing: 8) { actions }.padding(.top, 8)
        }
    }

    private var card: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                // ideal = min, so the wave stays from about 450 pt wide (Dictation beside its numbers)
                words.frame(minWidth: 260, idealWidth: 260, maxWidth: 460, alignment: .leading).layoutPriority(1)
                SpeakingWave(bars: 26, barWidth: 4, spacing: 5, height: 140, fadeEdges: true)
                    .frame(minWidth: 120, idealWidth: 120, maxWidth: .infinity)
            }
            words.frame(maxWidth: .infinity, alignment: .leading) // too narrow for the wave: the words alone
        }
        .frame(maxHeight: fillHeight ? .infinity : nil) // Dictation: as tall as the numbers beside it
        .padding(34)
        .background { background.clipShape(RoundedRectangle(cornerRadius: 18)).matchedGeometryEffect(id: "hero", in: space) }
        .overlay(alignment: .topTrailing) { if dismissible { toggle.padding(18) } }
        .foregroundStyle(.white)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.08)))
        .environment(\.colorScheme, .dark)
        .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .topTrailing)))
    }
}

/// The hero's main action: a frosted button.
struct HeroButton: View {
    let title: String
    let action: () -> Void
    init(_ title: String, action: @escaping () -> Void) { self.title = title; self.action = action }

    var body: some View {
        Button(action: action) {
            Text(title).font(.esy(14, .semibold)).padding(.horizontal, 18).frame(height: 40)
                .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.2)))
        }
        .buttonStyle(.plain)
    }
}

/// A quieter chip beside the hero's button (an example word, a placeholder, a style).
struct HeroChip: View {
    let title: String
    var action: (() -> Void)?
    init(_ title: String, action: (() -> Void)? = nil) { self.title = title; self.action = action }

    var body: some View {
        let label = Text(title).font(.esy(14)).foregroundStyle(.white.opacity(0.7)).padding(.horizontal, 16).frame(height: 40)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
        if let action { Button(action: action) { label }.buttonStyle(.plain) } else { label }
    }
}

/// Lays children out left to right and wraps onto new lines (chips, actions).
struct FlowRow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += row + spacing; row = 0 }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            row = max(row, size.height)
        }
        return CGSize(width: min(widest, width), height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX { x = bounds.minX; y += row + spacing; row = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            row = max(row, size.height)
        }
    }
}

// MARK: - Shared page parts

/// A page section: glass card with a title row (title, count, actions).
struct SectionCard<Trailing: View, Content: View>: View {
    let title: String
    var count: Int?
    @ViewBuilder let trailing: Trailing
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 10) {
                Text(title).font(.esy(17, .semibold))
                if let count {
                    Text("\(count)").font(.esy(12, .semibold)).foregroundStyle(Brand.inkSecondary)
                        .padding(.horizontal, 8).padding(.vertical, 2).background(Brand.surfaceRaised, in: Capsule())
                }
                Spacer(minLength: 8)
                trailing
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .esyGlassCard(cornerRadius: 20, padded: false)
    }
}

extension SectionCard where Trailing == EmptyView {
    init(_ title: String, count: Int? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, count: count, trailing: { EmptyView() }, content: content)
    }
}

/// Capsule buttons for card headers. `danger` is the red outline used for Delete all.
struct PillButton: View {
    let title: String
    var systemImage: String?
    var danger = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label { Text(title) } icon: { if let systemImage { Image(systemName: systemImage) } }
                .labelStyle(.titleAndIcon)
                .font(.esy(13, .medium))
                .foregroundStyle(danger ? Brand.recording : Brand.ink)
                .padding(.horizontal, 14).frame(height: 32)
                .background(danger ? Brand.recording.opacity(0.08) : Brand.surfaceRaised, in: Capsule())
                .overlay(Capsule().stroke(danger ? Brand.recording.opacity(0.45) : Brand.hairline))
        }
        .buttonStyle(.plain)
    }
}

/// The accent action (Add, Add snippet).
struct AccentButton: View {
    let title: String
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(.esy(14, .semibold)).foregroundStyle(Brand.onAccent)
                .padding(.horizontal, 20).frame(height: 40)
                .background(enabled ? Brand.accent : Brand.accent.opacity(0.35), in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// Rounded search field used on every list.
struct SearchField: View {
    let prompt: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Brand.inkTertiary)
            TextField(prompt, text: $text).textFieldStyle(.plain).font(.esy(14)).accessibilityLabel(prompt)
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").frame(width: 32, height: 32).contentShape(Rectangle()) }
                    .buttonStyle(.plain).foregroundStyle(Brand.inkTertiary).accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 14).frame(height: 40)
        .background(Brand.surfaceRaised.opacity(0.6), in: Capsule())
        .overlay(Capsule().stroke(Brand.hairlineStrong))
    }
}

/// A labelled input: small capitals label above a rounded field.
struct FieldLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.esy(12.5, .medium)).foregroundStyle(Brand.inkTertiary) }
}

struct RoundedField: View {
    let label: String
    let prompt: String
    @Binding var text: String

    var body: some View {
        TextField(prompt, text: $text).textFieldStyle(.plain).font(.esy(15)).accessibilityLabel(label)
            .padding(.horizontal, 16).frame(height: 44)
            .background(Brand.surfaceRaised.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Brand.hairlineStrong))
    }
}

/// Empty list: icon in a circle, serif title, a line, and one action.
struct EmptyList: View {
    let symbol: String
    let title: String
    let message: String
    let action: String
    let perform: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 22)).frame(width: 60, height: 60)
                .background(Brand.surfaceRaised, in: Circle()).overlay(Circle().stroke(Brand.hairline))
            Text(title).font(.esyDisplay(26))
            Text(message).font(.esy(14)).foregroundStyle(Brand.inkTertiary).multilineTextAlignment(.center)
            Button(action: perform) {
                Text(action).font(.esy(14, .semibold)).foregroundStyle(Brand.canvas)
                    .padding(.horizontal, 20).frame(height: 40).background(Brand.ink, in: Capsule())
            }
            .buttonStyle(.plain).padding(.top, 4)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 28)
    }
}

/// A short status line under a card (saved to Downloads, imported, errors) with an optional Show in Finder.
struct StatusLine: View {
    let text: String
    var file: URL?

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: file == nil ? "info.circle" : "checkmark.circle.fill")
                .foregroundStyle(file == nil ? Brand.inkTertiary : Brand.success)
            Text(text).font(.esy(13)).foregroundStyle(Brand.inkSecondary)
            if let file {
                Button { Downloads.reveal(file) } label: { Text("Show in Finder").frame(minHeight: 32).contentShape(Rectangle()) }.buttonStyle(.plain).font(.esy(13, .semibold))
                    .foregroundStyle(Brand.accentInk)
            }
        }
        .transition(.opacity)
    }
}

/// A setting row: text on the left, switch on the right edge.
struct SwitchRow: View {
    let title: String
    var detail: String?
    @Binding var isOn: Bool

    init(_ title: String, detail: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.detail = detail
        _isOn = isOn
    }

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.esy(14, .medium)).fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(detail).font(.esy(12)).foregroundStyle(Brand.inkTertiary).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            Toggle(title, isOn: $isOn).labelsHidden().toggleStyle(.wave)
        }
        .accessibilityElement(children: .combine)
    }
}
