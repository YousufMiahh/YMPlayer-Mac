import SwiftUI

/// The same look as the TV and phone apps, in their dark and light themes: near-black navy (or
/// soft grey), system blue, see-through surfaces. Each colour follows the app's light / dark mode.
enum Theme {
    static let accent = Color(hex: 0x0A84FF)            // system blue
    static let pink = Color(hex: 0xFF453A)              // hearts (the apps' red)
    static let bg = dyn(ns(0x0A0B12), ns(0xF2F2F7))
    static let card = dyn(.white.withAlphaComponent(0.10), .black.withAlphaComponent(0.07))     // SURFACE
    static let cardHi = dyn(.white.withAlphaComponent(0.18), .black.withAlphaComponent(0.13))   // SURFACE_HI
    static let text2 = dyn(ns(0xEBEBF5, 0.60), ns(0x3C3C43, 0.60))
    static let text3 = dyn(ns(0xEBEBF5, 0.30), ns(0x3C3C43, 0.36))
    static let focus = dyn(.white, ns(0x1D1D1F))         // the TV app's focus highlight
    static let onFocus = dyn(ns(0x0B0B0F), .white)
    /// A critically damped spring (no overshoot): it starts from wherever things are and at the speed
    /// they're already moving, so a transition can be interrupted and turned round without a jump.
    static let ease = Animation.spring(response: 0.36, dampingFraction: 1)

    static func ns(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    /// One colour for dark mode, another for light.
    static func dyn(_ dark: NSColor, _ light: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { ap in ap.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light })
    }

    /// Settings → Appearance: 0 = match the Mac, 1 = light, 2 = dark.
    static func applyAppearance(_ mode: Int) {
        NSApp.appearance = mode == 1 ? NSAppearance(named: .aqua) : mode == 2 ? NSAppearance(named: .darkAqua) : nil
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// The apps' ambient background: pools of each section's colour, cross-fading as you move between sections (as on the TV and phone).
struct AmbientBackground: View {
    let page: Page
    @Environment(\.colorScheme) private var scheme

    static func base(_ p: Page) -> UInt32 {
        switch p {
        case .home: return 0x2A2F7A
        case .live: return 0x0F5C66
        case .movies: return 0x6A1F4A
        case .series: return 0x1F4E8C
        case .search: return 0x4A2A80
        case .downloads: return 0x1F5C7A
        case .settings: return 0x30358A
        }
    }

    /// Rich but calm (dark), or a pale wash (light): the same toning as the Android apps.
    static func tone(_ hex: UInt32, dark: Bool) -> NSColor {
        let c = Theme.ns(hex).usingColorSpace(.sRGB) ?? Theme.ns(hex)
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        if s < 0.12 { h = 228 / 360; s = 0.30 }
        if dark {
            s = min(0.85, max(0.35, max(s * 1.25, 0.35)))
            return NSColor(hue: h, saturation: s, brightness: h > 35 / 360 && h < 95 / 360 ? 0.42 : 0.56, alpha: 1) // yellows look far brighter than blues
        }
        s = min(0.32, max(0.10, s * 0.55))
        return NSColor(hue: h, saturation: s, brightness: 0.97, alpha: 1)
    }

    /// The second pool's colour: further round the wheel, and quieter.
    static func partner(_ c: NSColor, dark: Bool) -> NSColor {
        let h = c.hueComponent * 360
        let hue = (h + (h < 80 ? 302 : 58)).truncatingRemainder(dividingBy: 360) / 360 // warm colours go towards rose, not green
        return dark ? NSColor(hue: hue, saturation: c.saturationComponent, brightness: c.brightnessComponent * 0.86, alpha: 1)
            : NSColor(hue: hue, saturation: c.saturationComponent * 0.8, brightness: c.brightnessComponent, alpha: 1)
    }

    /// A pool of light with no visible edge.
    private static func pool(_ c: NSColor, _ center: UnitPoint, _ r: CGFloat) -> some View {
        let at: [(Double, Double)] = [(1, 0), (0.9, 0.2), (0.65, 0.4), (0.35, 0.6), (0.1, 0.8), (0, 1)]
        return EllipticalGradient(stops: at.map { Gradient.Stop(color: Color(nsColor: c).opacity($0.0), location: $0.1) },
                                  center: center, startRadiusFraction: 0, endRadiusFraction: r)
    }

    /// Two soft pools of light: the section's colour at the top left, a neighbouring one at the bottom right.
    static func glow(_ hex: UInt32, dark: Bool) -> some View {
        let top = tone(hex, dark: dark)
        return ZStack {
            pool(partner(top, dark: dark), UnitPoint(x: 0.90, y: 0.74), 0.75)
            pool(top, UnitPoint(x: 0.14, y: 0.06), 0.92)
        }
    }

    var body: some View {
        let dark = scheme == .dark
        ZStack {
            Theme.bg
            ForEach(Page.allCases) { p in
                AmbientBackground.glow(AmbientBackground.base(p), dark: dark).opacity(p == page ? 1 : 0)
            }
        }
        .animation(.easeInOut(duration: 0.7), value: page)
        .ignoresSafeArea()
    }
}

struct ProgressLine: View {
    let value: Double

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.25))
                Capsule().fill(Theme.accent).frame(width: g.size.width * max(0, min(1, value)))
            }
        }
        .frame(height: 4)
    }
}

