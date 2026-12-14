import SwiftUI

@main
struct DriftApp: App {
    var body: some Scene {
        WindowGroup { Dashboard().preferredColorScheme(.dark).tint(lilac) }
    }
}

enum Page: String, CaseIterable {
    case night = "Night", trends = "Trends", vitals = "Vitals"
    var icon: String {
        switch self {
        case .night: return "moon"
        case .trends: return "chart.bar"
        case .vitals: return "heart"
        }
    }
}

struct Dashboard: View {
    @AppStorage("live") private var live = false
    @State private var today = day(Date())
    @State private var date = day(Date())
    @State private var nights = [Night]()
    @State private var page = Page.night
    @State private var editing = false
    @State private var note = Note()
    @State private var noteError = ""
    @State private var message = ""
    @State private var busy = false
    @Environment(\.scenePhase) private var phase

    var baseline: Double? {
        let history = nights.filter { $0.date < date && $0.date >= day(date,-28) }
            .compactMap { $0.pulse.mean }
        return history.isEmpty ? nil : history.reduce(0,+) / Double(history.count)
    }

    var body: some View {
        TabView(selection: $page) {
            ForEach(Page.allCases, id: \.self) { tab in
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            controls
                            if busy { ProgressView() }
                            if !message.isEmpty { Text(message).font(.callout).panel() }
                            if tab == .trends {
                                Trends(nights: nights, earliest: day(today,-31), date: date) { selected in
                                    date = selected
                                    page = .night
                                }
                            } else {
                                if let n = nights.first(where: { $0.date == date }) {
                                    if tab == .night {
                                        Graph(night: n, baseline: baseline).id(date)
                                    }
                                    vitals(n, full: tab == .vitals)
                                } else if !busy {
                                    Text("No Watch sleep found. Check sleep tracking, Health permissions and Watch sync, or choose another date.").panel()
                                }
                                if tab == .night { journal }
                            }
                        }.padding()
                    }
                    .background(ink.ignoresSafeArea())
                    .navigationTitle(tab == .night && date == today ? "Last night" : tab.rawValue)
                    .refreshable { await refresh() }
                }.tabItem { Label(tab.rawValue, systemImage: tab.icon) }.tag(tab)
            }
        }
        .sheet(isPresented: $editing) { Journal(date: date, demo: !live, saved: $note, draft: note) }
        .task { await refresh() }
        .onChange(of: date) { readNote() }
        .onChange(of: phase) {
            if phase == .active && !editing && !busy { Task { await refresh() } }
        }
    }

    var controls: some View {
        VStack(spacing: 12) {
            HStack {
                Label(live ? "Apple Health" : "Demo data", systemImage: live ? "applewatch" : "sparkles")
                    .font(.subheadline.bold()).foregroundStyle(lilac)
                Spacer()
                Menu("Source") {
                    Button("Connect Apple Health") { Task { await refresh(useHealth: true) } }
                    Button("Use demo data") { Task { await refresh(useHealth: false) } }
                }.disabled(busy)
            }
            HStack {
                Button { date = day(date,-1) } label: { Image(systemName: "chevron.left") }
                    .disabled(date <= day(today,-31)).accessibilityLabel("Previous night")
                Spacer()
                DatePicker("Wake date", selection: $date, in: day(today,-31)...today, displayedComponents: .date)
                    .labelsHidden()
                Spacer()
                Button { date = day(date,1) } label: { Image(systemName: "chevron.right") }
                    .disabled(date >= today).accessibilityLabel("Next night")
            }
        }
    }

    func vitals(_ n: Night, full: Bool) -> some View {
        VStack(spacing: 16) {
            if full {
                LabeledContent("Sleeping HR", value: "\(number(n.pulse.mean)) bpm").foregroundStyle(coral)
                LabeledContent("Breathing", value: "\(number(n.breaths.mean)) breaths/min").foregroundStyle(.cyan)
            }
            LabeledContent("Time asleep", value: n.duration).foregroundStyle(lilac)
            LabeledContent("HRV (SDNN)", value: "\(number(n.hrv.mean)) ms").foregroundStyle(.mint)
            if full {
                Text("Averages use Apple Watch samples while asleep. A dash means no readings were available.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }.panel()
    }

    var journal: some View {
        VStack(alignment: .leading, spacing: 12) {
            if noteError.isEmpty {
                Button { editing = true } label: {
                    Label("Daily notes ›", systemImage: "pencil").font(.headline)
                }
                Text(note.drinks.map { $0 == 0 ? "No alcohol" : "Drinks: \($0)" } ?? "Did you drink last night?")
                if !note.text.isEmpty { Text(note.text).foregroundStyle(.secondary) }
            } else { Text(noteError) }
            Text("Usual = average of available nightly averages in the previous 28 nights.")
                .font(.footnote).foregroundStyle(.secondary)
        }.panel()
    }

    func readNote() {
        note = Note()
        noteError = ""
        do {
            let url = try Note.file(date, demo: !live)
            if FileManager.default.fileExists(atPath: url.path) {
                note = try JSONDecoder().decode(Note.self, from: Data(contentsOf: url))
            }
        } catch { noteError = error.localizedDescription }
    }

    @MainActor func refresh(useHealth: Bool? = nil) async {
        guard !busy, !editing else { return }
        busy = true
        defer { busy = false }
        let now = day(Date())
        if today != now { today = now; date = now }
        if let useHealth { live = useHealth }
        readNote()
        message = ""
        nights = []
        if live {
            do { nights = try await Health.load(today, request: useHealth == true) }
            catch { message = error.localizedDescription }
        } else { nights = Night.demo(today) }
    }
}
