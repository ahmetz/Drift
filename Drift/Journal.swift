import SwiftUI

struct Note: Codable {
    var drinks: Int?
    var text = ""

    static func file(_ date: Date, demo: Bool) throws -> URL {
        var folder = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("Journal", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try folder.setResourceValues(flags)
        let parts = Calendar(identifier: .gregorian).dateComponents([.year,.month,.day], from: date)
        return folder.appendingPathComponent("\(demo ? "demo" : "night")-\(parts.year!)-\(parts.month!)-\(parts.day!).json")
    }
}

struct Journal: View {
    let date: Date
    let demo: Bool
    @Binding var saved: Note
    @State var draft: Note
    @State private var error = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Night ending \(date.formatted(date: .abbreviated, time: .omitted))") {
                    Text("Did you drink last night?").font(.headline)
                    Picker("Alcohol", selection: Binding<Int>(
                        get: { draft.drinks.map { $0 == 0 ? 0 : 1 } ?? -1 },
                        set: { draft.drinks = $0 == -1 ? nil : $0 }
                    )) {
                        Text("Unanswered").tag(-1)
                        Text("No").tag(0)
                        Text("Yes").tag(1)
                    }.pickerStyle(.segmented)
                    if let count = draft.drinks, count > 0 {
                        Stepper("Drinks: \(count)", onIncrement: { draft.drinks = count + 1 },
                                onDecrement: { draft.drinks = max(1,count-1) })
                    }
                }
                Section("Notes (optional)") {
                    TextField("Anything else you noticed?", text: $draft.text, axis: .vertical)
                        .lineLimit(4...12)
                }
                if demo { Text("Demo notes stay separate from your Health nights.") }
                if !error.isEmpty { Text(error).foregroundStyle(coral) }
                Button("Save notes") {
                    do {
                        let data = try JSONEncoder().encode(draft)
                        try data.write(to: Note.file(date, demo: demo), options: [.atomic,.completeFileProtection])
                        saved = draft
                        dismiss()
                    } catch { self.error = error.localizedDescription }
                }.buttonStyle(.borderedProminent).foregroundStyle(ink)
            }
            .navigationTitle("Daily notes")
            .toolbar { Button("Cancel") { dismiss() } }
        }.tint(lilac)
    }
}
