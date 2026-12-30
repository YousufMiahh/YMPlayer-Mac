import SwiftUI

/// The apps' one material: a pane of glass. A soft diagonal sheen, a bright edge where the light
/// catches the top, and see-through enough for the coloured background to come through.
enum GlassKind { case pane, tile, focus, sheet }

private struct GlassBody: View {
    let kind: GlassKind
    let radius: CGFloat
    @Environment(\.colorScheme) private var scheme

    private var sheen: [Color] {
        let w = { (a: Double) in Color.white.opacity(a) }
        if scheme == .dark {
            switch kind {
            case .focus: return [w(0.98), w(0.90), w(0.85)]
            case .tile: return [w(0.30), w(0.20), w(0.23)]
            case .sheet: return [w(0.16), w(0.05), w(0.10)]
            case .pane: return [w(0.17), w(0.06), w(0.11)]
            }
        }
        switch kind {
        case .focus: return [Color(hex: 0x34343A), Color(hex: 0x1D1D1F), Color(hex: 0x26262A)]
        case .tile: return [w(0.95), w(0.85), w(0.90)]
        case .sheet: return [w(0.50), w(0.15), w(0.25)]
        case .pane: return [w(0.70), w(0.40), w(0.55)]
        }
    }

    private var edge: [Color] {
        if kind == .focus { return [.white.opacity(0.9), .white.opacity(scheme == .dark ? 0.8 : 0.1), .white.opacity(0.3)] }
        return scheme == .dark ? [.white.opacity(0.45), .white.opacity(0.14), .white.opacity(0.19)]
            : [.white, .white.opacity(0.4), .black.opacity(0.14)]
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack {
            if kind == .sheet { // over video, artwork and other panes: a real blur
                shape.fill(.ultraThinMaterial)
                shape.fill(scheme == .dark ? Color(hex: 0x171930).opacity(0.55) : Color(hex: 0xF4F4FA).opacity(0.55))
            }
            shape.fill(LinearGradient(colors: sheen, startPoint: .topLeading, endPoint: .bottomTrailing))
            shape.strokeBorder(LinearGradient(colors: edge, startPoint: .top, endPoint: .bottom), lineWidth: 1)
        }
        .allowsHitTesting(false)
    }
}

extension View {
    func glass(_ radius: CGFloat, _ kind: GlassKind = .pane) -> some View { background(GlassBody(kind: kind, radius: radius)) }
}

/// A glass pill.
struct GlassButton: ButtonStyle {
    var kind: GlassKind = .pane
    @Environment(\.controlSize) private var size
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration c: Configuration) -> some View {
        GlassButtonBody(c: c, kind: kind, large: size == .large, enabled: enabled)
    }
}

private struct GlassButtonBody: View {
    let c: ButtonStyleConfiguration
    let kind: GlassKind
    let large: Bool
    let enabled: Bool
    @State private var hover = false

    var body: some View {
        c.label
            .font(.system(size: large ? 14 : 13, weight: .semibold))
            .lineLimit(1)
            .foregroundStyle(kind == .focus ? Theme.onFocus : Color.primary)
            .padding(.horizontal, large ? 17 : 13)
            .frame(height: large ? 38 : 30)
            .glass(large ? 19 : 15, kind == .pane && hover && enabled ? .tile : kind)
            .brightness(kind == .focus && hover ? -0.06 : 0)
            .opacity(enabled ? 1 : 0.45)
            .scaleEffect(c.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: c.isPressed)
            .animation(.easeOut(duration: 0.12), value: hover)
            .contentShape(Capsule())
            .onHover { hover = $0 }
    }
}

extension ButtonStyle where Self == GlassButton {
    static var glassy: GlassButton { GlassButton() }
    /// The main thing to press: white glass (dark in the light theme).
    static var primary: GlassButton { GlassButton(kind: .focus) }
}

/// One of a few to choose from (All, Live TV, Movies, Series).
struct GlassChip: View {
    let title: String
    let on: Bool
    let pick: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: pick) {
            Text(title)
                .font(.system(size: 13, weight: on ? .semibold : .medium))
                .foregroundStyle(on ? Color.primary : Color.secondary)
                .padding(.horizontal, 16)
                .frame(height: 32)
                .glass(16, on || hover ? .tile : .pane)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

/// The red "New Episode" on a series.
struct NewBadge: View {
    var size: CGFloat = 11

    var body: some View {
        Text("New Episode")
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(.white)
            .fixedSize()
            .padding(.horizontal, size * 0.75)
            .padding(.vertical, size * 0.3)
            .background(Color(hex: 0xE03A4E).opacity(0.95), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}
