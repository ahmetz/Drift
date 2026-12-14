import Foundation
import HealthKit

func day(_ date: Date, _ offset: Int = 0) -> Date {
    let calendar = Calendar.current
    return calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: date))!
}

struct Stage {
    let start: Date
    let end: Date
    let name: String
}

struct Reading {
    let date: Date
    let value: Double
}

extension Array where Element == Reading {
    var mean: Double? {
        isEmpty ? nil : reduce(0.0) { $0 + $1.value } / Double(count)
    }
}

struct Night {
    let date: Date
    let stages: [Stage]
    let pulse: [Reading]
    let hrv: [Reading]
    let breaths: [Reading]

    var duration: String {
        let seconds = stages.filter { $0.name != "Awake" }.reduce(0.0) {
            $0 + $1.end.timeIntervalSince($1.start)
        }
        let minutes = Int(seconds / 60)
        return minutes == 0 ? "—" : "\(minutes / 60)h \(minutes % 60)m"
    }

    static func demo(_ today: Date) -> [Night] {
        (0..<60).map { index in
            let date = day(today, -index)
            let start = date.addingTimeInterval(-3600)
            func time(_ minute: Int) -> Date { start.addingTimeInterval(Double(minute * 60)) }
            let boundaries = [0, 46, 91, 128, 150, 203, 230, 241, 307, 352, 434, 480]
            let names = ["Core","Deep","Core","REM","Core","Deep","Awake","Core","REM","Core","REM"]
            let stages = names.indices.map { Stage(start: time(boundaries[$0]), end: time(boundaries[$0+1]), name: names[$0]) }
            let base = index < 3 ? 61.0 : 55 + 3 * sin(Double(index))
            var readings = [Reading]()
            for m in stride(from: 0, to: 480, by: 5) where !(230..<241).contains(m) {
                let x = Double(m + index)
                let peak = (index < 3 ? 14.0 : 5.0) * exp(-pow((x - 265) / 54, 2))
                readings.append(Reading(date: time(m), value: base + peak + sin(x) + 2 * cos(x / 21)))
            }
            return Night(date: date, stages: stages, pulse: readings,
                         hrv: [Reading(date: time(63), value: 42 + 7 * sin(Double(index)))],
                         breaths: [Reading(date: time(65), value: 15 + sin(Double(index)))])
        }
    }
}

enum Health {
    static let sleep = HKCategoryType(.sleepAnalysis)
    static let pulse = HKQuantityType(.heartRate)
    static let variability = HKQuantityType(.heartRateVariabilitySDNN)
    static let breathing = HKQuantityType(.respiratoryRate)

    static func load(_ today: Date, request: Bool) async throws -> [Night] {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw NSError(domain: "Drift", code: 1, userInfo: [NSLocalizedDescriptionKey: "Health data is unavailable on this device."])
        }
        let store = HKHealthStore()
        if request {
            try await store.requestAuthorization(toShare: [], read: [sleep, pulse, variability, breathing])
        }
        let filter = HKQuery.predicateForSamples(withStart: day(today,-60), end: Date())
        let order = [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
        let query = HKSampleQueryDescriptor(predicates: [.categorySample(type: sleep, predicate: filter)], sortDescriptors: order as! [SortDescriptor<HKCategorySample>] )
        let samples = try await query.result(for: store)
        func watch(_ sample: HKSample) -> Bool {
            sample.sourceRevision.productType?.hasPrefix("Watch") == true || sample.device?.model == "Watch"
        }
        let stages = samples.filter(watch).compactMap { sample -> Stage? in
            let name: String
            switch HKCategoryValueSleepAnalysis(rawValue: sample.value) {
            case .awake: name = "Awake"
            case .asleepREM: name = "REM"
            case .asleepCore: name = "Core"
            case .asleepDeep: name = "Deep"
            case .asleepUnspecified: name = "Asleep"
            default: return nil
            }
            return Stage(start: sample.startDate, end: sample.endDate, name: name)
        }
        guard !stages.isEmpty else { return [] }
        func read(_ type: HKQuantityType, _ unit: HKUnit) async throws -> [Reading] {
            let descriptor = HKSampleQueryDescriptor(predicates: [.quantitySample(type: type, predicate: filter)], sortDescriptors: order as! [SortDescriptor<HKQuantitySample>])
            let values = try await descriptor.result(for: store)
            return values.filter(watch).map { Reading(date: $0.startDate, value: $0.quantity.doubleValue(for: unit)) }
        }
        let rate = HKUnit.count().unitDivided(by: .minute())
        let hr = try await read(pulse, rate)
        let hrv = try await read(variability, .secondUnit(with: .milli))
        let resp = try await read(breathing, rate)
        var result = [Night]()
        for i in 0..<60 {
            let date = day(today,-i)
            let lower = Calendar.current.date(byAdding: .hour, value: 18, to: day(date,-1))!
            let upper = Calendar.current.date(byAdding: .hour, value: 12, to: date)!
            var spans = [Stage]()
            for s in stages where s.end > lower && s.start < upper {
                let start = max(s.start, spans.last?.end ?? lower)
                let end = min(s.end, upper)
                if end > start { spans.append(Stage(start: start, end: end, name: s.name)) }
            }
            let asleep = spans.filter { $0.name != "Awake" }
            guard let first = asleep.first, let last = asleep.last else { continue }
            func during(_ readings: [Reading]) -> [Reading] {
                readings.filter { r in
                    r.date >= first.start && r.date < last.end && asleep.contains { $0.start <= r.date && r.date < $0.end }
                }
            }
            result.append(Night(date: date, stages: spans, pulse: during(hr), hrv: during(hrv), breaths: during(resp)))
        }
        return result
    }
}
