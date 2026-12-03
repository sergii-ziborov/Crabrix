import SwiftUI

struct LearnPathView: View {
    @State private var isResetConfirmationPresented = false

    let units: [RustLearningUnit]
    let courseTitle: String
    let courseTheme: RustCourseTheme
    /// Completed or credited lessons; both count as done on the path.
    let completedLessonIDs: Set<String>
    /// "Known from C" for lessons credited by a bridge lesson.
    var creditLabels: [String: String] = [:]
    var unlockScope: RustLessonProgression.UnlockScope = .course
    var overview: CourseOverview? = nil
    let onResetProgress: () -> Void
    let onOpenLesson: (RustLesson) -> Void

    private var completedLessonCount: Int {
        RustLessonProgression.completedCount(
            in: units,
            completedLessonIDs: completedLessonIDs
        )
    }

    private var lessons: [RustLesson] { RustLessonProgression.lessons(in: units) }

    private var isCourseCompleted: Bool {
        !lessons.isEmpty && completedLessonCount == lessons.count
    }

    private var courseEntryLesson: RustLesson? {
        if isCourseCompleted { return lessons.first }
        return lessons.first(where: { !completedLessonIDs.contains($0.id) })
            ?? lessons.first
    }

    private var readyLessonIDs: Set<String> {
        RustLessonProgression.readyLessonIDs(
            in: units,
            completedLessonIDs: completedLessonIDs,
            scope: unlockScope
        )
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 30) {
                VStack(spacing: 12) {
                    LearningHero(
                        completedLessonCount: completedLessonCount,
                        totalLessonCount: lessons.count,
                        actionTitle: isCourseCompleted
                            ? "Review course from start"
                            : (completedLessonCount == 0 ? "Start course" : "Continue course"),
                        actionSystemImage: isCourseCompleted
                            ? "arrow.counterclockwise"
                            : "arrow.right",
                        theme: courseTheme,
                        onAction: {
                            guard let courseEntryLesson else { return }
                            onOpenLesson(courseEntryLesson)
                        }
                    )

                    Button {
                        isResetConfirmationPresented = true
                    } label: {
                        Label("Reset course progress", systemImage: "arrow.counterclockwise")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(CrabrixTheme.coral)
                }

                if let overview {
                    CourseOverviewCard(
                        overview: overview,
                        lessonCount: lessons.count,
                        totalMinutes: lessons.reduce(0) { $0 + $1.minutes },
                        theme: courseTheme
                    )
                }

                ForEach(units) { unit in
                    LearningUnitMap(
                        unit: unit,
                        completedLessonIDs: completedLessonIDs,
                        creditLabels: creditLabels,
                        readyLessonIDs: readyLessonIDs,
                        courseTheme: courseTheme,
                        onOpenLesson: onOpenLesson
                    )
                }

                LearningLegend(showsKnown: lessons.contains { creditLabels[$0.id] != nil })
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 22)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .background {
            ZStack {
                CrabrixTheme.background.ignoresSafeArea()
                LinearGradient(
                    colors: [courseTheme.primaryColor.opacity(0.10), .clear, courseTheme.secondaryColor.opacity(0.06)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            }
        }
        .foregroundStyle(CrabrixTheme.primary)
        .navigationTitle(courseTitle)
        .navigationBarTitleDisplayMode(.inline)
        .alert(
            "Reset progress in \(courseTitle)?",
            isPresented: $isResetConfirmationPresented
        ) {
            Button("Reset course progress", role: .destructive, action: onResetProgress)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Lessons and answers restart. Projects and earned rewards stay.")
        }
    }
}

/// "About this course" under the progress card: a short description first, the
/// rest (outcomes, why this library, the comparison) one tap away so the path
/// stays near the top.
struct CourseOverviewCard: View {
    let overview: CourseOverview
    let lessonCount: Int
    let totalMinutes: Int
    let theme: RustCourseTheme
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("ABOUT THIS COURSE")
                    .font(.caption2.monospaced().bold())
                    .foregroundStyle(theme.primaryColor)
                Spacer(minLength: 8)
                Text("\(lessonCount) lessons · ~\(Self.duration(totalMinutes))")
                    .font(.caption2.monospaced())
                    .foregroundStyle(CrabrixTheme.muted)
            }

            Text(overview.about)
                .font(.subheadline)
                .foregroundStyle(CrabrixTheme.primary)
                .fixedSize(horizontal: false, vertical: true)

            if isExpanded {
                section("YOU WILL BE ABLE TO") {
                    ForEach(overview.outcomes, id: \.self) { outcome in
                        Label(outcome, systemImage: "checkmark.circle.fill")
                            .labelStyle(OverviewBulletStyle(tint: theme.primaryColor))
                    }
                }

                if !overview.why.isEmpty {
                    section(overview.comparison.map { "WHY \($0.subject.uppercased())" } ?? "WHY THIS") {
                        ForEach(overview.why, id: \.self) { reason in
                            Text(reason)
                                .font(.subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                if let comparison = overview.comparison {
                    section("\(comparison.subject.uppercased()) VS \(comparison.alternative.uppercased())") {
                        ForEach(comparison.rows, id: \.aspect) { row in
                            comparisonRow(row, comparison: comparison)
                        }
                    }
                }

                if let footnote = overview.footnote {
                    Text(footnote)
                        .font(.caption)
                        .foregroundStyle(CrabrixTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button {
                withAnimation(.easeInOut(duration: 0.25)) { isExpanded.toggle() }
            } label: {
                Label(isExpanded ? "Show less" : "What you'll learn and why",
                      systemImage: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(theme.primaryColor)
            .accessibilityIdentifier("course-overview-toggle")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CrabrixTheme.panel, in: CrabrixCardShape(cornerRadius: 20))
        .overlay { CrabrixCardShape(cornerRadius: 20).stroke(CrabrixTheme.border, lineWidth: 1) }
    }

    private func section<Content: View>(_ title: String,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption2.monospaced().bold())
                .foregroundStyle(CrabrixTheme.muted)
            content()
        }
        .foregroundStyle(CrabrixTheme.primary)
    }

    /// Stacked rather than a three-column table, which left each cell a few
    /// words wide on a phone.
    private func comparisonRow(_ row: CourseOverview.Row,
                               comparison: CourseOverview.Comparison) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(row.aspect)
                .font(.caption.weight(.semibold))
                .foregroundStyle(CrabrixTheme.muted)
            comparisonValue(comparison.subject, row.subject, tint: theme.primaryColor)
            comparisonValue(comparison.alternative, row.alternative, tint: CrabrixTheme.muted)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CrabrixTheme.raised, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }

    private func comparisonValue(_ name: String, _ value: String, tint: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(name)
                .font(.caption2.monospaced().bold())
                .foregroundStyle(tint)
                .frame(width: 92, alignment: .leading)
            Text(value)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    static func duration(_ minutes: Int) -> String {
        guard minutes >= 60 else { return "\(minutes) min" }
        let hours = Double(minutes) / 60
        return hours < 10 ? String(format: "%.1f h", hours) : "\(Int(hours.rounded())) h"
    }
}

private struct OverviewBulletStyle: LabelStyle {
    let tint: Color
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            configuration.icon.font(.caption).foregroundStyle(tint)
            configuration.title.font(.subheadline).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct LearningHero: View {
    let completedLessonCount: Int
    let totalLessonCount: Int
    let actionTitle: String
    let actionSystemImage: String
    let theme: RustCourseTheme
    let onAction: () -> Void

    private var progress: Double {
        guard totalLessonCount > 0 else { return 0 }
        return Double(completedLessonCount) / Double(totalLessonCount)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(completedLessonCount) of \(totalLessonCount) lessons")
                    .font(.headline)
                Spacer(minLength: 8)
                Text("\(Int((progress * 100).rounded()))%")
                    .font(.subheadline.monospaced().bold())
                    .foregroundStyle(CrabrixTheme.muted)
            }

            ProgressView(value: progress)
                .progressViewStyle(LearningProgressStyle(tint: theme.primaryColor))
                .accessibilityLabel("\(completedLessonCount) of \(totalLessonCount) lessons complete")

            Button(action: onAction) {
                Label(actionTitle, systemImage: actionSystemImage)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .foregroundStyle(CrabrixTheme.onAccent)
            .tint(theme.primaryColor)
        }
        .padding(20)
        .background(
            LinearGradient(
                colors: [CrabrixTheme.raised, CrabrixTheme.panel],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(CrabrixCardShape(cornerRadius: 24))
        .overlay {
            CrabrixCardShape(cornerRadius: 24)
                .stroke(CrabrixTheme.border, lineWidth: 1)
        }
    }
}

private struct LearningUnitMap: View {
    let unit: RustLearningUnit
    let completedLessonIDs: Set<String>
    let creditLabels: [String: String]
    let readyLessonIDs: Set<String>
    let courseTheme: RustCourseTheme
    let onOpenLesson: (RustLesson) -> Void

    /// The lesson a reader just tried to open too early.
    @State private var blocked: RustLesson?

    private let rowHeight: CGFloat = 124

    private var palette: LearningPalette {
        LearningPalette(
            primary: courseTheme.primaryColor,
            secondary: courseTheme.secondaryColor,
            symbol: unit.level == 1 ? "sparkles" : "flag.checkered"
        )
    }

    private var completedCount: Int {
        unit.lessons.filter(isCompleted).count
    }

    /// Names the lesson standing in the way, rather than only refusing.
    private func blockedMessage(for lesson: RustLesson) -> String {
        guard let index = unit.lessons.firstIndex(where: { $0.id == lesson.id }),
              index > 0
        else {
            return "Lessons unlock in order. Finish the ones before this first."
        }
        let previous = unit.lessons[index - 1]
        return "\(lesson.title) unlocks once you finish \(previous.title). "
            + "The path builds on itself, so the order is the point."
    }

    var body: some View {
        VStack(spacing: 0) {
            UnitBanner(
                unit: unit,
                palette: palette,
                completedCount: completedCount
            )
            .zIndex(2)

            GeometryReader { geometry in
                let width = geometry.size.width

                ZStack(alignment: .topLeading) {
                    TrailLine(
                        lessonCount: unit.lessons.count,
                        width: width,
                        rowHeight: rowHeight,
                        tint: palette.primary
                    )

                    ForEach(Array(unit.lessons.enumerated()), id: \.element.id) { index, lesson in
                        LessonMapNode(
                            lesson: lesson,
                            lessonNumber: index + 1,
                            state: state(for: lesson),
                            knownLabel: creditLabels[lesson.id],
                            palette: palette,
                            labelToRight: labelToRight(at: index),
                            onOpen: { onOpenLesson(lesson) },
                            onBlocked: { blocked = lesson }
                        )
                        .frame(width: width, height: rowHeight)
                        .offset(y: CGFloat(index) * rowHeight)
                    }
                }
            }
            .frame(height: CGFloat(unit.lessons.count) * rowHeight + 8)
            .padding(.horizontal, 4)
        }
        .alert(
            "Not yet",
            isPresented: Binding(get: { blocked != nil }, set: { if !$0 { blocked = nil } }),
            presenting: blocked
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { lesson in
            Text(blockedMessage(for: lesson))
        }
        .background(CrabrixTheme.panel)
        .clipShape(CrabrixCardShape(cornerRadius: 22))
        .overlay {
            CrabrixCardShape(cornerRadius: 22)
                .stroke(CrabrixTheme.border, lineWidth: 1)
        }
    }

    private func state(for lesson: RustLesson) -> LessonMapState {
        if creditLabels[lesson.id] != nil { return .known }
        if isCompleted(lesson) { return .completed }
        return readyLessonIDs.contains(lesson.id) ? .ready : .locked
    }

    private func isCompleted(_ lesson: RustLesson) -> Bool {
        completedLessonIDs.contains(lesson.id)
    }

    private func labelToRight(at index: Int) -> Bool {
        LessonMapLayout.labelToRight(at: index)
    }
}

struct UnitBanner: View {
    let unit: RustLearningUnit
    let palette: LearningPalette
    let completedCount: Int

    private var progress: Double {
        guard !unit.lessons.isEmpty else { return 0 }
        return Double(completedCount) / Double(unit.lessons.count)
    }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(palette.primary.opacity(0.12))
                Image(systemName: palette.symbol)
                    .font(.title2.bold())
                    .foregroundStyle(palette.primary)
            }
            .frame(width: 54, height: 54)

            VStack(alignment: .leading, spacing: 4) {
                Text("CHAPTER \(unit.level)")
                    .font(.caption2.monospaced().bold())
                    .foregroundStyle(CrabrixTheme.muted)
                Text(unit.title)
                    .font(.title3.bold())
                    .foregroundStyle(CrabrixTheme.primary)
                Text(unit.subtitle)
                    .font(.caption)
                    .foregroundStyle(CrabrixTheme.muted)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 6) {
                Text("\(completedCount)/\(unit.lessons.count)")
                    .font(.caption.monospaced().bold())
                    .foregroundStyle(CrabrixTheme.primary)
                ProgressView(value: progress)
                    .progressViewStyle(LearningProgressStyle(tint: palette.primary))
                    .frame(width: 66)
            }
        }
        .padding(16)
        .background(CrabrixTheme.raised)
        .overlay(alignment: .top) {
            LinearGradient(colors: [palette.primary, palette.secondary],
                           startPoint: .leading, endPoint: .trailing)
                .frame(height: 3)
        }
        .clipShape(CrabrixCardShape(cornerRadius: 22))
        .shadow(color: palette.primary.opacity(0.12), radius: 10, y: 4)
    }
}

/// A consistent readable track across appearances. Keep ProgressView's native
/// value/accessibility semantics while drawing its determinate fill in SwiftUI.
private struct LearningProgressStyle: ProgressViewStyle {
    let tint: Color

    func makeBody(configuration: Configuration) -> some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(CrabrixTheme.muted.opacity(0.18))
                Capsule().fill(tint)
                    .frame(width: geometry.size.width * max(0, min(1, configuration.fractionCompleted ?? 0)))
            }
        }
        .frame(height: 4)
    }
}

private struct TrailLine: View {
    let lessonCount: Int
    let width: CGFloat
    let rowHeight: CGFloat
    let tint: Color

    var body: some View {
        ZStack {
            trailPath
                .stroke(
                    CrabrixTheme.muted.opacity(0.12),
                    style: StrokeStyle(lineWidth: 12, lineCap: .round, lineJoin: .round)
                )
            trailPath
                .stroke(
                    tint.opacity(0.34),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round, dash: [4, 9])
                )
        }
    }

    private var trailPath: Path {
        Path { path in
            guard lessonCount > 0 else { return }
            var current = point(at: 0)
            path.move(to: current)

            for index in 1..<lessonCount {
                let next = point(at: index)
                let midpointY = (current.y + next.y) / 2
                path.addCurve(
                    to: next,
                    control1: CGPoint(x: current.x, y: midpointY),
                    control2: CGPoint(x: next.x, y: midpointY)
                )
                current = next
            }
        }
    }

    private func point(at index: Int) -> CGPoint {
        CGPoint(
            x: LessonMapLayout.nodeCenterX(width: width, index: index),
            y: CGFloat(index) * rowHeight + rowHeight / 2
        )
    }
}

private struct LessonMapNode: View {
    let lesson: RustLesson
    let lessonNumber: Int
    let state: LessonMapState
    /// Set for a lesson a bridge lesson credited, e.g. "Known from C".
    var knownLabel: String? = nil
    let palette: LearningPalette
    let labelToRight: Bool
    let onOpen: () -> Void
    /// Called instead of `onOpen` when the lesson is still locked.
    let onBlocked: () -> Void

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let index = lessonNumber - 1
            let nodeX = LessonMapLayout.nodeCenterX(width: width, index: index)
            let labelWidth = LessonMapLayout.labelWidth(for: width)
            let labelX = LessonMapLayout.labelCenterX(
                width: width,
                nodeX: nodeX,
                labelWidth: labelWidth,
                labelToRight: labelToRight
            )

            Button {
                // The button style only dimmed a locked node; the action still
                // fired, so a locked lesson opened anyway. Order is the point
                // of the path, so it is enforced here.
                if state == .locked { onBlocked() } else { onOpen() }
            } label: {
                ZStack {
                    lessonLabel
                        .frame(width: labelWidth)
                        .position(x: labelX, y: geometry.size.height / 2)

                    lessonNode
                        .position(x: nodeX, y: geometry.size.height / 2)
                }
                .frame(width: width, height: geometry.size.height)
                .clipped()
                .contentShape(Rectangle())
            }
            .buttonStyle(LessonMapButtonStyle(isEnabled: state != .locked))
            .accessibilityLabel("Lesson \(lessonNumber), \(lesson.title), \(knownLabel ?? state.accessibilityLabel)")
        }
    }

