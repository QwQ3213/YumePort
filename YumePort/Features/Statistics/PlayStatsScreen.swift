import Charts
import SwiftUI

struct PlayStatsScreen: View {
    @Environment(\.libraryAccent) private var accent
    let library: GameLibrary

    @Environment(\.calendar) private var calendar
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    private var games: [Game] { library.document.games }

    var body: some View {
        let totals = games.map { ($0, library.secondsPlayed(for: $0)) }
        let played = totals.filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }
        let days = recentPlaytime
        let units = ChartUnits(peakSeconds: days.map(\.seconds).max() ?? 0)
        GlassDialog(width: 545) {
            VStack(alignment: .leading, spacing: 14) {
                GlassDialogTitle(title: "Play Statistics", icon: "chart.bar")
                if played.isEmpty {
                    ContentUnavailableView("No Play Sessions Yet", systemImage: "clock")
                } else {
                    LabeledContent("Total Playtime") {
                        duration(played.reduce(0) { $0 + $1.1 })
                    }
                    Text("Playtime in the Last 30 Days").font(.headline)
                    Chart(days) { day in
                        BarMark(
                            x: .value(Text("Date"), day.date, unit: .day),
                            y: .value(Text(units.label), day.seconds / units.seconds)
                        )
                        .foregroundStyle(accent.ink.gradient)
                    }
                    .chartYAxisLabel { Text(units.label) }
                    .frame(height: 145)
                    .padding(10)
                    .dialogField()
                    List(played, id: \.0.id) { game, seconds in
                        LabeledContent {
                            duration(seconds).foregroundStyle(YumePalette.secondary)
                        } label: {
                            Text(game.displayTitle)
                        }
                        .listRowBackground(Color.clear)
                    }
                    .scrollContentBackground(.hidden)
                    .dialogField()
                    .frame(height: min(170, CGFloat(played.count) * 33 + 12))
                }
                HStack {
                    Spacer()
                    Button { dismiss() } label: { Label("Done", systemImage: "checkmark") }
                        .nativeAction(primary: true)
                        .keyboardShortcut(.cancelAction)
                }
            }
        }
    }

    private var recentPlaytime: [Day] {
        let today = calendar.startOfDay(for: .now)
        let dates = (0...29).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        let active = library.activeSession
        let sessions = library.document.sessions.filter { $0.id != active?.id } +
            (active.map { [$0.record(seconds: $0.elapsed)] } ?? [])
        return dates.map { start in
            let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
            let seconds = sessions.reduce(0.0) { sum, session in
                let lower = max(session.startedAt, start)
                let upper = min(session.startedAt.addingTimeInterval(session.seconds), end)
                return sum + max(0, upper.timeIntervalSince(lower))
            }
            return Day(date: start, seconds: seconds)
        }
    }

    private func duration(_ seconds: TimeInterval) -> Text {
        let style = Duration.UnitsFormatStyle(
            allowedUnits: [.hours, .minutes, .seconds], width: .abbreviated, maximumUnitCount: 2
        )
        return Text(Duration.seconds(Int(seconds)).formatted(style.locale(locale))).monospacedDigit()
    }

    private struct ChartUnits {
        let label: LocalizedStringKey
        let seconds: TimeInterval

        init(peakSeconds: TimeInterval) {
            if peakSeconds >= 3_600 {
                label = "Hours"
                seconds = 3_600
            } else if peakSeconds >= 60 {
                label = "Minutes"
                seconds = 60
            } else {
                label = "Seconds"
                seconds = 1
            }
        }
    }

    private struct Day: Identifiable {
        let date: Date
        let seconds: TimeInterval

        var id: Date { date }
    }
}
