import SwiftUI

/// In prose, a `*` touching a value on both sides is multiplication. Left for
/// Markdown, `O(rows*cols) time, O(rows*cols) space` loses both signs and
/// italicises everything between them. `**bold**` and `*emphasis*` still parse,
/// because their markers have a space or a line boundary on one side.
enum LessonProseFormatting {
    static func escapingMultiplicationSigns(_ prose: String) -> String {
        guard prose.contains("*") else { return prose }
        let characters = Array(prose)
        var result = ""
        result.reserveCapacity(prose.count)
        for (index, character) in characters.enumerated() {
            if character == "*", index > 0, index + 1 < characters.count,
               isOperand(characters[index - 1], closing: true),
               isOperand(characters[index + 1], closing: false) {
                result.append("\\")
            }
            result.append(character)
        }
        return result
    }

    private static func isOperand(_ character: Character, closing: Bool) -> Bool {
        character.isLetter || character.isNumber || character == (closing ? ")" : "(")
    }
}

func lessonFormattedText(
    _ paragraph: String,
    plainColor: Color = CrabrixTheme.muted
) -> Text {
    let parts = paragraph.split(separator: "`", omittingEmptySubsequences: false)
    guard !parts.count.isMultiple(of: 2) else {
        return Text(paragraph).foregroundColor(plainColor)
    }
    return parts.enumerated().reduce(Text("")) { result, element in
        let (index, part) = element
        if index.isMultiple(of: 2) {
            let prose = (try? AttributedString(
                markdown: LessonProseFormatting.escapingMultiplicationSigns(String(part)),
                options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
            )) ?? AttributedString(String(part))
            return result + Text(prose).foregroundColor(plainColor)
        }
        return result + Text(String(part))
            .font(.system(.body, design: .monospaced).weight(.semibold))
            .foregroundColor(CrabrixTheme.lessonCode)
    }
}

enum LessonNavigationFooterVisibility {
    /// The footer is an overlay, so the end of the lesson needs enough room to
    /// scroll clear of it before the action appears.
    static let contentBottomClearance: CGFloat = 96
    static let revealDistance: CGFloat = 24

    static func shouldShow(
        contentHeight: CGFloat,
        visibleMaxY: CGFloat,
        containerHeight: CGFloat
    ) -> Bool {
        guard contentHeight > 0, containerHeight > 0 else { return false }
        return contentHeight - visibleMaxY <= revealDistance
    }
}

struct LessonDetailView: View {
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @EnvironmentObject private var progress: CrabrixProgressStore
    let lesson: RustLesson
    let writing: RustLessonWriting
    let lessonDepth: RustLessonDepth
    let illustration: LessonIllustration?
    /// A bridge lesson's comparison with the learner's previous language.
    let bridge: LessonBridge?
    /// Titles of the installed lessons this bridge lesson credits.
    let bridgeCreditTitles: [String]
    /// "Known from C" when a bridge lesson already credited this one.
    let knownFrom: String?
    let courseTheme: RustCourseTheme
    let isCompleted: Bool
    let onStart: () -> Void
    var onOpenCompanion: (() -> Void)? = nil
    let onComplete: () -> Void
    var onPassedReview: ((Date) -> Void)? = nil
    let onShowAchievements: () -> Void
    let replayMethod: String?
    let onOpenReplay: ((AtlasRecording) -> Void)?
    /// Called once, with the first answer the reader commits to.
    var onAnswer: (Int, Bool) -> Void = { _, _ in }
    /// "Learn this lesson with AI"; nil hides the action.
    var learnWithAI: LessonAIContext? = nil

    @State private var page = 0
    @State private var showsReplay = false
    @State private var showsLearnWithAI = false
    @State private var selectedAnswer: Int?
    @State private var reviewStartedAt: Date?
    @State private var lastWrongAnswer: Int?
    /// How many times this lesson's quick check has been answered wrongly, so
    /// a second miss can say more than the first.
    @State private var wrongAttempts = 0
    /// The first answer this learner actually got wrong. The trap card used to
    /// strike out whichever wrong answer came first in the list, which was
    /// often not the one they had picked.
    @State private var firstWrongChoice: Int?
    /// Each horizontally paged step owns a separate vertical scroll position.
    /// Keeping their footer state separate prevents an action from the previous
    /// step flashing over the next one while its geometry settles.
    @State private var footerVisibility: [Int: Bool] = [:]
    /// Code blocks on the current page, which scroll sideways on their own. A
    /// plain box, not observed: their frames move on every scrolled frame and
    /// only the swipe reads them.
    @State private var horizontalScrollRegions = HorizontalScrollRegions.Box()
    @State private var answerScrollVersion = 0