    private var lessonNode: some View {
        ZStack {
            if state == .ready {
                Circle()
                    .stroke(palette.primary.opacity(0.34), lineWidth: 3)
                    .frame(width: 82, height: 82)
                Circle()
                    .stroke(palette.primary.opacity(0.16), lineWidth: 2)
                    .frame(width: 94, height: 94)
            }

            Circle()
                .fill(nodeGradient)
                .frame(width: 68, height: 68)
                .overlay {
                    Circle()
                        .stroke(CrabrixTheme.primary.opacity(state == .locked ? 0.18 : 0.25), lineWidth: 1)
                }
                .shadow(color: nodeShadow, radius: state == .ready ? 14 : 4, y: 6)

            Image(systemName: state.symbol(for: lesson))
                .font(.system(size: 23, weight: .bold))
                .foregroundStyle(nodeIconColor)
        }
        .frame(width: 96, height: 96)
    }

    private var lessonLabel: some View {
        VStack(alignment: labelToRight ? .leading : .trailing, spacing: 5) {
            // No lesson number in front: the path already shows the order, and
            // the number cost the title the room it needed, so most titles were
            // cut after a word or two. Read by VoiceOver from the button label.
            Text(lesson.title)
                .font(.subheadline.bold())
                .foregroundStyle(state == .locked ? CrabrixTheme.muted : CrabrixTheme.primary)
                .multilineTextAlignment(labelToRight ? .leading : .trailing)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: labelToRight ? .leading : .trailing)

            Text(lesson.concept)
                .font(.caption)
                .foregroundStyle(CrabrixTheme.muted)
                .multilineTextAlignment(labelToRight ? .leading : .trailing)
                .lineLimit(2)

            Text(knownLabel.map { $0.uppercased() } ?? state.badge(minutes: lesson.minutes))
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(state.tint(palette: palette))
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(state.tint(palette: palette).opacity(0.11), in: Capsule())
        }
    }

    /// The locked circle is nearly white in the light theme, so a white icon on
    /// it was invisible. Every state now picks a colour that contrasts with its
    /// own fill rather than assuming a dark background.
    private var nodeIconColor: Color {
        switch state {
        case .completed, .known, .ready: CrabrixTheme.onAccent
        case .locked: CrabrixTheme.muted
        }
    }

    private var nodeGradient: LinearGradient {
        switch state {
        case .completed:
            LinearGradient(colors: [RustCourseTheme.basics.primaryColor,
                                    RustCourseTheme.basics.secondaryColor],
                           startPoint: .top, endPoint: .bottom)
        case .known:
            LinearGradient(colors: [RustCourseTheme.bridges.primaryColor,
                                    RustCourseTheme.bridges.secondaryColor],
                           startPoint: .top, endPoint: .bottom)
        case .ready:
            LinearGradient(colors: [palette.primary, palette.secondary], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .locked:
            LinearGradient(colors: [CrabrixTheme.raised, CrabrixTheme.editor], startPoint: .top, endPoint: .bottom)
        }
    }

    private var nodeShadow: Color {
        switch state {
        case .completed: CrabrixTheme.mint.opacity(0.28)
        case .known: RustCourseTheme.bridges.primaryColor.opacity(0.28)
        case .ready: palette.primary.opacity(0.38)
        case .locked: .black.opacity(0.15)
        }
    }
}

