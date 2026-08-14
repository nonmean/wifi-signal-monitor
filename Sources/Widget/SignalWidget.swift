import SwiftUI
import WidgetKit

@main
struct WifiSignalWidgets: WidgetBundle {
    var body: some Widget {
        WifiSignalWidget()
    }
}

struct WifiSignalWidget: Widget {
    let kind = "WifiSignalWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            SignalWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [
                        Color(red: 0.05, green: 0.09, blue: 0.18),
                        Color(red: 0.09, green: 0.17, blue: 0.30),
                    ], startPoint: .top, endPoint: .bottom)
                }
        }
        .configurationDisplayName("Wi-Fi Signal")
        .description("Current Wi-Fi signal strength and 7-day history.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct SignalEntry: TimelineEntry {
    let date: Date
    let summary: WidgetSummary?
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SignalEntry {
        SignalEntry(date: Date(), summary: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (SignalEntry) -> Void) {
        completion(SignalEntry(date: Date(), summary: SummaryLoader.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SignalEntry>) -> Void) {
        let now = Date()
        let entry = SignalEntry(date: now, summary: SummaryLoader.load())
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

enum SummaryLoader {
    static func load() -> WidgetSummary? {
        let url = Paths.widgetSummaryFile
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WidgetSummary.self, from: data)
    }
}