    private var brief: RustLessonBrief { lesson.brief(writing: writing, theme: courseTheme) }
    private var practice: RustLessonPractice { lesson.lessonPractice(writing: writing) }
    private var depth: RustLessonDepth { lessonDepth }
    /// The quick check gates the rest of the lesson, so it needs an answer
    /// before the summary page becomes reachable at all.
    private var isQuickCheckAnswered: Bool { selectedAnswer == practice.correctAnswer }
    private var isLive: Bool {
        if case .planned = lesson.exercise { return false }
        return true
    }
    private var showsNavigationFooter: Bool {
        page == 2 || (page == 1 && isQuickCheckAnswered)
            || (footerVisibility[page] ?? false)
    }

    init(
        lesson: RustLesson,
        writing: RustLessonWriting,
        lessonDepth: RustLessonDepth,
        illustration: LessonIllustration? = nil,
        bridge: LessonBridge? = nil,
        bridgeCreditTitles: [String] = [],
        knownFrom: String? = nil,
        courseTheme: RustCourseTheme,
        isCompleted: Bool,
        savedAnswer: Int? = nil,
        replayMethod: String? = nil,
        onOpenReplay: ((AtlasRecording) -> Void)? = nil,
        onStart: @escaping () -> Void,
        onOpenCompanion: (() -> Void)? = nil,
        onComplete: @escaping () -> Void,
        onPassedReview: ((Date) -> Void)? = nil,
        onShowAchievements: @escaping () -> Void,
        onAnswer: @escaping (Int, Bool) -> Void = { _, _ in },
        learnWithAI: LessonAIContext? = nil
    ) {
        self.lesson = lesson
        self.writing = writing
        self.lessonDepth = lessonDepth
        self.illustration = illustration
        self.bridge = bridge
        self.bridgeCreditTitles = bridgeCreditTitles
        self.knownFrom = knownFrom
        self.replayMethod = replayMethod
        self.onOpenReplay = onOpenReplay
        self.courseTheme = courseTheme
        self.isCompleted = isCompleted
        self.onStart = onStart
        self.onOpenCompanion = onOpenCompanion
        self.onComplete = onComplete
        self.onPassedReview = onPassedReview
        self.onShowAchievements = onShowAchievements
        self.onAnswer = onAnswer
        self.learnWithAI = learnWithAI
        // Older installations did not persist the chosen answer, and a pack can
        // move the correct one. A completed lesson opens as answered regardless.
        let restored = LessonAnswerRestoration.state(
            savedAnswer: savedAnswer, isCompleted: isCompleted, correctAnswer: writing.correctAnswer
        )
        _selectedAnswer = State(initialValue: restored.selected)
        _lastWrongAnswer = State(initialValue: restored.lastWrong)
    }