/// Movie / series / episode poster with the title underneath.
struct PosterCard: View {
    @EnvironmentObject var store: AppStore
    let item: Item
    var width: CGFloat? = 150
    var title: String? = nil
    var subtitle: String? = nil
    var progress: Double? = nil
    var showTitle = true
    /// Home, Netflix-style: rest the pointer on it and it widens to 16:9, then plays (muted).
    var peek = false
    let action: () -> Void
    var extraMenu: (() -> AnyView)? = nil
    @State private var hover = false
    @State private var widened = false
    @State private var peekTask: Task<Void, Never>?
    @State private var peekArt: (logo: URL?, backdrop: URL?) = (nil, nil)
    @State private var peekInfo: Tmdb.Details?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Color.clear
                .aspectRatio(widened ? 16.0 / 9.0 : 2.0 / 3.0, contentMode: .fit)
                .frame(width: width.map { widened ? $0 * 1.5 * 16.0 / 9.0 : $0 })
                .glass(14)
                .overlay(
                    Text(item.displayTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(10)
                )
                .overlay(RemoteImage(url: item.posterURL, maxPixel: 480, of: item))
                .overlay {
                    if widened, let b = peekArt.backdrop { RemoteImage(url: b, maxPixel: 900).transition(.opacity) }
                }
                .overlay {
                    if widened && store.pagePreviewOwner == item.id { PagePreviewLayer(preview: store.preview) }
                }
                .overlay(alignment: .bottomLeading) { // the title's logo over the widened card
                    if widened, let l = peekArt.logo {
                        ZStack(alignment: .bottomLeading) {
                            LinearGradient(colors: [.black.opacity(0.7), .clear], startPoint: .bottom, endPoint: .center)
                            RemoteImage(url: l, maxPixel: 500, mode: .fit)
                                .frame(maxWidth: (width ?? 150) * 1.5 * 16 / 9 * 0.55, maxHeight: (width ?? 150) * 1.5 * 0.38, alignment: .bottomLeading)
                                .padding(12)
                        }
                        .transition(.opacity)
                    }
                }
                .overlay(alignment: .bottom) {
                    if let p = progress, p > 0 { ProgressLine(value: p).padding(10) }
                }
                .overlay(alignment: widened ? .topLeading : .bottom) { // at the foot of it, like Netflix
                    if store.hasNewEpisode(item) { NewBadge().padding(10).padding(.bottom, (progress ?? 0) > 0 ? 12 : 0) }
                }
                .overlay(alignment: .topTrailing) {
                    if store.isWatched(item) { WatchedBadge().padding(7) }
                }
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(hover ? Theme.focus : Color.clear, lineWidth: 3))
                .shadow(color: .black.opacity(hover ? 0.5 : 0.2), radius: hover ? 14 : 4, y: hover ? 6 : 3)
                .scaleEffect(hover ? 1.06 : 1)
            if widened, let d = peekInfo { // like Netflix: what it is, its age rating and the summary
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 10) {
                        Text(d.line(series: item.kind != .movie)).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                        if !d.cert.isEmpty { RatingBadge(cert: d.cert) }
                    }
                    if !d.overview.isEmpty {
                        Text(d.overview).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(3)
                    }
                }
                .frame(width: width.map { $0 * 1.5 * 16 / 9 }, alignment: .leading)
                .transition(.opacity)
            }
            if showTitle {
                Text(title ?? item.name)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                    .frame(maxWidth: width ?? .infinity, alignment: .leading)
                if let s = subtitle {
                    Text(s)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: width ?? .infinity, alignment: .leading)
                }
            }
        }
        .animation(.easeOut(duration: 0.22), value: hover)
        .contentShape(Rectangle())
        .onHover { h in
            hover = h
            if peek { schedulePeek(h) }
        }
        .onTapGesture {
            if peek { schedulePeek(false) }
            action()
        }
        .onDisappear { if peek { schedulePeek(false) } }
        .contextMenu {
            if item.kind != .episode {
                Button(store.isFavourite(item) ? "Remove from Favourites" : "Add to Favourites") { store.toggleFavourite(item) }
            }
            if item.kind == .movie || item.kind == .episode {
                Button(store.inQueue(item) ? "Remove from Queue" : "Add to Queue") { store.toggleQueue(item) }
                Button(store.isWatched(item) ? "Mark as Unwatched" : "Mark as Watched") { store.setWatched(item, !store.isWatched(item)) }
            }
            if let m = extraMenu { m() }
        }
        .help(item.name)
    }
}

