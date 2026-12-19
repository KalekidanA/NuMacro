// Sources/Features/Progress/ProgressTab.swift — Progress tab: three-path charts for weight and the main lifts, and the Settings entry.
//
// 1. Objective: see whether weight and strength are moving toward the goal along the plan.
// 2. Most important: the weight path and how the logged weigh-ins compare with it.
// 3. Primary action: none on this review screen; a quiet gear button opens Settings.
// 4. Removed: stat grids, weigh-in history lists and milestones until those features exist.
// 5. Feedback: weigh-ins and finished workouts show right after they are saved, and legend values follow the last week.
//    One lift shows at a time, with a menu for the others, so the screen stays calm.
import Charts
import NuMacroKit
import SwiftUI

struct ProgressTab: View {
    @Environment(AppModel.self) private var model
    @State private var showingSettings = false
    /// Nil shows the first lift.
    @State private var selectedPattern: MovementPattern?
    @State private var showingScanList = false
    @State private var showingAddScan = false
    @State private var cachedSnapshot: (key: String, value: ProgressSnapshot)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let snapshot = resolvedSnapshot
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: -Theme.Radius.sheet) {
                    hero
                        .overlay(alignment: .topTrailing) {
                            settingsButton
                                .padding(.trailing, Theme.Spacing.xl)
                                .padding(.top, proxy.safeAreaInsets.top + Theme.Spacing.s)
                        }
                    sheetContent(snapshot)
                }
            }
            .ignoresSafeArea(edges: .top)
        }
        .ignoresSafeArea(edges: .top)
        .background(Theme.background.ignoresSafeArea())
        .task(id: snapshotKey) {
            cachedSnapshot = (snapshotKey, ProgressSnapshot.make(model: model))
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
                .environment(model)
        }
        .sheet(isPresented: $showingScanList) {
            ScanListView()
                .environment(model)
        }
        .sheet(isPresented: $showingAddScan) {
            AddScanView()
                .environment(model)
        }
    }

    // MARK: Hero

    private var hero: some View {
        HeroHeader(
            title: "Progress",
            subtitle: LocalizedStringKey(model.profile?.goal.detail ?? String(localized: "Your weight path.")),
            badge: "Day \(dayNumber)",
            imageName: HeroImage.name(for: .progress),
            height: 300,
            overlap: Theme.Radius.sheet
        )
    }

    private var dayNumber: Int {
        guard let profile = model.profile else { return 1 }
        return TodayViewModel.dayNumber(startDate: profile.startDate, today: .now, calendar: model.calendar)
    }

    private var settingsButton: some View {
        Button {
            showingSettings = true
        } label: {
            Image(systemName: "gearshape.fill")
                .scaledFont(size: 17, weight: .semibold)
                .foregroundStyle(Theme.heroText)
                .frame(width: 44, height: 44)
                .background(.ultraThinMaterial, in: Circle())
                .background(Theme.glassFill, in: Circle())
                .overlay(Circle().stroke(Theme.glassBorder, lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Settings"))
    }

    // MARK: Content

    private var snapshotKey: String {
        "\(model.dataRevision)-\(model.foodCacheRevision)-\(model.mealPlanRevision)-\(dayNumber)"
    }

    /// The stored snapshot when it matches the current data, else one built for this render.
    private var resolvedSnapshot: ProgressSnapshot {
        if let cachedSnapshot, cachedSnapshot.key == snapshotKey { return cachedSnapshot.value }
        return ProgressSnapshot.make(model: model)
    }

    private func sheetContent(_ snapshot: ProgressSnapshot) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            chartSection(snapshot.chartData)
            checkInSection(snapshot.latestCalorieChange)
            muscleSection(snapshot.muscleSummary)
            strengthSection(snapshot.lifts)
            scansSection
        }
        .padding(.top, Theme.Spacing.xxl + 8)
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.bottom, Theme.Spacing.xxl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(
                topLeadingRadius: Theme.Radius.sheet,
                topTrailingRadius: Theme.Radius.sheet,
                style: .continuous
            )
            .fill(Theme.background)
        )
        .motion(snapshotKey, Motion.smooth)
    }

    private func chartSection(_ data: ProgressChartData?) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                SectionLabel("Weight path")
                Spacer(minLength: Theme.Spacing.s)
                if let data {
                    Text("Week \(data.points.last?.week ?? 0)")
                        .scaledFont(size: 12, weight: .semibold)
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            if let data {
                ThreePathChart(points: data.points, logged: data.logged, units: data.units, event: data.event)
                if data.logged.isEmpty {
                    Text("Logged weigh-ins will show as dots here as you add them.")
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                emptyState
            }
        }
        .chartCard()
    }

    // MARK: Weekly check

    /// The newest calorie change and its reason, kept on Progress after the check-in is closed.
    @ViewBuilder private func checkInSection(_ change: CalorieChange?) -> some View {
        if let change {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                SectionLabel("Weekly check")
                Text(WeeklyCheckInText.calorieChangeText(before: change.before, now: change.now))
                    .scaledFont(size: 17, weight: .bold)
                    .foregroundStyle(Theme.textPrimary)
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .motion(change.now)
                Text(WeeklyCheckInText.reasonSentence(for: change.reason))
                    .scaledFont(size: 15, weight: .medium)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .chartCard()
        }
    }

    // MARK: Muscles this week

    /// Recomputed from the finished workouts every time the tab appears or a workout finishes.
    private func muscleSection(_ summary: WeeklyMuscleSummary?) -> some View {
        WeeklyMuscleCard(summary: summary)
    }

    // MARK: Strength

    /// Left out without equipment, because those exercises have no load to chart.
    @ViewBuilder private func strengthSection(_ lifts: [StrengthLift]) -> some View {
        if let lift = lifts.first(where: { $0.pattern == selectedPattern }) ?? lifts.first {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                HStack(alignment: .firstTextBaseline) {
                    SectionLabel("Strength path")
                    Spacer(minLength: Theme.Spacing.s)
                    Text("Week \(lift.points.last?.week ?? 0)")
                        .scaledFont(size: 12, weight: .semibold)
                        .foregroundStyle(Theme.textSecondary)
                }
                liftTitle(lift, among: lifts)
                ThreePathChart(
                    points: lift.points,
                    logged: lift.sessions.enumerated().map { index, session in
                        LoggedWeightPoint(id: index, week: session.week, kg: session.estimatedMaxKg)
                    },
                    units: model.profile?.unitSystem ?? .regionDefault(),
                    subject: .strength
                )
            }
            .chartCard()
        } else if let profile = model.profile, profile.equipment != .bodyweight {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                SectionLabel("Strength path")
                Text("Your main lifts will show here after your first workout with weights.")
                    .scaledFont(size: 15, weight: .medium)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .chartCard()
        }
    }

    @ViewBuilder private func liftTitle(_ lift: StrengthLift, among lifts: [StrengthLift]) -> some View {
        if lifts.count > 1 {
            Menu {
                Picker("Lift", selection: Binding(get: { lift.pattern }, set: { selectedPattern = $0 })) {
                    ForEach(lifts) { Text(liftName($0)).tag($0.pattern) }
                }
            } label: {
                HStack(spacing: Theme.Spacing.s) {
                    Text(liftName(lift))
                        .scaledFont(size: 17, weight: .bold)
                        .multilineTextAlignment(.leading)
                    Image(systemName: "chevron.up.chevron.down")
                        .scaledFont(size: 12, weight: .semibold)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .sensoryFeedback(.selection, trigger: selectedPattern)
            .accessibilityHint(Text("Choose another lift."))
        } else {
            Text(liftName(lift))
                .scaledFont(size: 17, weight: .bold)
                .foregroundStyle(Theme.textPrimary)
        }
    }

    private func liftName(_ lift: StrengthLift) -> String {
        model.exercise(lift.exerciseID)?.name ?? lift.exerciseID
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text("Your weight path will show here once your plan starts.")
                .scaledFont(size: 15, weight: .medium)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Log your first weigh-in to see where the plan leads.")
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Theme.Spacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Body scans

    private var scansSection: some View {
        let units = model.profile?.unitSystem ?? .regionDefault()
        let bodyFatPoints = scanBodyFatPoints
        return VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(alignment: .center) {
                SectionLabel("Body scans")
                Spacer(minLength: Theme.Spacing.s)
                Button {
                    showingAddScan = true
                } label: {
                    Text(verbatim: ScanText.addScan)
                        .scaledFont(size: 14, weight: .semibold)
                        .foregroundStyle(Theme.accentText)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Opens a body scan report to import."))
            }
            if let newest = model.scans.first {
                scanSummary(newest, units: units)
                if bodyFatPoints.count >= 2 {
                    scanChart(bodyFatPoints)
                }
                Button {
                    showingScanList = true
                } label: {
                    HStack(spacing: Theme.Spacing.s) {
                        Text(verbatim: ScanText.allScans)
                            .scaledFont(size: 15, weight: .semibold)
                            .foregroundStyle(Theme.accentText)
                        Spacer(minLength: Theme.Spacing.s)
                        Image(systemName: "chevron.right")
                            .scaledFont(size: 13, weight: .semibold)
                            .foregroundStyle(Theme.textSecondary)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Opens every saved scan."))
            } else {
                Text(verbatim: ScanText.noScans)
                    .scaledFont(size: 15, weight: .medium)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .chartCard()
    }

    private func scanSummary(_ scan: BodyScan, units: UnitSystem) -> some View {
        let fields: [ScanField] = [.bodyFatPercent, .leanMass, .fatMass]
        return VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(verbatim: ScanText.dateText(scan.date))
                .scaledFont(size: 13, weight: .semibold)
                .foregroundStyle(Theme.textSecondary)
            let available = fields.filter { ScanText.value(of: $0, in: scan) != nil }
            if available.isEmpty {
                Text(verbatim: ScanText.noScanValues)
                    .scaledFont(size: 14, weight: .medium)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(available, id: \.self) { field in
                    if let value = ScanText.value(of: field, in: scan) {
                        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                            Text(verbatim: ScanText.fieldTitle(field))
                                .scaledFont(size: 14, weight: .medium)
                                .foregroundStyle(Theme.textSecondary)
                            Spacer(minLength: Theme.Spacing.s)
                            Text(verbatim: ScanText.valueText(value, for: field, units: units))
                                .scaledFont(size: 17, weight: .bold)
                                .foregroundStyle(Theme.textPrimary)
                                .monospacedDigit()
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Body fat % from every scan that has one, oldest first.
    private var scanBodyFatPoints: [ScanBodyFatPoint] {
        var points: [ScanBodyFatPoint] = []
        for scan in model.scans.reversed() {
            guard let bodyFat = scan.bodyFatPercent else { continue }
            points.append(ScanBodyFatPoint(id: points.count, date: scan.date, bodyFat: bodyFat))
        }
        return points.sorted { lhs, rhs in
            if lhs.date != rhs.date { return lhs.date < rhs.date }
            if lhs.bodyFat != rhs.bodyFat { return lhs.bodyFat < rhs.bodyFat }
            return lhs.id < rhs.id
        }
    }

    private func scanChart(_ points: [ScanBodyFatPoint]) -> some View {
        let values = points.map(\.bodyFat)
        let low = (values.min() ?? 0) - 1
        let high = (values.max() ?? 0) + 1
        let lastID = points.last?.id
        return Chart {
            ForEach(points) { point in
                LineMark(
                    x: .value("Date", point.date),
                    y: .value("Body fat", point.bodyFat)
                )
                .foregroundStyle(Theme.accent)
                .lineStyle(StrokeStyle(lineWidth: 3))
                PointMark(
                    x: .value("Date", point.date),
                    y: .value("Body fat", point.bodyFat)
                )
                .foregroundStyle(Theme.accent)
                .symbolSize(point.id == lastID ? 70 : 36)
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartYScale(domain: low...max(high, low + 1))
        .frame(height: 84)
        .accessibilityElement()
        .accessibilityLabel(Text("Body fat over scans"))
        .accessibilityValue(Text(scanChartSummary(points)))
    }

    private func scanChartSummary(_ points: [ScanBodyFatPoint]) -> String {
        guard let first = points.first, let last = points.last else {
            return String(localized: "No scans yet")
        }
        let from = first.bodyFat.formatted(.number.precision(.fractionLength(0...1)))
        let to = last.bodyFat.formatted(.number.precision(.fractionLength(0...1)))
        return String(localized: "\(points.count) scans, from \(from)% to \(to)% body fat")
    }

    // MARK: Chart data
}

private extension View {
    func chartCard() -> some View {
        padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface(radius: Theme.Radius.cardLarge)
    }
}

/// Everything Progress derives from the model, built once per data revision.
struct ProgressSnapshot {
    let chartData: ProgressChartData?
    let latestCalorieChange: CalorieChange?
    let muscleSummary: WeeklyMuscleSummary?
    let lifts: [StrengthLift]

    @MainActor
    static func make(model: AppModel, now: Date = .now) -> ProgressSnapshot {
        let change = CalorieChange.make(model: model, now: now)
        return ProgressSnapshot(
            chartData: ProgressChartData.make(model: model, now: now),
            latestCalorieChange: change,
            muscleSummary: model.weeklyMuscleSummary(on: now),
            lifts: model.strengthLifts(on: now)
        )
    }
}

/// The newest calorie change and its reason.
struct CalorieChange: Equatable {
    let before: Int
    let now: Int
    let reason: AdjusterReason

    @MainActor
    static func make(model: AppModel, now: Date = .now) -> CalorieChange? {
        guard let profile = model.profile, let weightKg = model.currentWeightKg,
              let adjustment = model.latestAdjustment, let check = model.latestCheck else { return nil }
        let before = Targets.make(
            profile: profile, weightKg: weightKg, offsetKcal: check.previousOffsetKcal,
            on: now, calendar: model.calendar
        ).calories
        let after = Targets.make(
            profile: profile, weightKg: weightKg, offsetKcal: adjustment.offsetKcal,
            on: now, calendar: model.calendar
        ).calories
        return CalorieChange(before: before, now: after, reason: adjustment.reason)
    }
}

struct ProgressChartData {
    let points: [ThreePathPoint]
    let logged: [LoggedWeightPoint]
    let units: UnitSystem
    let event: ChartEventMarker?

    @MainActor
    static func make(model: AppModel, now: Date = .now) -> ProgressChartData? {
        let calendar = model.calendar
        guard let profile = model.profile, let targets = model.targets(on: now) else { return nil }
        let points = ThreePathProjection.make(
            profile: profile,
            samples: model.samples,
            targets: targets,
            adherence: model.planAdherence(on: now),
            today: now,
            calendar: calendar
        )
        let start = calendar.startOfDay(for: profile.startDate)
        let todayStart = calendar.startOfDay(for: now)
        let logged: [LoggedWeightPoint] = model.samples.enumerated().compactMap { index, sample in
            let day = calendar.startOfDay(for: sample.date)
            guard day >= start, day <= todayStart else { return nil }
            let days = calendar.dateComponents([.day], from: start, to: day).day ?? 0
            return LoggedWeightPoint(
                id: index, week: Double(max(days, 0)) / 7.0, kg: sample.kg, date: sample.date
            )
        }
        let event = profile.eventDate.map { date -> ChartEventMarker in
            let eventDay = calendar.startOfDay(for: date)
            let days = calendar.dateComponents([.day], from: start, to: eventDay).day ?? 0
            let name = EventText.displayName(profile.eventName) ?? EventText.chartFallbackName
            return ChartEventMarker(week: Double(max(days, 0)) / 7.0, name: name)
        }
        return ProgressChartData(points: points, logged: logged, units: profile.unitSystem, event: event)
    }
}

private struct ScanBodyFatPoint: Identifiable {
    let id: Int
    let date: Date
    let bodyFat: Double
}

// MARK: Previews

@MainActor
private func previewModel() -> AppModel? {
    guard let model = PreviewData.model() else { return nil }
    let now = Date.now
    let calendar = Calendar.current
    let start = calendar.date(byAdding: .day, value: -18, to: now) ?? now
    let profile = UserProfile(
        name: "Alex",
        sex: .male,
        birthDate: calendar.date(byAdding: .year, value: -30, to: now) ?? now,
        heightCm: 180,
        startWeightKg: 82.4,
        lifestyle: .light,
        goal: .loseFat,
        pace: .standard,
        targetWeightKg: 76,
        startDate: start
    )
    try? model.completeOnboarding(profile, termsVersion: "1.0", now: now)
    return model
}

@MainActor
private func seedPreviewWeights(_ model: AppModel) async {
    let now = Date.now
    let calendar = Calendar.current
    let readings: [(Int, Double)] = [
        (-18, 82.4), (-15, 82.1), (-12, 81.8), (-9, 81.7),
        (-6, 81.4), (-3, 81.1), (0, 80.9)
    ]
    for (offset, kg) in readings {
        guard let date = calendar.date(byAdding: .day, value: offset, to: now) else { continue }
        try? await model.logWeight(kg: kg, date: date)
    }
    for (offset, kg) in [(-16, 40.0), (-9, 42.5), (-2, 45)] {
        guard let date = calendar.date(byAdding: .day, value: offset, to: now) else { continue }
        try? model.startWorkout(now: date)
        for planned in model.activeWorkout?.planned ?? [] {
            try? model.logSet(LoggedSet(loadKg: kg, reps: 8), exerciseID: planned.exerciseID, now: date)
        }
        _ = try? model.finishWorkout(now: date)
    }
}

#Preview("Light") {
    if let model = previewModel() {
        ProgressTab()
            .environment(model)
            .preferredColorScheme(.light)
            .task { await seedPreviewWeights(model) }
    }
}

#Preview("Dark") {
    if let model = previewModel() {
        ProgressTab()
            .environment(model)
            .preferredColorScheme(.dark)
            .task { await seedPreviewWeights(model) }
    }
}
