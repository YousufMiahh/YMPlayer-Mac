import SwiftUI

struct LoginView: View {
    var isSheet = false
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var server = ""
    @State private var user = ""
    @State private var pass = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 18) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
            Text(isSheet ? "Add an Account" : "Welcome to YM Player").font(.system(size: 28, weight: .bold))
            Text("Sign in with the Xtream Codes details from your provider.").foregroundStyle(.secondary)
            VStack(spacing: 10) {
                TextField("Server address, e.g. http://example.com:8080", text: $server).modifier(LoginField())
                TextField("Username", text: $user).modifier(LoginField())
                SecureField("Password", text: $pass).modifier(LoginField())
                TextField("Name for this account (optional)", text: $name).modifier(LoginField())
            }
            .textFieldStyle(.plain)
            .frame(width: 400)
            .disableAutocorrection(true)
            if let e = error {
                Text(e).foregroundStyle(.red).multilineTextAlignment(.center).frame(maxWidth: 400)
            }
            HStack(spacing: 12) {
                if isSheet { Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction) }
                Button(action: signIn) {
                    Group {
                        if busy { ProgressView().controlSize(.small) } else { Text("Sign In") }
                    }
                    .frame(width: 120)
                }
                .buttonStyle(.primary)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .disabled(busy || server.trimmingCharacters(in: .whitespaces).isEmpty || user.isEmpty || pass.isEmpty)
            }
            if !isSheet {
                Text("Developed by Yousuf Miah").font(.caption).foregroundStyle(.tertiary).padding(.top, 20)
            }
        }
        .padding(36)
        .glass(30)
        .padding(30)
        .frame(minWidth: 540, minHeight: 540)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AmbientBackground(page: .home))
    }

    private func signIn() {
        busy = true
        error = nil
        let a = Account(name: name, server: XtreamAPI.normalize(server), user: user.trimmingCharacters(in: .whitespaces), pass: pass)
        Task {
            do {
                _ = try await XtreamAPI(a).login()
                store.addAccount(a)
                if isSheet { dismiss() }
            } catch {
                self.error = error.localizedDescription
            }
            busy = false
        }
    }
}