private struct LessonMapButtonStyle: ButtonStyle {
    let isEnabled: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && isEnabled ? 0.975 : 1)
            .opacity(configuration.isPressed && isEnabled ? 0.82 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

private struct LearningLegend: View {
    var showsKnown = false

    var body: some View {
        HStack(spacing: 18) {
            LegendItem(color: CrabrixTheme.mint, icon: "checkmark", text: "Complete")
            if showsKnown {
                LegendItem(color: RustCourseTheme.bridges.primaryColor, icon: "checkmark.seal.fill", text: "Known")
            }
            LegendItem(color: CrabrixTheme.coral, icon: "play.fill", text: "Live lab")
            LegendItem(color: CrabrixTheme.raised, icon: "lock.fill", text: "Coming next", foreground: CrabrixTheme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .crabrixPanel(cornerRadius: 16)
    }
}

private struct LegendItem: View {
    let color: Color
    let icon: String
    let text: String
    var foreground: Color = CrabrixTheme.onAccent

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(foreground)
                .frame(width: 22, height: 22)
                .background(color, in: Circle())
            Text(text)
                .font(.caption2)
                .foregroundStyle(CrabrixTheme.muted)
        }
    }
}

private enum LessonMapState: Equatable {
    case completed
    /// Credited by a bridge lesson: done for the path, still openable.
    case known
    case ready
    case locked

    var accessibilityLabel: String {
        switch self {
        case .completed: "complete"
        case .known: "known from a bridge course"
        case .ready: "available"
        case .locked: "coming later"
        }
    }

    func badge(minutes: Int) -> String {
        switch self {
        case .completed: "COMPLETE"
        case .known: "KNOWN"
        case .ready: "START · \(minutes) MIN"
        case .locked: "COMING NEXT"
        }
    }

    func tint(palette: LearningPalette) -> Color {
        switch self {
        case .completed: CrabrixTheme.mint
        case .known: RustCourseTheme.bridges.primaryColor
        case .ready: palette.primary
        case .locked: CrabrixTheme.muted
        }
    }

    func symbol(for lesson: RustLesson) -> String {
        if self == .completed { return "checkmark" }
        if self == .known { return "checkmark.seal.fill" }
        if self == .locked { return "lock.fill" }
        return lesson.symbol
    }
}

struct LearningPalette {
    let primary: Color
    let secondary: Color
    let symbol: String

    static func palette(for level: Int) -> LearningPalette {
        switch level {
        case 1:
            LearningPalette(primary: RustCourseTheme.projects.primaryColor,
                            secondary: RustCourseTheme.projects.secondaryColor, symbol: "sparkles")
        case 2:
            LearningPalette(primary: RustCourseTheme.ownership.primaryColor,
                            secondary: RustCourseTheme.ownership.secondaryColor, symbol: "link")
        case 3:
            LearningPalette(primary: RustCourseTheme.systems.primaryColor,
                            secondary: RustCourseTheme.systems.secondaryColor, symbol: "shippingbox.fill")
        case 4:
            LearningPalette(primary: RustCourseTheme.concurrency.primaryColor,
                            secondary: RustCourseTheme.concurrency.secondaryColor, symbol: "function")
        default:
            LearningPalette(primary: RustCourseTheme.basics.primaryColor,
                            secondary: RustCourseTheme.basics.secondaryColor, symbol: "flag.checkered")
        }
    }
}

/// Geometry for the winding lesson path. It deliberately exposes pure helpers
/// so narrow iPhones and Split View widths can be regression-tested without
/// taking screenshots. Labels always remain inside `edgeInset`, while nodes
/// occupy two lanes rather than placing a label-bearing node in the centre.
enum LessonMapLayout {
    static let edgeInset: CGFloat = 8
    static let nodeDiameter: CGFloat = 96
    static let labelGap: CGFloat = 6

    static func trailFraction(at index: Int) -> CGFloat {
        switch index % 4 {
        case 0, 3: 0.23
        default: 0.77
        }
    }

    static func labelToRight(at index: Int) -> Bool {
        trailFraction(at: index) < 0.5
    }

    static func nodeCenterX(width: CGFloat, index: Int) -> CGFloat {
        let radius = nodeDiameter / 2
        let minimum = edgeInset + radius
        let maximum = max(minimum, width - edgeInset - radius)
        return clamp(width * trailFraction(at: index), minimum, maximum)
    }

    /// All the room beside a node, up to a readable maximum. A fixed share of the
    /// width (43%) left phone titles about 150 pt, cut after a word or two.
    static func labelWidth(for width: CGFloat) -> CGFloat {
        let available = max(0, width - edgeInset * 2)
        let besideNode = width - edgeInset - nodeCenterX(width: width, index: 0)
            - nodeDiameter / 2 - labelGap
        return min(260, available, max(112, besideNode))
    }

    static func labelCenterX(
        width: CGFloat,
        nodeX: CGFloat,
        labelWidth: CGFloat,
        labelToRight: Bool
    ) -> CGFloat {
        let halfLabel = labelWidth / 2
        let direction: CGFloat = labelToRight ? 1 : -1
        let ideal = nodeX + direction * (nodeDiameter / 2 + labelGap + halfLabel)
        let minimum = edgeInset + halfLabel
        let maximum = max(minimum, width - edgeInset - halfLabel)
        return clamp(ideal, minimum, maximum)
    }

    private static func clamp(
        _ value: CGFloat,
        _ minimum: CGFloat,
        _ maximum: CGFloat
    ) -> CGFloat {
        min(max(value, minimum), maximum)
    }
}

private extension RustLesson {
    var symbol: String {
        switch id {
        case "what-is-rust", "c-what-rust-is", "node-what-rust-is": "info.circle.fill"
        case "hello-rust": "terminal.fill"
        case "variables": "equal.circle.fill"
        case "types": "square.stack.3d.up.fill"
        case "control-flow": "arrow.triangle.branch"
        case "ownership": "key.fill"
        case "borrowing": "link"
        case "slices": "square.split.2x1.fill"
        case "lifetimes-intro", "lifetimes": "hourglass"
        case "structs": "shippingbox.fill"
        case "enums": "switch.2"
        case "option-result": "questionmark.diamond.fill"
        case "collections": "tray.2.fill"
        case "generics": "chevron.left.forwardslash.chevron.right"
        case "traits": "puzzlepiece.extension.fill"
        case "iterators": "arrow.triangle.2.circlepath"
        case "modules": "folder.fill"
        case "testing": "checkmark.seal.fill"
        case "errors": "exclamationmark.triangle.fill"
        case "concurrency": "circle.hexagongrid.fill"
        default: "circle.fill"
        }
    }
}
