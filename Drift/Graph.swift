import SwiftUI
import Charts

let coral = Color(red: 1, green: 0.48, blue: 0.54)
let lilac = Color(red: 0.73, green: 0.65, blue: 1)
let ink = Color(red: 0.06, green: 0.055, blue: 0.13)

extension View {
    func panel() -> some View {
        padding().frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 22))
    }
}

func number(_ value: Double?) -> String {
    value.map { String(Int($0.rounded())) } ?? "—"
}

struct Graph: View {
    let night: Night
    let baseline: Double?
    @State private var selection: Date?
    let colors: [String: Color] = ["Awake": .orange, "REM": .cyan, "Core": .blue, "Deep": .purple, "Asleep": .mint]

    var range: ClosedRange<Double> {
        let values = night.pulse.map(\.value) + [baseline].compactMap { $0 }
        return max(0, (values.min() ?? 50) - 5)...((values.max() ?? 80) + 5)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Sleeping heart rate", systemImage: "heart").font(.headline)
            Text("\(number(night.pulse.mean)) bpm").font(.largeTitle.bold())
            if let mean = night.pulse.mean, let baseline {
                let delta = Int(mean.rounded() - baseline.rounded())
                Text("\(delta > 0 ? "+" : "")\(delta) bpm vs usual \(number(baseline))")
                    .foregroundStyle(coral)
            } else if night.pulse.isEmpty {
                Text("No sleeping heart rate samples available.")
            } else {
                Text("Building your baseline").foregroundStyle(lilac)
            }
            if let start = night.stages.first?.start, let end = night.stages.last?.end {
                Chart {
                    ForEach(night.stages.indices, id: \.self) { i in
                        let s = night.stages[i]
                        RectangleMark(xStart: .value("Start", s.start), xEnd: .value("End", s.end))
                            .foregroundStyle((colors[s.name] ?? .gray).opacity(0.13))
                    }
                    if let baseline {
                        RuleMark(y: .value("Usual", baseline))
                            .lineStyle(StrokeStyle(dash: [4,4])).foregroundStyle(lilac)
                    }
                    ForEach(night.pulse.indices, id: \.self) { i in
                        let r = night.pulse[i]
                        PointMark(x: .value("Time", r.date), y: .value("BPM", r.value))
                            .symbolSize(13).foregroundStyle(coral)
                        if i > 0 {
                            let prior = night.pulse[i-1]
                            if r.date.timeIntervalSince(prior.date) <= 600 {
                                LineMark(x: .value("Time", prior.date), y: .value("BPM", prior.value), series: .value("Segment", i))
                                    .foregroundStyle(coral)
                                LineMark(x: .value("Time", r.date), y: .value("BPM", r.value), series: .value("Segment", i))
                                    .foregroundStyle(coral)
                            }
                        }
                    }
                    if let selection {
                        RuleMark(x: .value("Selected", selection)).foregroundStyle(.white)
                    }
                }
                .chartYScale(domain: range)
                .chartXScale(domain: start...end)
                .chartXSelection(value: $selection)
                .frame(height: 205)
                if let selection {
                    let stage = night.stages.first { $0.start <= selection && selection < $0.end }
                    Text("\(selection.formatted(date: .omitted, time: .shortened)) · \(stage?.name ?? "Unknown")")
                    if let r = night.pulse.min(by: { abs($0.date.timeIntervalSince(selection)) < abs($1.date.timeIntervalSince(selection)) }),
                       abs(r.date.timeIntervalSince(selection)) <= 300 {
                        Text("Nearest reading: \(number(r.value)) bpm at \(r.date.formatted(date: .omitted, time: .shortened))")
                            .foregroundStyle(coral)
                    } else { Text("No nearby reading") }
                } else {
                    Text("Drag to inspect heart rate and sleep stage").foregroundStyle(.secondary)
                }
                HStack {
                    ForEach(["Awake","REM","Core","Deep","Asleep"], id: \.self) { name in
                        if night.stages.contains(where: { $0.name == name }) {
                            Text(name).foregroundStyle(colors[name] ?? .gray)
                        }
                    }
                }.font(.caption.bold())
            }
        }.font(.footnote).panel()
    }
}

struct Trends: View {
    let nights: [Night]
    let earliest: Date
    let date: Date
    let choose: (Date) -> Void
    @State private var days = 7
    var body: some View {
        let lower = max(earliest, day(date, 1-days))
        let values = nights.compactMap { n -> Reading? in
            guard n.date >= lower, n.date <= date, let mean = n.pulse.mean else { return nil }
            return Reading(date: n.date, value: mean)
        }
        VStack(alignment: .leading, spacing: 18) {
            Picker("Period", selection: $days) {
                Text("7 nights").tag(7)
                Text("30 nights").tag(30)
            }.pickerStyle(.segmented)
            Text("Sleeping heart rate").font(.headline)
            Text("\(number(values.mean)) bpm").font(.largeTitle.bold())
            Text("Average across \(values.count) recorded nights")
            Chart(values, id: \.date) { v in
                BarMark(x: .value("Night", v.date, unit: .day), y: .value("BPM", v.value))
                    .foregroundStyle(v.date == date ? coral : lilac).cornerRadius(5)
            }.chartXScale(domain: lower...day(date,1)).frame(height: 200)
            ForEach(values, id: \.date) { v in
                Button { choose(v.date) } label: {
                    HStack {
                        Text(v.date, format: .dateTime.weekday().month().day())
                        Spacer()
                        Text("\(number(v.value)) bpm ›")
                    }
                }
            }
        }.panel()
    }
}