private struct LoginField: ViewModifier {
    func body(content: Content) -> some View {
        content.font(.system(size: 14)).padding(.horizontal, 16).frame(height: 42).glass(14)
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var dl: Downloader
    @AppStorage("liveFormat") private var liveFormat = "ts"
    @AppStorage("previewMode") private var previewMode = 2
    @AppStorage("homePreviews") private var homePreviews = true
    @AppStorage("homePreviewSound") private var homePreviewSound = false
    @AppStorage("appearance") private var appearance = 0
    @AppStorage("homeRowsVersion") private var homeRowsVersion = 0
    @AppStorage("subSize") private var subSize = 1
    @AppStorage("subColour") private var subColour = 0
    @AppStorage("subBackground") private var subBackground = false
    @AppStorage("subOpacity") private var subOpacity = 2
    @AppStorage("fixFrozen") private var fixFrozen = true
    @AppStorage("userAgent") private var userAgent = ""
    @State private var showAdd = false
    @State private var showTags = false
    @State private var showHidden = false

    private var tagsLabel: String {
        let n = store.data.hiddenTags.count
        return n == 0 ? "Showing everything" : "\(n) hidden"
    }

    static let sections = ["Account", "Sync", "Appearance", "Hide What You Don't Watch", "Home Screen", "Subtitles", "Playback", "Downloads", "Library", "Advanced", "About"]
    @State private var open = ProcessInfo.processInfo.environment["YM_SET"] ?? "Account"

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 2) {
                ForEach(SettingsView.sections, id: \.self) { n in SettingsTab(name: n, on: n == open) { open = n } }
            }
            .padding(8)
            .glass(20)
            .frame(width: 236)
            .padding(.leading, 24).padding(.top, 20)
            Form { pane }
                .id(open)
                .formStyle(.grouped)
                .scrollContentBackground(.hidden) // the ambient background shows through, as on the apps
        }
        .navigationTitle("Settings")
        .sheet(isPresented: $showAdd) { LoginView(isSheet: true).environmentObject(store) }
        .sheet(isPresented: $showTags) { TagsSheet().environmentObject(store) }
        .sheet(isPresented: $showHidden) { HiddenSheet().environmentObject(store) }
    }

    @ViewBuilder
    private var pane: some View {
        Group {
            switch open {
                case "Account":
                    Section("Account") {
                        if let i = store.accountInfo { Text(i).foregroundStyle(.secondary) }
                        ForEach(store.accounts) { a in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(a.label).fontWeight(.medium)
                                    Text(a.server).font(.caption).foregroundStyle(.secondary)
                                }
                                if a.id == store.currentId {
                                    Text("Signed in").font(.caption.bold())
                                        .padding(.horizontal, 7).padding(.vertical, 2)
                                        .background(Theme.accent.opacity(0.35), in: Capsule())
                                }
                                Spacer()
                                if a.id != store.currentId { Button("Switch") { store.switchTo(a.id) } }
                                Button(role: .destructive) { store.removeAccount(a.id) } label: { Image(systemName: "trash") }
                                    .buttonStyle(.borderless)
                                    .help("Remove this account")
                            }
                        }
                        Button("Add Account…") { showAdd = true }
                    }
                case "Sync":
                    SyncSettings(sync: store.sync)
                case "Appearance":
                    Section("Appearance") {
                        Picker("Theme", selection: $appearance) {
                            Text("Match my Mac").tag(0)
                            Text("Light").tag(1)
                            Text("Dark").tag(2)
                        }
                        .onChange(of: appearance) { Theme.applyAppearance($0) }
                    }
                case "Hide What You Don't Watch":
                    Section("Hide What You Don't Watch") {
                        LabeledContent("Countries & languages") {
                            Button(tagsLabel) { showTags = true }
                        }
                        LabeledContent("Hidden categories") {
                            Button("\(store.hiddenCategoryList().count) hidden") { showHidden = true }
                        }
                        Text("Right-click a category in Live TV, Movies or Series to favourite, rename or hide it. Things in categories you hide yourself still turn up in search.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                case "Home Screen":
                    Section("Home Screen") {
                        ForEach(HomeRows.all) { r in
                            Toggle(r.name, isOn: Binding(get: { HomeRows.shows(r.key) }, set: {
                                UserDefaults.standard.set($0, forKey: "home." + r.key)
                                homeRowsVersion += 1
                            }))
                        }
                        Picker("Film & series previews", selection: Binding(get: { homePreviews ? (homePreviewSound ? 2 : 1) : 0 }, set: { (m: Int) in
                            homePreviews = m != 0
                            homePreviewSound = m == 2
                        })) {
                            Text("Off").tag(0)
                            Text("On (muted)").tag(1)
                            Text("On with sound").tag(2)
                        }
                        Text("Rest the pointer on a film or series on Home and it plays a preview; something you're part way through plays behind its page.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if !store.data.recBlocked.isEmpty {
                            HStack {
                                Text("Because You Watched: \(store.data.recBlocked.count) turned off")
                                Spacer()
                                Button("Bring Back") {
                                    store.data.recBlocked = []
                                    Task { await store.loadRecs() }
                                }
                            }
                        }
                    }
                case "Subtitles":
                    Section("Subtitles") {
                        Picker("Size", selection: $subSize) {
                            ForEach(0..<SubtitleStyle.sizes.count, id: \.self) { Text(SubtitleStyle.sizes[$0]).tag($0) }
                        }
                        Picker("Colour", selection: $subColour) {
                            ForEach(0..<SubtitleStyle.colourNames.count, id: \.self) { Text(SubtitleStyle.colourNames[$0]).tag($0) }
                        }
                        Toggle("Background behind the text", isOn: $subBackground)
                        Picker("Background opacity", selection: $subOpacity) {
                            ForEach(0..<SubtitleStyle.opacityNames.count, id: \.self) { Text(SubtitleStyle.opacityNames[$0]).tag($0) }
                        }
                        .disabled(!subBackground)
                        HStack {
                            Spacer()
                            Text("This is how subtitles will look")
                                .font(.system(size: [15, 18, 22, 27][min(3, max(0, subSize))], weight: .bold))
                                .foregroundStyle(Color(hex: SubtitleStyle.colours[min(SubtitleStyle.colours.count - 1, max(0, subColour))]))
                                .shadow(color: subBackground ? .clear : .black, radius: 2)
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .background(Color.black.opacity(subBackground ? Double(SubtitleStyle.opacities[min(3, max(0, subOpacity))]) / 255 : 0))
                            Spacer()
                        }
                        .padding(.vertical, 14)
                        .background(LinearGradient(colors: [Color(hex: 0x3A4A5A), Color(hex: 0x1A2230)], startPoint: .top, endPoint: .bottom),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Text("Changes apply from the next video you play.").font(.caption).foregroundStyle(.secondary)
                    }
                case "Playback":
                    Section("Playback") {
                        Picker("Live stream format", selection: $liveFormat) {
                            Text("MPEG-TS (recommended)").tag("ts")
                            Text("HLS (m3u8)").tag("m3u8")
                        }
                        Picker("Live preview in the channel list", selection: $previewMode) {
                            Text("Off").tag(0)
                            Text("Muted").tag(1)
                            Text("With sound").tag(2)
                        }
                        Toggle("Fix frozen video automatically", isOn: $fixFrozen)
                        Text("If the picture freezes while the sound carries on, the stream is reconnected.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("Player keys: Space play/pause · ← → skip 10s · ↑ ↓ change channel (live) or volume · F full screen · P picture in picture · M mute · S skip intro · N next episode · Esc back. Pinch the trackpad to fill or fit the picture.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                case "Downloads":
                    Section("Downloads") {
                        LabeledContent("Save downloads to") {
                            HStack {
                                Text(dl.folder.path).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                                Button("Choose…") { chooseFolder() }
                                if dl.folder != Downloader.defaultFolder {
                                    Button("Default") { dl.folder = Downloader.defaultFolder }
                                }
                            }
                        }
                    }
                case "Library":
                    Section("Library") {
                        Button("Refresh Channels, Movies & Series") { store.refreshAll() }
                        Button("Clear Continue Watching") { store.data.progress = [:] }
                        Button("Clear Recently Watched Channels") { store.data.recentChannels = [] }
                        Button("Clear Your Queue") { store.data.queue = [] }
                        Button("Clear Watched Marks") { store.data.watched = [] }
                        if !store.data.catNames.isEmpty {
                            Button("Restore Original Category Names") { store.data.catNames = [:] }
                        }
                    }
                case "Advanced":
                    Section("Advanced") {
                        LabeledContent("User agent") {
                            HStack {
                                TextField("", text: $userAgent, prompt: Text(XtreamAPI.defaultUserAgent))
                                    .textFieldStyle(.roundedBorder)
                                    .frame(minWidth: 260)
                                if !userAgent.isEmpty { Button("Default") { userAgent = "" } }
                            }
                        }
                        Text("Only change this if your provider asks you to. It's the app name YM Player gives your provider; some only let in certain apps. Applies to the next thing you load.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                default:
                    Section("About") {
                        LabeledContent("Version", value: (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                                       + " (" + (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1") + ")")
                        Button("Check for Updates") { Updater.shared.check(manual: true) }
                        Button("What's New") { store.showWhatsNew() }
                        Button("Show Tutorial") { store.showTour = true }
                        Text("Developed by Yousuf Miah").foregroundStyle(.secondary)
                    }
            }
        }
    }

    private func chooseFolder() {
        let p = NSOpenPanel()
        p.canChooseDirectories = true
        p.canChooseFiles = false
        p.canCreateDirectories = true
        p.allowsMultipleSelection = false
        p.prompt = "Choose"
        p.message = "Choose where YM Player saves downloads"
        if p.runModal() == .OK, let u = p.url { dl.folder = u }
    }
}

private struct SettingsTab: View {
    let name: String
    let on: Bool
    let pick: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: pick) {
            Text(name)
                .font(.system(size: 13.5, weight: on ? .semibold : .medium))
                .foregroundStyle(on || hover ? Color.primary : Color.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background { if on { Color.clear.glass(13, .tile) } }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

struct TagsSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var tags: [TagCount] = []

    var body: some View {
        let allShown = tags.allSatisfy { !store.data.hiddenTags.contains($0.tag) }
        VStack(alignment: .leading, spacing: 12) {
            Text("Countries & Languages").font(.system(size: 22, weight: .bold))
            Text("Untick what you don't watch. Categories for those countries, languages and writing systems disappear everywhere, including search.")
                .foregroundStyle(.secondary)
            if tags.isEmpty {
                EmptyState(icon: "globe", title: "Nothing to filter yet", message: "Your provider's categories aren't loaded yet, or they don't have country tags.")
            } else {
                List {
                    ForEach(tags, id: \.tag) { t in
                        Toggle(isOn: Binding(get: { !store.data.hiddenTags.contains(t.tag) }, set: { store.setTag(t.tag, hidden: !$0) })) {
                            HStack {
                                Text(Filters.tagName(t.tag))
                                if !t.tag.hasPrefix("#") && Filters.tagName(t.tag) != t.tag { Text(t.tag).foregroundStyle(.secondary) }
                                Spacer()
                                Text("\(t.count) categor\(t.count == 1 ? "y" : "ies")").foregroundStyle(.secondary).font(.caption)
                            }
                        }
                    }
                }
            }
            HStack {
                Button(allShown ? "Unselect All" : "Select All") { store.setTags(tags.map { $0.tag }, hidden: allShown) }
                    .disabled(tags.isEmpty)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 560, height: 640)
        .onAppear { tags = store.detectedTags() }
    }
}

struct HiddenSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var rows: [(Kind, Category)] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Hidden Categories").font(.system(size: 22, weight: .bold))
            Text("Everything hidden, by you or by your countries & languages choices. Untick one to bring it back.")
                .foregroundStyle(.secondary)
            if rows.isEmpty {
                EmptyState(icon: "eye", title: "Nothing is hidden")
            } else {
                List {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, r in
                        Toggle(isOn: Binding(get: { store.isHidden(r.0, r.1) }, set: { store.setHidden(r.0, r.1, $0) })) {
                            HStack {
                                Text(r.1.name)
                                Spacer()
                                Text(r.0.title).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 560, height: 640)
        .onAppear { rows = store.hiddenCategoryList() }
    }
}


/// Settings › Sync: on / off, and when it last synced.
struct SyncSettings: View {
    @ObservedObject var sync: SyncService

    var body: some View {
        Section("Sync") {
            Toggle("Sync with your other devices", isOn: Binding(get: { sync.enabled }, set: { sync.enabled = $0 }))
            HStack {
                Text(sync.label).foregroundStyle(.secondary)
                Spacer()
                Button("Sync Now") { sync.now() }
                    .disabled(!sync.configured || !sync.enabled || sync.syncing)
            }
            Text("Favourites, Continue Watching, watched, your queue, categories, subtitle style and Home rows follow you to your Fire TV, phone and Samsung TV when they use the same login. It's encrypted on this Mac: the sync server can't see your login or what you watch.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
