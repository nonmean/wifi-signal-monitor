import Foundation

enum Style { case hour, weekday, monthDay

    func format(_ date: Date) -> String {
        switch self {
        case .weekday: return date.formatted(.dateTime.weekday(.abbreviated))
        case .hour:
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "HH:00"
            return f.string(from: date)
        case .monthDay: return date.formatted(.dateTime.month(.abbreviated).day())
        }
    }
}

func ticks(firstT: TimeInterval, lastT: TimeInterval, style: Style) -> [String] {
    let cal = Calendar.current
    let first = Date(timeIntervalSince1970: firstT)
    let last = Date(timeIntervalSince1970: lastT)
    let start: Date
    let step: TimeInterval
    switch style {
    case .hour:
        start = cal.startOfDay(for: first)
        step = 6 * 3600
    case .weekday:
        start = first
        step = 2 * 86_400
    case .monthDay:
        start = cal.startOfDay(for: first)
        step = 7 * 86_400
    }
    var ticks: [Date] = []
    var t = start
    while t <= last {
        if t >= first { ticks.append(t) }
        t = t.addingTimeInterval(step)
    }
    var seen = Set<String>()
    ticks = ticks.filter { seen.insert(style.format($0)).inserted }
    if ticks.count > 4 {
        let n = ticks.count
        let idx = (0..<4).map { min(n - 1, Int((Double($0) / 3.0 * Double(n - 1)).rounded())) }
        ticks = idx.map { ticks[$0] }
    }
    return ticks.isEmpty ? [style.format(first)] : ticks.map { style.format($0) }
}

@main
struct TickTestMain {
    static func main() {
        let cal = Calendar.current
        let base = Date(timeIntervalSince1970: 1_786_700_000) // a fixed reference date
        func at(_ s: String) -> Date {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyy-MM-dd HH:mm"
            f.timeZone = .current
            return f.date(from: s)!
        }
        // 24h view scenarios
        for start in ["2026-08-13 18:00", "2026-08-13 18:10", "2026-08-13 00:00", "2026-08-13 09:45"] {
            let f = at(start)
            let l = f.addingTimeInterval(24 * 3600)
            print("hour span [\(start) .. +24h] -> \(ticks(firstT: f.timeIntervalSince1970, lastT: l.timeIntervalSince1970, style: .hour))")
        }
        // 7d view
        let monday = at("2026-08-10 14:00") // Monday
        print("weekday [Mon 14:00 +7d] -> \(ticks(firstT: monday.timeIntervalSince1970, lastT: monday.addingTimeInterval(7*86_400).timeIntervalSince1970, style: .weekday))")
        // 4w view
        let aug1 = at("2026-08-01 14:00")
        print("monthDay [Aug1 14:00 +28d] -> \(ticks(firstT: aug1.timeIntervalSince1970, lastT: aug1.addingTimeInterval(28*86_400).timeIntervalSince1970, style: .monthDay))")
        print("reference date used for hour base: \(at("2026-08-13 18:10"))")
    }
}