extension PosterCard {
    /// On the card it widens straight away (with TMDB's backdrop and the title's logo), and the
    /// preview starts as soon as the pointer stays. Off the card: back.
    @MainActor fileprivate func schedulePeek(_ on: Bool) {
        peekTask?.cancel()
        peekTask = nil
        guard on, store.homePreviews, item.kind == .movie || item.kind == .series || item.kind == .episode else {
            if widened { withAnimation(Theme.ease) { widened = false } }
            store.stopPagePreview(owner: item.id)
            return
        }
        let it = item
        peekTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 120_000_000) // just passing over it doesn't count
            if Task.isCancelled { return }
            withAnimation(Theme.ease) { widened = true }
            Task { @MainActor in
                let d = await Tmdb.about(it, api: store.api)
                if !Task.isCancelled { withAnimation(.easeOut(duration: 0.25)) { peekArt = (d.logo, d.backdrop); peekInfo = d } }
            }
            try? await Task.sleep(nanoseconds: 450_000_000)
            if Task.isCancelled { return }
            await store.startCardPreview(it)
        }
    }
}

/// The muted preview's picture, faded in once it's actually playing.
struct PagePreviewLayer: View {
    @ObservedObject var preview: PlayerModel

    var body: some View {
        VideoSurface(video: preview.video)
            .opacity(preview.playing ? 1 : 0)
            .animation(.easeInOut(duration: 0.5), value: preview.playing)
            .allowsHitTesting(false)
    }
}

/// The ✓ in the corner of something you've watched.
struct WatchedBadge: View {
    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: 11, weight: .heavy))
            .foregroundStyle(Theme.onFocus)
            .frame(width: 22, height: 22)
            .background(Circle().fill(Theme.focus.opacity(0.95)))
            .shadow(color: .black.opacity(0.5), radius: 3)
    }
}