    var body: some View {
        VStack(spacing: 0) {
            progressHeader

            ZStack(alignment: .bottom) {
                currentPage
                    .id(page)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .coordinateSpace(.named(HorizontalScrollRegions.space))
                    .onPreferenceChange(HorizontalScrollRegions.Key.self) { horizontalScrollRegions.frames = $0 }
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 30, coordinateSpace: .named(HorizontalScrollRegions.space))
                            .onEnded { value in
                                // A swipe that starts on code scrolls the code; it
                                // used to turn the page at the same time.
                                guard !horizontalScrollRegions.frames.contains(where: { $0.contains(value.startLocation) })
                                else { return }
                                let horizontal = value.translation.width
                                guard abs(horizontal) > 70,
                                      abs(horizontal) > abs(value.translation.height) * 1.4
                                else { return }
                                moveToPage(page + (horizontal < 0 ? 1 : -1))
                            }
                    )

                // Always in the hierarchy, only ever faded and slid. Inserting
                // and removing it re-laid out the page, so text and cards
                // changed width the moment the actions appeared.
                navigationFooter
                    .opacity(showsNavigationFooter ? 1 : 0)
                    .offset(y: showsNavigationFooter ? 0 : 24)
                    .allowsHitTesting(showsNavigationFooter)
                    .accessibilityHidden(!showsNavigationFooter)
                    .zIndex(1)
            }
        }
        .background {
            ZStack {
                CrabrixTheme.background.ignoresSafeArea()
                LinearGradient(
                    colors: [brief.tint.opacity(0.08), .clear, CrabrixTheme.blue.opacity(0.04)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            }
        }
        .foregroundStyle(CrabrixTheme.primary)
        .navigationTitle(lesson.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsReplay) {
            if let replayMethod, let onOpenReplay {
                AtlasReplayScreen(method: replayMethod, lessonID: lesson.id,
                    source: writing.exampleCode, variation: depth.transferChallenge, onOpenCopy: onOpenReplay)
                    .presentationDetents([.large]).presentationDragIndicator(.visible)
            }
        }
        .toolbar {
            if AcademyAIFeature.isEnabled, learnWithAI != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showsLearnWithAI = true
                    } label: {
                        Label("Learn this lesson with AI", systemImage: "sparkles")
                    }
                    .accessibilityLabel("Learn this lesson with AI")
                    .accessibilityIdentifier("lesson-learn-with-ai")
                }
            }
        }
        .sheet(isPresented: $showsLearnWithAI) {
            if let learnWithAI {
                LessonAISheet(context: learnWithAI)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    @ViewBuilder
    private var currentPage: some View {
        switch page {
        case 0: conceptPage
        case 1: practicePage
        default: readyPage
        }
    }

    private func moveToPage(_ next: Int) {
        guard (0...2).contains(next), next < 2 || isQuickCheckAnswered else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            footerVisibility[next] = false
            page = next
        }
    }

    @ViewBuilder
    private var progressHeader: some View {
        if verticalSizeClass == .compact {
            compactProgressHeader
        } else {
            regularProgressHeader
        }
    }

    /// Landscape phones have little height, so the header takes a single row
    /// and leaves the rest to the lesson.
    private var compactProgressHeader: some View {
        HStack(spacing: 12) {
            Text("STEP \(page + 1) OF 3")
                .font(.caption2.monospaced().bold())
                .foregroundStyle(brief.tint)
            progressBars
            Label("\(lesson.minutes) MIN", systemImage: "clock.fill")
                .font(.caption2.monospaced())
                .foregroundStyle(CrabrixTheme.muted)
            Button(action: onShowAchievements) {
                Label("\(CrabrixPointsFormatter.string(progress.state.totalPoints))", systemImage: "star.fill")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(CrabrixTheme.background.opacity(0.8), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Rating \(progress.state.totalPoints), \(progress.earnedAchievements.count) achievements. Open profile")
        }
        .padding(.vertical, 6)
        .crabrixPageContent(maximumWidth: CrabrixPageLayout.readingMaximumWidth)
        .background(CrabrixTheme.panel.opacity(0.96))
    }

    private var progressBars: some View {
        HStack(spacing: 7) {
            ForEach(0..<3, id: \.self) { index in
                Capsule()
                    .fill(index <= page ? brief.tint : CrabrixTheme.border)
                    .frame(height: 5)
                    .animation(.easeInOut(duration: 0.2), value: page)
            }
        }
    }

    private var regularProgressHeader: some View {
        VStack(spacing: 10) {
            HStack {
                Text("LESSON · STEP \(page + 1) OF 3")
                    .font(.caption2.monospaced().bold())
                    .foregroundStyle(brief.tint)
                Spacer()
                Label("\(lesson.minutes) MIN", systemImage: "clock.fill")
                    .font(.caption2.monospaced())
                    .foregroundStyle(CrabrixTheme.muted)
            }

            Button(action: onShowAchievements) {
                HStack(spacing: 6) {
                    Image(systemName: "star.fill")
                        .foregroundStyle(CrabrixTheme.amber)
                    Text("\(CrabrixPointsFormatter.string(progress.state.totalPoints)) rating")
                    Text("·")
                    Image(systemName: "rosette")
                        .foregroundStyle(CrabrixTheme.mint)
                    Text("\(progress.earnedAchievements.count) achievements")
                    Image(systemName: "chevron.right")
                        .font(.caption2.bold())
                }
                .font(.caption2.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(CrabrixTheme.background.opacity(0.8), in: Capsule())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel("Rating \(progress.state.totalPoints), \(progress.earnedAchievements.count) achievements. Open profile")

            progressBars
        }
        .padding(.top, 14)
        .padding(.bottom, 12)
        .crabrixPageContent(maximumWidth: CrabrixPageLayout.readingMaximumWidth)
        .background(CrabrixTheme.panel.opacity(0.96))
    }

    private var conceptPage: some View {
        lessonScrollPage(index: 0) {
            LessonPageHeading(
                step: "01 · UNDERSTAND",
                title: lesson.title,
                subtitle: lesson.concept,
                systemImage: brief.systemImage,
                tint: brief.tint
            )

            if let knownFrom {
                Label {
                    Text("\(knownFrom). A bridge lesson already counts this one as done. Finish it here to make it a regular completion.")
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "checkmark.seal.fill")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(RustCourseTheme.bridges.primaryColor)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RustCourseTheme.bridges.primaryColor.opacity(0.09), in: RoundedRectangle(cornerRadius: 14))
                .accessibilityElement(children: .combine)
            }

            if let illustration,
               let image = UIImage(contentsOfFile: illustration.url.path) {
                VStack(alignment: .leading, spacing: 8) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .accessibilityLabel(illustration.alt)
                    Text(illustration.caption)
                        .font(.caption)
                        .foregroundStyle(CrabrixTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
            }

            LessonCard(title: "Why this matters", systemImage: "book.pages.fill", tint: brief.tint) {
                formattedParagraph(brief.summary, plainColor: CrabrixTheme.primary)
                    .font(.title3.weight(.semibold))
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(
                        Array(brief.explanation.components(separatedBy: "\n\n").enumerated()),
                        id: \.offset
                    ) { _, paragraph in
                        formattedParagraph(paragraph)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                // A bridge lesson shows its Rust example beside the other language.
                if bridge == nil, let example = brief.example {
                    VStack(alignment: .leading, spacing: 8) {
                        formattedParagraph(example.caption)
                            .font(.caption)
                            .fixedSize(horizontal: false, vertical: true)
                        HighlightedCodeBlock(code: example.code)
                    }
                    .padding(.top, 4)
                }
            }

            if let bridge {
                LessonBridgeComparison(
                    bridge: bridge,
                    rustCode: writing.exampleCode,
                    rustCaption: writing.exampleCaption,
                    creditTitles: bridgeCreditTitles,
                    tint: brief.tint
                )
            }

            if replayMethod != nil, onOpenReplay != nil {
                LessonCard(title: "See the algorithm unfold", systemImage: "play.rectangle.fill", tint: CrabrixTheme.blue) {
                    Text("Replay this exact example with its Rust source, call stack and changing data. Download just this section for offline playback.")
                        .font(.subheadline).foregroundStyle(CrabrixTheme.muted)
                    Button("Watch algorithm steps", systemImage: "play.fill") { showsReplay = true }
                        .buttonStyle(.borderedProminent).tint(CrabrixTheme.blue).foregroundStyle(CrabrixTheme.onAccent)
                        .accessibilityIdentifier("atlas-open-replay")
                }
            }

            LessonCard(title: "The rule", systemImage: "lightbulb.fill", tint: CrabrixTheme.amber) {
                formattedParagraph(practice.rule, plainColor: CrabrixTheme.primary)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            }

            LessonCard(title: "Build the mental model", systemImage: "point.3.connected.trianglepath.dotted", tint: CrabrixTheme.blue) {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(depth.traceSteps.enumerated()), id: \.offset) { index, step in
                        LessonTraceStepRow(index: index + 1, step: step, tint: brief.tint)
                    }
                }
            }

            objectives
        }
    }

    private func formattedParagraph(
        _ paragraph: String,
        plainColor: Color = CrabrixTheme.muted
    ) -> Text { lessonFormattedText(paragraph, plainColor: plainColor) }

    private var objectives: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(brief.objectives, id: \.self) { objective in
                Label(objective, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(CrabrixTheme.primary)
                    .labelStyle(LessonObjectiveLabelStyle())
            }
        }
        .padding(18)
        .background(CrabrixTheme.panel, in: RoundedRectangle(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).stroke(CrabrixTheme.border) }
    }

    private var practicePage: some View {
        lessonScrollPage(index: 1) {
            LessonPageHeading(
                step: "02 · PRACTICE",
                title: "Make the rule concrete",
                subtitle: brief.task,
                systemImage: "hand.tap.fill",
                tint: CrabrixTheme.blue
            )

            VStack(alignment: .leading, spacing: 10) {
                Text("CODE SNAPSHOT")
                    .font(.caption2.monospaced().bold())
                    .foregroundStyle(CrabrixTheme.blue)
                HighlightedCodeBlock(code: practice.code, fontSize: 14)
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("QUICK CHECK")
                    .font(.caption2.monospaced().bold())
                    .foregroundStyle(CrabrixTheme.coral)
                formattedParagraph(practice.question, plainColor: CrabrixTheme.primary)
                    .font(.title3.bold())

                ForEach(
                    Array(LessonAnswerOrder.displayOrder(lessonID: lesson.id, count: practice.answers.count).enumerated()),
                    id: \.element
                ) { position, index in
                    answerButton(practice.answers[index], at: index, displayPosition: position)
                }

                if !isQuickCheckAnswered {
                    Label(
                        "Answer to unlock the rest of the lesson.",
                        systemImage: "lock.fill"
                    )
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CrabrixTheme.muted)
                }

                if selectedAnswer != nil || lastWrongAnswer != nil {
                    Label(
                        isQuickCheckAnswered
                            ? "Correct — \(practice.feedback)"
                            : "Not quite — read the hint and try again.",
                        systemImage: isQuickCheckAnswered
                            ? "checkmark.circle.fill"
                            : "arrow.counterclockwise.circle.fill"
                    )
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(
                        isQuickCheckAnswered
                            ? CrabrixTheme.mint
                            : CrabrixTheme.amber
                    )
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(18)
            .background(CrabrixTheme.panel, in: RoundedRectangle(cornerRadius: 18))
            .overlay { RoundedRectangle(cornerRadius: 18).stroke(CrabrixTheme.border) }
            .id("practice-answer")

            // A learner who is stuck used to get the same one-line feedback
            // however often they tried. The first miss offers the lesson's own
            // hint; a second one states the rule that decides the answer.
            if !isQuickCheckAnswered, wrongAttempts > 0 {
                LessonCard(title: "Hint", systemImage: "lightbulb.fill", tint: CrabrixTheme.amber) {
                    // This lesson's own rule, which is what decides the
                    // question. A generic "read the diagnostic" line would be
                    // the same sentence in all 142 lessons.
                    formattedParagraph(practice.rule, plainColor: CrabrixTheme.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    if wrongAttempts > 1, let index = firstWrongChoice {
                        Divider().overlay(CrabrixTheme.border)
                        formattedParagraph("“\(practice.answers[index])” is the assumption to drop.")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id("practice-hint")
            }

            // Only for a learner who actually picked a wrong answer. Striking
            // out an option nobody chose read as an accusation of a mistake
            // that never happened.
            if isQuickCheckAnswered, let trap = firstWrongChoice {
                LessonCard(
                    title: "Why your first answer fails",
                    systemImage: "exclamationmark.bubble.fill",
                    tint: CrabrixTheme.amber
                ) {
                    formattedParagraph("“\(practice.answers[trap])”", plainColor: CrabrixTheme.primary)
                        .font(.headline)
                        .strikethrough(color: CrabrixTheme.coral)
                        .fixedSize(horizontal: false, vertical: true)
                    formattedParagraph(practice.rule, plainColor: CrabrixTheme.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    private var readyPage: some View {
        lessonScrollPage(index: 2) {
            LessonPageHeading(
                step: "03 · APPLY",
                title: isLive ? "Ready for the compiler" : "Lock in the idea",
                subtitle: isLive
                    ? "Use real rustc output as evidence."
                    : "Finish this lesson and unlock the next node.",
                systemImage: isLive ? "hammer.fill" : "checkmark.seal.fill",
                tint: CrabrixTheme.mint
            )

            if let onOpenCompanion {
                LessonCard(title: "Task Ledger route project", systemImage: "terminal.fill", tint: CrabrixTheme.blue) {
                    Text("Practise the route commands in your own editable project. Its README covers Git, CLI, HTTP, SQL and delivery.")
                    Button(action: onOpenCompanion) { Label("Open Task Ledger", systemImage: "folder.badge.plus") }
                        .buttonStyle(.bordered)
                }
            }

            LessonCard(title: "Success looks like", systemImage: "flag.checkered", tint: CrabrixTheme.mint) {
                formattedParagraph(brief.success, plainColor: CrabrixTheme.primary)
                    .font(.title3.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Label(
                    isLive ? "The bundled compiler checks the final result." : "Your course map records this lesson locally.",
                    systemImage: isLive ? "cpu.fill" : "internaldrive.fill"
                )
                .font(.subheadline)
                .foregroundStyle(CrabrixTheme.muted)
            }

            LessonCard(title: "Transfer challenge", systemImage: "arrow.triangle.branch", tint: CrabrixTheme.coral) {
                formattedParagraph(depth.transferChallenge, plainColor: CrabrixTheme.primary)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Label(
                    isLive
                        ? "Predict first. Compiler or observable behaviour is the evidence; a guess is not."
                        : "Predict first, then try it in a project of your own. The app does not check this challenge.",
                    systemImage: "checkmark.seal.fill"
                )
                .font(.subheadline)
                .foregroundStyle(CrabrixTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
            }

            if !depth.connections.isEmpty {
                LessonCard(title: "Connect the idea", systemImage: "link", tint: CrabrixTheme.blue) {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(depth.connections.enumerated()), id: \.offset) { _, connection in
                            LessonConnectionRow(connection: connection)
                        }
                    }
                }
            }

            if isCompleted {
                Label(
                    "Already completed — review is free, keeps its answer, and awards no additional rating.",
                    systemImage: "checkmark.circle.fill"
                )
                    .font(.headline)
                    .foregroundStyle(CrabrixTheme.mint)
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CrabrixTheme.mint.opacity(0.09), in: RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    private func answerButton(_ answer: String, at index: Int, displayPosition: Int) -> some View {
        let isSelected = selectedAnswer == index || lastWrongAnswer == index
        return Button {
            guard !isCompleted, selectedAnswer == nil else { return }
            if onPassedReview != nil, reviewStartedAt == nil { reviewStartedAt = Date() }
            let correct = index == practice.correctAnswer
            withAnimation(.easeInOut(duration: 0.16)) {
                if correct {
                    selectedAnswer = index
                    lastWrongAnswer = nil
                } else {
                    lastWrongAnswer = index
                }
            }
            if !correct {
                wrongAttempts += 1
                if firstWrongChoice == nil { firstWrongChoice = index }
            }
            onAnswer(index, correct)
            answerScrollVersion += 1
        } label: {
            HStack(spacing: 12) {
                Text(String(UnicodeScalar(65 + displayPosition)!))
                    .font(.caption.monospaced().bold())
                    .foregroundStyle(isSelected ? CrabrixTheme.onAccent : CrabrixTheme.muted)
                    .frame(width: 28, height: 28)
                    .background(isSelected ? brief.tint : CrabrixTheme.raised, in: Circle())
                formattedParagraph(answer, plainColor: CrabrixTheme.primary)
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.leading)
                Spacer()
                if isSelected {
                    Image(systemName: index == practice.correctAnswer ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(index == practice.correctAnswer ? CrabrixTheme.mint : CrabrixTheme.amber)
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity)
            .background(isSelected ? brief.tint.opacity(0.10) : CrabrixTheme.background.opacity(0.45))
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay {
                RoundedRectangle(cornerRadius: 13)
                    .stroke(isSelected ? brief.tint : CrabrixTheme.border)
            }
            .opacity(isQuickCheckAnswered && !isSelected ? 0.55 : 1)
        }
        .buttonStyle(.plain)
        .disabled(isCompleted || isQuickCheckAnswered)
    }

    private var navigationFooter: some View {
        HStack(spacing: 12) {
            if page > 0 {
                Button {
                    moveToPage(page - 1)
                } label: {
                    Label("Back", systemImage: "arrow.left")
                        .frame(minWidth: 90)
                }
                .buttonStyle(.bordered)
            }

            Spacer(minLength: 0)

            if page < 2 {
                Button {
                    moveToPage(page + 1)
                } label: {
                    Label(
                        page == 0 ? "Try a quick check" : "Continue",
                        systemImage: "arrow.right"
                    )
                    .frame(minWidth: 180)
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(CrabrixTheme.onAccent)
                .tint(brief.tint)
                .disabled(page == 1 && !isQuickCheckAnswered)
            } else {
                Button {
                    if isLive {
                        onStart()
                    } else {
                        if isQuickCheckAnswered, let reviewStartedAt { onPassedReview?(reviewStartedAt) }
                        onComplete()
                    }
                } label: {
                    Label(
                        isLive
                            ? (isCompleted ? "Restart compiler lab" : "Open compiler lab")
                            : (isCompleted ? "Next lesson" : "Complete & continue"),
                        systemImage: isLive ? "hammer.fill" : "checkmark.circle.fill"
                    )
                    .frame(minWidth: 200)
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(CrabrixTheme.onAccent)
                .tint(isLive ? CrabrixTheme.coral : CrabrixTheme.mint)
            }
        }
        .font(.headline)
        .padding(.vertical, 14)
        .crabrixPageContent(maximumWidth: CrabrixPageLayout.readingMaximumWidth)
    }

    private func lessonScrollPage<Content: View>(
        index: Int,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        GeometryReader { container in
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    content()
                }
                .padding(.horizontal, 22)
                .padding(.top, 22)
                .padding(
                    .bottom,
                    22 + LessonNavigationFooterVisibility.contentBottomClearance
                )
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
                // Pinned to the container: a child that refuses to compress used
                // to widen its own page, so the three steps of one lesson ended up
                // with three different text widths. Measured here because
                // containerRelativeFrame kept the old width across a rotation.
                .frame(width: container.size.width)
            }
            .accessibilityIdentifier("lesson-reading-\(index)")
            .onChange(of: answerScrollVersion) { _, _ in
                guard index == 1 else { return }
                Task { @MainActor in
                    await Task.yield()
                    withAnimation(.easeInOut(duration: 0.25)) {
                        reader.scrollTo(
                            isQuickCheckAnswered ? "practice-answer" : "practice-hint",
                            anchor: .bottom
                        )
                    }
                }
            }
            .onScrollGeometryChange(for: Bool.self) { geometry in
                LessonNavigationFooterVisibility.shouldShow(
                    contentHeight: geometry.contentSize.height,
                    visibleMaxY: geometry.visibleRect.maxY,
                    containerHeight: geometry.containerSize.height
                )
            } action: { _, shouldShow in
                guard footerVisibility[index] != shouldShow else { return }
                withAnimation(.easeInOut(duration: 0.18)) {
                    footerVisibility[index] = shouldShow
                }
            }
        }
        }
    }
}

/// The other language beside Rust. iPad shows both panes at once; a phone
/// switches between them so neither snippet wraps into an unreadable column.
private struct LessonBridgeComparison: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var showsRust = false
    let bridge: LessonBridge
    let rustCode: String
    let rustCaption: String
    let creditTitles: [String]
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("\(bridge.fromLabel) next to Rust", systemImage: "arrow.left.arrow.right")
                .font(.headline)
                .foregroundStyle(tint)

            if horizontalSizeClass == .regular {
                HStack(alignment: .top, spacing: 12) {
                    pane(title: bridge.fromLabel, code: bridge.fromCode, path: bridge.from.snippetPath,
                         caption: bridge.fromCaption)
                    pane(title: "Rust", code: rustCode, path: "snippet.rs", caption: rustCaption)
                }
            } else {
                Picker("Language", selection: $showsRust) {
                    Text(bridge.fromLabel).tag(false)
                    Text("Rust").tag(true)
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Show the \(bridge.fromLabel) or the Rust version")
                if showsRust {
                    pane(title: "Rust", code: rustCode, path: "snippet.rs", caption: rustCaption)
                } else {
                    pane(title: bridge.fromLabel, code: bridge.fromCode, path: bridge.from.snippetPath,
                         caption: bridge.fromCaption)
                }
            }

            contrasts

            if !creditTitles.isEmpty {
                Label {
                    Text(creditLine)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(RustCourseTheme.bridges.primaryColor)
                }
                .font(.subheadline)
                .foregroundStyle(CrabrixTheme.primary)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CrabrixTheme.panel, in: RoundedRectangle(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).stroke(tint.opacity(0.25)) }
    }

    private var creditLine: String {
        let count = creditTitles.count
        let noun = count == 1 ? "lesson" : "lessons"
        return "Completing this lesson also marks \(count) \(noun) as known: \(creditTitles.joined(separator: ", "))."
    }

    private func pane(title: String, code: String, path: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.caption2.monospaced().bold())
                .foregroundStyle(title == "Rust" ? tint : CrabrixTheme.muted)
                .accessibilityAddTraits(.isHeader)
            HighlightedCodeBlock(code: code, filePath: path)
                .accessibilityLabel("\(title) code")
            lessonFormattedText(caption)
                .font(.caption)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var contrasts: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 14, verticalSpacing: 10) {
            GridRow {
                Text(bridge.fromLabel.uppercased())
                Text("RUST")
            }
            .font(.caption2.monospaced().bold())
            .foregroundStyle(CrabrixTheme.muted)
            ForEach(Array(bridge.contrasts.enumerated()), id: \.offset) { _, contrast in
                Divider().overlay(CrabrixTheme.border)
                GridRow {
                    lessonFormattedText(contrast.from)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    lessonFormattedText(contrast.rust, plainColor: CrabrixTheme.primary)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("In \(bridge.fromLabel): \(contrast.from). In Rust: \(contrast.rust)")
            }
        }
    }
}

private struct LessonTraceStepRow: View {
    let index: Int
    let step: RustLessonDepth.TraceStep
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(index)")
                .font(.caption.monospaced().bold())
                .foregroundStyle(CrabrixTheme.onAccent)
                .frame(width: 28, height: 28)
                .background(tint, in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(step.title)
                    .font(.subheadline.weight(.bold))
                lessonFormattedText(step.detail)
                    .font(.subheadline)
                    .foregroundStyle(CrabrixTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct LessonConnectionRow: View {
    let connection: RustLessonDepth.Connection

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: connection.direction == .previous ? "arrow.up.left.circle.fill" : "arrow.down.right.circle.fill")
                .foregroundStyle(connection.direction == .previous ? CrabrixTheme.muted : CrabrixTheme.mint)
            VStack(alignment: .leading, spacing: 3) {
                Text(connection.direction == .previous ? "BUILDS ON" : "LEADS TO")
                    .font(.caption2.monospaced().bold())
                    .foregroundStyle(CrabrixTheme.muted)
                Text(connection.title)
                    .font(.subheadline.weight(.bold))
                Text(connection.concept)
                    .font(.caption)
                    .foregroundStyle(CrabrixTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct LessonPageHeading: View {
    let step: String
    let title: String
    let subtitle: String
    let systemImage: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: systemImage)
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 64, height: 64)
                .background(tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 18))
            VStack(alignment: .leading, spacing: 6) {
                Text(step)
                    .font(.caption2.monospaced().bold())
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                lessonFormattedText(subtitle)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("lesson-page-heading")
    }
}

private struct LessonCard<Content: View>: View {
    let title: String
    let systemImage: String
    let tint: Color
    let content: Content

    init(
        title: String,
        systemImage: String,
        tint: Color,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.systemImage = systemImage
        self.tint = tint
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .foregroundStyle(tint)
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CrabrixTheme.panel, in: RoundedRectangle(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).stroke(tint.opacity(0.25)) }
    }
}

private struct LessonObjectiveLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .top, spacing: 9) {
            configuration.icon.foregroundStyle(CrabrixTheme.mint)
            configuration.title
        }
    }
}

private struct RustLessonBrief {
    let summary: String
    let explanation: String
    /// A short, highlighted snippet that shows the idea before the exercise.
    let example: RustLessonExample?
    let objectives: [String]
    let task: String
    let success: String
    let systemImage: String
    let tint: Color
}

private struct RustLessonExample {
    let caption: String
    let code: String
}

private struct RustLessonPractice {
    let rule: String
    let code: String
    let question: String
    let answers: [String]
    let correctAnswer: Int
    let feedback: String
}

private extension RustLesson {
    func lessonPractice(writing: RustLessonWriting) -> RustLessonPractice {
        return RustLessonPractice(
            rule: writing.rule,
            code: writing.practiceCode,
            question: writing.question,
            answers: writing.answers,
            correctAnswer: writing.correctAnswer,
            feedback: writing.feedback
        )
    }

    func brief(writing: RustLessonWriting, theme: RustCourseTheme) -> RustLessonBrief {
        return RustLessonBrief(
            summary: writing.summary,
            explanation: writing.explanation,
            example: RustLessonExample(caption: writing.exampleCaption, code: writing.exampleCode),
            objectives: hasCompilerLab
                ? [concept, "Read the relevant compiler evidence", "Make one intentional code change"]
                : [concept, "Read the example and predict what it does", "Answer the quick check"],
            task: writing.task,
            success: writing.success,
            systemImage: lessonIcon,
            tint: theme.primaryColor
        )
    }

    private var lessonIcon: String {
        switch exercise {
        case .runnable: "terminal.fill"
        case .borrowDiagnostic: "link.badge.plus"
        case .multiFile: "folder.fill.badge.gearshape"
        case .algorithmChallenge: "function"
        case .planned: "book.closed.fill"
        }
    }

}
