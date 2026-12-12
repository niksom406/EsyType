import Charts
import EsyTypeCore
import SwiftUI

/// Insights, laid out as in the Windows design: four figures, an activity heatmap, this week by day and by kind
/// of app. Everything is worked out on this Mac from daily totals (numbers only, no text).
struct InsightsView: View {
    let insights: InsightsModel
    /// Saved EsyMeet meetings.
    var meetings = 0
    @AppStorage(Pref.typingWPM) private var typingWPM = 40.0
    @State private var showWorking = false
    /// Drives the entrance animations; set when the page opens. Reduce Motion shows everything at once.
    @State private var appeared = false
    @State private var range = 30
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let weeks = 18
    private var calendar: Calendar { var c = Calendar.current; c.firstWeekday = 2; return c } // weeks start on Monday

    var body: some View {
        let all = insights.log.summary()
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                PageTitle("Insights")
                Text("Your own numbers, worked out on this Mac. They stay even when History is off or trimmed.")
                    .font(.esy(14)).foregroundStyle(Brand.inkTertiary)
            }
            ViewThatFits(in: .horizontal) { // one strip of four figures (Windows 0.11.0), two rows when narrow
                strip(tileViews(all))
                VStack(spacing: 0) {
                    let views = tileViews(all)
                    strip(Array(views[0..<2]))
                    Rectangle().fill(Brand.hairline).frame(height: 1)
                    strip(Array(views[2..<4]))
                }
                .esyGlassCard(cornerRadius: 20, padded: false)
            }
            wordsChart
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    activity.frame(minWidth: 420)
                    thisWeek.frame(width: 330)
                }
                .fixedSize(horizontal: false, vertical: true) // both cards as tall as the taller one
                VStack(spacing: 12) { activity; thisWeek }
            }
            HStack(spacing: 14) {
                Text("App kinds come from the app’s identifier only. EsyType never reads window titles or what you write for Insights.")
                    .font(.esy(12)).foregroundStyle(Brand.inkTertiary).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Stepper("Typing speed \(Int(typingWPM)) wpm", value: $typingWPM, in: 10...150, step: 5)
                    .font(.esy(12)).fixedSize()
            }
        }
        .onAppear {
            guard !reduceMotion else { appeared = true; return }
            appeared = false
            DispatchQueue.main.async { appeared = true } // after the first frame, so every part animates in
        }
    }

    /// An entrance for each part, offset by `delay` so the page builds up in order.
    private func entrance(_ delay: Double, duration: Double = 0.7) -> Animation? {
        reduceMotion ? nil : .spring(response: duration, dampingFraction: 0.86).delay(delay)
    }

    // MARK: Words per day chart

    private var wordsChart: some View {
        let today = Calendar.current.startOfDay(for: Date())
        let days = insights.log.wordsPerDay(count: range, endingOn: today)
        let total = days.map(\.words).reduce(0, +)
        let active = days.filter { $0.words > 0 }.count
        let average = active > 0 ? Double(total) / Double(active) : 0
        let top = max(10, Double(days.map(\.words).max() ?? 0) * 1.15)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Words per day").font(.esy(14, .semibold))
                Text("\(counted(total, "word")) in \(range) days").font(.esy(12)).foregroundStyle(Brand.inkTertiary)
                Spacer()
                Picker("Range", selection: $range.animation(reduceMotion ? nil : .easeInOut(duration: 0.5))) {
                    Text("7 days").tag(7)
                    Text("30 days").tag(30)
                    Text("90 days").tag(90)
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
            }
            Chart {
                ForEach(days, id: \.date) { day in // bars in blue and amber, today lit brightest (Windows 0.11.0)
                    BarMark(x: .value("Day", day.date, unit: .day), y: .value("Words", appeared ? day.words : 0))
                        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3))
                        .foregroundStyle(Brand.waveBar.opacity(day.date == today ? 1 : 0.62))
                }
                if average > 0 {
                    RuleMark(y: .value("Average", appeared ? average : 0))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(Brand.inkTertiary)
                        .annotation(position: .trailing, alignment: .center, spacing: 8) {
                            Text("Average\n\(Int(average.rounded()).formatted())").font(.esy(12)).foregroundStyle(Brand.inkSecondary).fixedSize()
                        }
                }
            }
            .chartYScale(domain: 0...top) // fixed, so the line rises instead of the axis rescaling
            .chartXAxis {
                // counted back from today, so the last label is always "Today"
                AxisMarks(values: stride(from: 0, to: range, by: range == 7 ? 1 : range == 30 ? 7 : 21)
                    .map { Calendar.current.date(byAdding: .day, value: -$0, to: today)! }) { value in
                    AxisValueLabel {
                        let date = value.as(Date.self) ?? today
                        Text(date == today ? "Today" : date.formatted(range == 7 ? .dateTime.weekday(.abbreviated) : .dateTime.day().month(.abbreviated)))
                            .font(.esy(10.5)).foregroundStyle(Brand.inkTertiary)
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in
                    AxisGridLine().foregroundStyle(Brand.hairline)
                    AxisValueLabel().font(.esy(10.5)).foregroundStyle(Brand.inkTertiary)
                }
            }
            .frame(height: 180)
            .padding(.trailing, average > 0 ? 64 : 0) // room for the average beside the bars
            .animation(entrance(0.15, duration: 0.9), value: appeared)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Words per day for the last \(range) days: \(counted(total, "word")), \(counted(active, "active day")), average \(Int(average.rounded())) on active days")
        }
        .esyGlassCard()
    }

    // MARK: Tiles

    private func strip(_ views: [AnyView]) -> some View {
        HStack(spacing: 0) {
            ForEach(views.indices, id: \.self) { index in
                if index > 0 { Rectangle().fill(Brand.hairline).frame(width: 1) }
                views[index]
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .esyGlassCard(cornerRadius: 20, padded: false)
    }

    /// Two lengths side by side, the first lit by the wave.
    private func twoBar(_ lit: Double, _ grey: Double) -> some View {
        GeometryReader { box in
            let total = max(1, lit + grey), width = box.size.width - 2
            HStack(spacing: 2) {
                Capsule().fill(Brand.waveFlat).frame(width: max(4, width * lit / total))
                Capsule().fill(Brand.accentSoft)
            }
        }
        .frame(height: 6)
    }

    private func tileViews(_ all: InsightsSummary) -> [AnyView] {
        let days = insights.log.wordsPerDay(count: Self.weeks * 7).map(\.words)
        let weeks = stride(from: 0, to: days.count, by: 7).map { days[$0..<min($0 + 7, days.count)].reduce(0, +) }
        let typing = Double(all.words) / max(1, typingWPM) * 60
        return [
            AnyView(tile(Double(all.words), { Int($0).formatted() }, "Words dictated", all.since.map { "since \(Self.day($0))" } ?? "none yet",
                         meter: WaveMeter(values: weeks))),
            AnyView(tile(Double(all.wordsPerMinute), { "\(Int($0))" }, "Words per minute", "speaking, not typing",
                         meter: twoBar(Double(all.wordsPerMinute), typingWPM))),
            AnyView(tile(all.secondsSaved(typingWPM: typingWPM), { Self.duration($0) }, "Time saved", "at \(Int(typingWPM)) wpm typing",
                         meter: twoBar(typing, all.spokenSeconds)) {
                Button { showWorking.toggle() } label: { Text("How?").frame(minWidth: 32, minHeight: 32).contentShape(Rectangle()) }.buttonStyle(.plain).font(.esy(12, .semibold)).foregroundStyle(Brand.accentInk)
                    .popover(isPresented: $showWorking) { working(all).padding(16).frame(width: 300) }
            }),
            AnyView(tile(Double(meetings), { Int($0).formatted() }, "Meetings transcribed", "saved in EsyMeet",
                         meter: Capsule().fill(Brand.accentSoft).frame(height: 6))),
        ]
    }

    private func tile(_ value: Double?, _ format: @escaping (Double) -> String, _ label: String, _ note: String,
                      meter: some View) -> some View {
        tile(value, format, label, note, meter: meter) { EmptyView() }
    }

    private func tile(_ value: Double?, _ format: @escaping (Double) -> String, _ label: String, _ note: String,
                      meter: some View, @ViewBuilder extra: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            CountUp(target: value ?? 0, progress: appeared ? 1 : 0, format: format)
                .animation(entrance(0, duration: 1.1), value: appeared)
                .font(.esy(28, .medium)).monospacedDigit().tracking(-0.3).lineLimit(1).minimumScaleFactor(0.7)
            meter.padding(.top, 6).padding(.bottom, 8).accessibilityHidden(true)
            Text(label).font(.esy(13, .medium))
            HStack(spacing: 6) { Text(note).font(.esy(12.5)).foregroundStyle(Brand.inkTertiary); extra() }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 20).padding(.horizontal, 24)
        .accessibilityElement(children: .combine)
    }

    // MARK: Activity heatmap

    private var activity: some View {
        let today = calendar.startOfDay(for: Date())
        let weekday = (calendar.component(.weekday, from: today) + 5) % 7 // Monday 0 … Sunday 6
        let start = calendar.date(byAdding: .day, value: -(weekday + (Self.weeks - 1) * 7), to: today)!
        let days = insights.log.wordsPerDay(count: weekday + 1 + (Self.weeks - 1) * 7, endingOn: today, calendar: calendar)
        let busiest = days.map(\.words).max() ?? 0
        let active = days.filter { $0.words > 0 }.count
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Activity").font(.esy(14, .semibold))
                Text("\(active) active \(active == 1 ? "day" : "days") in \(Self.weeks) weeks").font(.esy(12)).foregroundStyle(Brand.inkTertiary)
                Spacer()
                legend
            }
            HStack(alignment: .top, spacing: 4) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(0..<7, id: \.self) { row in
                        Text(["Mon", "", "Wed", "", "Fri", "", ""][row]).font(.esy(10)).foregroundStyle(Brand.inkTertiary)
                            .frame(width: 28, height: 14, alignment: .leading)
                    }
                }
                ForEach(0..<Self.weeks, id: \.self) { week in
                    VStack(spacing: 4) {
                        ForEach(0..<7, id: \.self) { row in
                            let index = week * 7 + row
                            let date = calendar.date(byAdding: .day, value: index, to: start)!
                            if date > today {
                                Color.clear.frame(height: 14)
                            } else {
                                let words = index < days.count ? days[index].words : 0
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(Brand.heat[InsightsLog.heatLevel(words: words, busiest: busiest)])
                                    .frame(height: 14)
                                    .opacity(appeared ? 1 : 0)
                                    .scaleEffect(appeared ? 1 : 0.3)
                                    .animation(entrance(0.25 + Double(week) * 0.025 + Double(row) * 0.012, duration: 0.45), value: appeared)
                                    .help("\(date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))): \(counted(words, "word"))")
                            }
                        }
                    }
                    .frame(maxWidth: 22)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Activity: \(counted(active, "day")) with dictation in the last \(Self.weeks) weeks; busiest day \(counted(busiest, "word"))")
            Spacer(minLength: 0)
            Rectangle().fill(Brand.hairline).frame(height: 1)
            let best = days.max { $0.words < $1.words }
            HStack(spacing: 0) {
                mini("\(insights.log.streak())", "day streak")
                mini(best.map { $0.words > 0 ? $0.date.formatted(.dateTime.day().month(.abbreviated)) : "—" } ?? "—",
                     "busiest day\(busiest > 0 ? " · \(counted(busiest, "word"))" : "")")
                mini(active > 0 ? (days.map(\.words).reduce(0, +) / active).formatted() : "—", "words a day when active")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .esyGlassCard()
    }

    private func mini(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.esy(17, .semibold)).monospacedDigit()
            Text(label).font(.esy(11.5)).foregroundStyle(Brand.inkTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var legend: some View {
        HStack(spacing: 4) {
            Text("Less").font(.esy(10)).foregroundStyle(Brand.inkTertiary)
            ForEach(0..<5, id: \.self) { RoundedRectangle(cornerRadius: 2).fill(Brand.heat[$0]).frame(width: 10, height: 10) }
            Text("More").font(.esy(10)).foregroundStyle(Brand.inkTertiary)
        }
        .accessibilityHidden(true)
    }

    // MARK: This week

    private var thisWeek: some View {
        let today = calendar.startOfDay(for: Date())
        let weekday = (calendar.component(.weekday, from: today) + 5) % 7
        let week = insights.log.wordsPerDay(count: weekday + 1, endingOn: today, calendar: calendar).map(\.words)
            + Array(repeating: -1, count: 6 - weekday) // days still to come
        let busiest = max(1, week.max() ?? 1)
        let shares = insights.log.categoryShares(lastDays: weekday + 1) // since Monday, like the bars above
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("This week").font(.esy(14, .semibold))
                Spacer()
                Text(counted(week.filter { $0 > 0 }.reduce(0, +), "word")).font(.esy(12)).foregroundStyle(Brand.inkTertiary)
            }
            VStack(spacing: 4) { // the days so far, as a list (Windows 0.13.0)
                ForEach(0...weekday, id: \.self) { day in
                    let words = max(0, week[day])
                    HStack(spacing: 12) {
                        Text(["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][day]).font(.esy(13)).foregroundStyle(Brand.inkSecondary)
                            .frame(width: 36, alignment: .leading)
                        GeometryReader { geo in
                            Capsule().fill(Brand.waveFlat)
                                .frame(width: words == 0 ? 0 : max(6, geo.size.width * CGFloat(words) / CGFloat(busiest) * (appeared ? 1 : 0)))
                                .animation(entrance(0.35 + Double(day) * 0.06), value: appeared)
                        }
                        .frame(height: 6)
                        Text(words.formatted()).font(.esy(13, .medium)).monospacedDigit().frame(width: 52, alignment: .trailing)
                    }
                    .frame(height: 22)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("This week: " + (0...weekday).map { "\(["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"][$0]) \(counted(max(0, week[$0]), "word"))" }.joined(separator: ", "))
            Rectangle().fill(Brand.hairline).frame(height: 1)
            VStack(alignment: .leading, spacing: 10) {
                if shares.isEmpty {
                    Text("Dictate into a few apps and the split by kind of app appears here.")
                        .font(.esy(12)).foregroundStyle(Brand.inkTertiary).fixedSize(horizontal: false, vertical: true)
                }
                ForEach(shares, id: \.0) { category, share in
                    HStack(spacing: 10) {
                        Text(category.rawValue).font(.esy(13)).frame(width: 104, alignment: .leading)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Brand.surfaceRaised)
                                Capsule().fill(Brand.waveFlat).frame(width: max(6, geo.size.width * share * (appeared ? 1 : 0)))
                                    .animation(entrance(0.5, duration: 0.9), value: appeared)
                            }
                        }
                        .frame(height: 8)
                        Text(share.formatted(.percent.precision(.fractionLength(0)))).font(.esy(13)).monospacedDigit()
                            .foregroundStyle(Brand.inkSecondary).frame(width: 40, alignment: .trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .esyGlassCard()
    }

    // MARK: Helpers

    private func working(_ summary: InsightsSummary) -> some View {
        let typing = Double(summary.words) / typingWPM * 60
        return VStack(alignment: .leading, spacing: 6) {
            Text("How time saved is worked out").font(.esy(13, .semibold))
            Text("Typing \(counted(summary.words, "word")) at \(Int(typingWPM)) wpm: \(Self.duration(typing))")
            Text("minus speaking: \(Self.duration(summary.spokenSeconds))")
            Text("minus waiting for the text: \(Self.duration(summary.processingSeconds))")
            Text("= \(Self.duration(summary.secondsSaved(typingWPM: typingWPM))) saved").font(.esy(13, .semibold))
        }
        .font(.esy(12))
    }

    static func duration(_ seconds: Double) -> String {
        let minutes = Int((seconds / 60).rounded())
        return minutes >= 60 ? "\(minutes / 60) h \(String(format: "%02d", minutes % 60))" : "\(minutes) min"
    }

    static func day(_ key: String) -> String {
        let parser = DateFormatter()
        parser.dateFormat = "yyyy-MM-dd"
        return parser.date(from: key).map { $0.formatted(.dateTime.day().month(.abbreviated)) } ?? key
    }
}

/// A number that counts up from 0 to `target` as `progress` animates from 0 to 1.
private struct CountUp: View, @preconcurrency Animatable {
    var target: Double
    var progress: Double
    let format: (Double) -> String

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View { Text(format(target * progress)) }
}