/// A channel: its logo on a card, name underneath.
struct ChannelCard: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var epg: EpgStore
    let item: Item
    var width: CGFloat? = 190
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Color.clear
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .frame(width: width)
                .glass(14)
                .overlay(
                    Text(initials(item.name))
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.tertiary)
                )
                .overlay(RemoteImage(url: item.iconURL, maxPixel: 320, mode: .fit, of: item).padding(16))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(hover ? Theme.focus : Color.clear, lineWidth: 3))
                .shadow(color: .black.opacity(hover ? 0.5 : 0), radius: 12, y: 5)
                .scaleEffect(hover ? 1.06 : 1)
            Text(item.name)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .frame(maxWidth: width ?? .infinity, alignment: .leading)
            if let p = epg.now(item.streamId) {
                Text(p.title)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: width ?? .infinity, alignment: .leading)
            }
        }
        .animation(.easeOut(duration: 0.15), value: hover)
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture(perform: action)
        .onAppear { epg.request(item) }
        .contextMenu {
            Button("Watch") { action() }
            Button(store.isFavourite(item) ? "Remove from Favourites" : "Add to Favourites") { store.toggleFavourite(item) }
            if store.data.recentChannels.contains(where: { $0.id == item.id }) {
                Button("Remove from Recently Watched") { store.removeRecent(item) }
            }
        }
        .help(item.name)
    }
}

func initials(_ s: String) -> String {
    let words = s.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
    return String(words.prefix(2).compactMap { $0.first }).uppercased()
}

/// A titled horizontal row (Netflix-style shelf).
struct Shelf<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(title).font(.system(size: 20, weight: .bold))
                if let s = subtitle { Text(s).foregroundStyle(.secondary) }
            }
            .padding(.horizontal, 28)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 16) { content() }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 10)
            }
        }
    }
}

/// Big rank number beside the poster, for the Top 10 rows.
struct RankedCard: View {
    let rank: Int
    let item: Item
    let action: () -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: -14) {
            OutlinedNumber(text: "\(rank)")
                .frame(minWidth: 60)
                .offset(y: 18)
            PosterCard(item: item, width: 128, showTitle: false, action: action)
        }
        .padding(.bottom, 6)
    }
}

struct EmptyState: View {
    let icon: String
    let title: String
    var message: String? = nil

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 40)).foregroundStyle(.tertiary)
            Text(title).font(.title3.weight(.semibold))
            if let m = message {
                Text(m).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 420)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

struct LoadingView: View {
    let text: String

    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text(text).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The category list on the left of Live TV, Movies and Series. Right-click to favourite or hide.
struct CategoryColumn: View {
    @EnvironmentObject var store: AppStore
    let kind: Kind
    @Binding var selection: String?
    @State private var renaming: Category?

    private struct Entry: Identifiable {
        let id: String
        let name: String
        let icon: String
        let favourite: Bool
        let category: Category?
    }

    private var entries: [Entry] {
        var out: [Entry] = [Entry(id: Special.favourites, name: "Favourites", icon: "heart.fill", favourite: true, category: nil)]
        if kind == .live { out.append(Entry(id: Special.recent, name: "Recently Watched", icon: "clock.arrow.circlepath", favourite: false, category: nil)) }
        out.append(Entry(id: Special.all, name: "All " + kind.title, icon: "square.grid.2x2", favourite: false, category: nil))
        let cats = store.visibleCategories(kind)
        for c in cats where store.isFavCategory(kind, c) {
            out.append(Entry(id: c.id, name: c.name, icon: "heart.fill", favourite: true, category: c))
        }
        for c in cats where !store.isFavCategory(kind, c) {
            out.append(Entry(id: c.id, name: c.name, icon: "folder", favourite: false, category: c))
        }
        return out
    }

