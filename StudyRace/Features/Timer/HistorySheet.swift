import SwiftUI
import Charts

struct HistorySheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    enum Range: String, CaseIterable, Identifiable {
        case today = "Today"
        case week = "7 days"
        case month = "30 days"
        var id: String { rawValue }
    }

    @State private var range: Range = .week
    @State private var visibleCount = 30

    private var sessions: [StudySession] {
        // Use display sessions which include running session.
        let all = appState.sessionsForDisplay
        let cal = Calendar.current
        let now = Date()
        switch range {
        case .today:
            let start = cal.startOfDay(for: now)
            return all.filter { $0.startedAt >= start }
        case .week:
            let start = cal.date(byAdding: .day, value: -6, to: cal.startOfDay(for: now)) ?? now
            return all.filter { $0.startedAt >= start }
        case .month:
            let start = cal.date(byAdding: .day, value: -29, to: cal.startOfDay(for: now)) ?? now
            return all.filter { $0.startedAt >= start }
        }
    }

    private var totalSeconds: Int { sessions.reduce(0) { $0 + $1.durationSeconds } }
    private var sessionCount: Int { sessions.count }
    private var averagePerDaySeconds: Int {
        let days: Int = range == .today ? 1 : (range == .week ? 7 : 30)
        return totalSeconds / max(days, 1)
    }

    private var chartData: [DayStat] {
        let cal = Calendar.current
        let now = Date()
        if range == .month {
            // weeks for 30-day view
            var result: [DayStat] = []
            for weekOffset in (0..<5).reversed() {
                guard let weekEnd = cal.date(byAdding: .day, value: -(weekOffset * 7), to: cal.startOfDay(for: now)),
                      let weekStart = cal.date(byAdding: .day, value: -6, to: weekEnd) else { continue }
                let total = appState.sessionsForDisplay.filter { $0.startedAt >= weekStart && $0.startedAt < cal.date(byAdding: .day, value: 1, to: weekEnd)! }.reduce(0) { $0 + $1.durationSeconds }
                let label = weekOffset == 0 ? "This wk" : "W-\(weekOffset)"
                result.append(DayStat(id: weekStart, label: label, hours: Double(total) / 3600.0))
            }
            return result
        } else {
            let days = range == .today ? 1 : 7
            return (0..<days).reversed().map { offset in
                let day = cal.date(byAdding: .day, value: -offset, to: cal.startOfDay(for: now)) ?? now
                let next = cal.date(byAdding: .day, value: 1, to: day) ?? now
                let total = appState.sessionsForDisplay.filter { $0.startedAt >= day && $0.startedAt < next }.reduce(0) { $0 + $1.durationSeconds }
                let label: String
                if days == 1 { label = "Today" }
                else {
                    let f = DateFormatter()
                    f.dateFormat = "EEE"
                    label = f.string(from: day)
                }
                return DayStat(id: day, label: label, hours: Double(total) / 3600.0)
            }
        }
    }

    private var groupedSessions: [(String, [StudySession])] {
        let cal = Calendar.current
        let grouped = Dictionary(grouping: sessions) { cal.startOfDay(for: $0.startedAt) }
        let sortedKeys = grouped.keys.sorted(by: >)
        return sortedKeys.map { day in
            let title: String
            if cal.isDateInToday(day) { title = "Today" }
            else if cal.isDateInYesterday(day) { title = "Yesterday" }
            else {
                let f = DateFormatter()
                f.dateFormat = "EEE, d MMM"
                title = f.string(from: day)
            }
            let items = (grouped[day] ?? []).sorted { $0.startedAt > $1.startedAt }
            return (title, items)
        }
    }

    private var visibleGroupedSessions: [(String, [StudySession])] {
        var remaining = visibleCount
        var result: [(String, [StudySession])] = []
        for (title, items) in groupedSessions {
            if remaining <= 0 { break }
            let take = Array(items.prefix(remaining))
            result.append((title, take))
            remaining -= take.count
        }
        return result
    }

    var body: some View {
        NavigationStack {
            ZStack {
                CalmBackground()
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        picker
                        summaryCard
                        chartCard
                        sessionsList
                    }
                    .padding(.horizontal, DS.Metrics.screenHorizontal)
                    .padding(.top, 12)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var picker: some View {
        Picker("Range", selection: $range) {
            ForEach(Range.allCases) { r in
                Text(r.rawValue).tag(r)
            }
        }
        .pickerStyle(.segmented)
    }

    private var summaryCard: some View {
        GlassCard(cornerRadius: DS.Radius.card, padding: 16) {
            VStack(spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(formatDuration(seconds: totalSeconds))
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                        Text("Total study time")
                            .font(DS.font(.caption))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "flame.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(DS.Colors.peach)
                        .padding(10)
                        .background(Circle().fill(DS.Colors.peach.opacity(0.16)))
                }

                HStack(spacing: 10) {
                    statPill(title: "Sessions", value: "\(sessionCount)")
                    statPill(title: "Avg/day", value: formatDuration(seconds: averagePerDaySeconds))
                    statPill(title: "Streak", value: "\(appState.streakDays)d")
                }
            }
        }
    }

    private func statPill(title: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(DS.font(.subheadline, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(DS.font(.caption2))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.05)))
    }

    private var chartCard: some View {
        GlassCard(cornerRadius: DS.Radius.card, padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Text(range == .month ? "Hours per week" : "Hours per day")
                    .font(DS.font(.headline, weight: .semibold))
                Chart(chartData) { item in
                    BarMark(
                        x: .value("Day", item.label),
                        y: .value("Hours", item.hours)
                    )
                    .cornerRadius(6)
                    .foregroundStyle(
                        LinearGradient(colors: [DS.Colors.lavender, DS.Colors.babyBlue], startPoint: .top, endPoint: .bottom)
                    )
                }
                .chartYAxis {
                    AxisMarks(position: .leading)
                }
                .frame(height: 180)
                .animation(.easeOut(duration: 0.4), value: range)
            }
        }
    }

    private var sessionsList: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Sessions", subtitle: "Newest first")

            if sessions.isEmpty {
                EmptyStateView(
                    title: "No sessions yet",
                    message: "Your study sessions will appear here.",
                    icon: "clock.badge.questionmark"
                )
            } else {
                ForEach(visibleGroupedSessions, id: \.0) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(group.0)
                            .font(DS.font(.caption, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)

                        ForEach(group.1) { session in
                            sessionRow(session)
                        }
                    }
                }

                if visibleGroupedSessions.flatMap({ $0.1 }).count < sessions.count {
                    Button("Load more") {
                        visibleCount += 30
                    }
                    .font(DS.font(.subheadline, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
            }
        }
    }

    private func sessionRow(_ session: StudySession) -> some View {
        let isRunning = TimerStore.shared.active?.sessionId == session.id
        return GlassCard(cornerRadius: 18, padding: 12) {
            HStack(spacing: 12) {
                Text(session.subjectEmoji)
                    .font(.system(size: 22))
                    .frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.subjectName)
                        .font(DS.font(.subheadline, weight: .semibold))
                        .lineLimit(1)
                    if isRunning {
                        Text("Studying now")
                            .font(DS.font(.caption))
                            .foregroundStyle(DS.Colors.mint)
                    } else {
                        Text("\(timeString(session.startedAt)) - \(timeString(session.endedAt))")
                            .font(DS.font(.caption))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Text(formatDuration(seconds: session.durationSeconds))
                    .font(DS.font(.subheadline, weight: .semibold))
                    .foregroundStyle(isRunning ? DS.Colors.mint : .primary)
            }
        }
    }

    private func timeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.timeStyle = .short
        return f.string(from: date)
    }
}

private struct DayStat: Identifiable {
    let id: Date
    let label: String
    let hours: Double
}