    var body: some View {
        let list = entries
        VStack(spacing: 0) {
            Text("CATEGORIES")
                .font(.system(size: 11, weight: .semibold)).kerning(0.8)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 2)
            List(selection: $selection) {
                ForEach(list) { e in
                    Label {
                        Text(e.name).lineLimit(1)
                    } icon: {
                        Image(systemName: e.icon).foregroundStyle(e.favourite ? Theme.pink : Color.secondary)
                    }
                    .tag(e.id)
                    .swipeActions(edge: .trailing) { // two-finger swipe left on the trackpad: hide it
                        if let c = e.category {
                            Button(role: .destructive) {
                                if selection == c.id { selection = Special.all }
                                store.hideCategory(kind, c)
                            } label: { Label("Hide", systemImage: "eye.slash") }
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .contextMenu(forSelectionType: String.self) { ids in
                if let id = ids.first, let c = list.first(where: { $0.id == id })?.category {
                    Button(store.isFavCategory(kind, c) ? "Remove from Favourite Categories" : "Add to Favourite Categories") {
                        store.toggleFavCategory(kind, c)
                    }
                    Button("Rename…") { renaming = c }
                    Button("Hide This Category") {
                        if selection == c.id { selection = Special.all }
                        store.hideCategory(kind, c)
                    }
                }
            }
            Text("Right-click a category to favourite, rename or hide it, or swipe left to hide")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.vertical, 8)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity)
        }
        .glass(20)
        .padding(.leading, 16).padding(.vertical, 14)
        .sheet(item: $renaming) { c in RenameSheet(kind: kind, category: c).environmentObject(store) }
    }
}

/// Give a category your own name (blank or "Original Name" puts the provider's back).
struct RenameSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let kind: Kind
    let category: Category
    @State private var name = ""

    var body: some View {
        let original = store.originalName(kind, category)
        VStack(alignment: .leading, spacing: 14) {
            Text("Rename Category").font(.title3.bold())
            Text("Original name: " + original).font(.callout).foregroundStyle(.secondary)
            TextField("Name", text: $name)
                .textFieldStyle(.roundedBorder)
                .frame(width: 340)
                .onSubmit(save)
            HStack {
                Button("Original Name") {
                    store.renameCategory(kind, category, to: "")
                    dismiss()
                }
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save", action: save).keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .onAppear { name = category.name }
    }

    private func save() {
        store.renameCategory(kind, category, to: name)
        dismiss()
    }
}

/// Netflix-style rank number: the background colour inside, a light edge around it.
struct OutlinedNumber: View {
    let text: String

    var body: some View {
        let font = Font.system(size: 120, weight: .black, design: .rounded)
        let edge = Theme.dyn(Theme.ns(0xEBEBF5, 0.8), Theme.ns(0x3C3C43, 0.7))
        ZStack {
            ForEach(0..<16, id: \.self) { i in
                let a = Double(i) / 16 * 2 * .pi
                Text(text).font(font).foregroundStyle(edge).offset(x: 2.2 * cos(a), y: 2.2 * sin(a))
            }
            Text(text).font(font).foregroundStyle(Theme.bg)
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.5), radius: 6)
    }
}


/// The UK age rating as a round badge in the BBFC's colours ("15" pink, "18" red…).
struct RatingBadge: View {
    let cert: String

    var body: some View {
        let c = cert.uppercased()
        let bg: Color = c == "U" ? Color(hex: 0x00A651) : c == "PG" ? Color(hex: 0xFDB913)
            : (c == "12" || c == "12A") ? Color(hex: 0xF7941D) : c == "15" ? Color(hex: 0xE7378F)
            : (c == "18" || c == "R18") ? Color(hex: 0xE21D2B) : Color(hex: 0x555560)
        Text(cert)
            .font(.system(size: cert.count > 2 ? 8 : 10, weight: .heavy))
            .foregroundStyle(c == "PG" ? Color.black : Color.white)
            .frame(width: 22, height: 22)
            .background(bg, in: Circle())
    }
}
