import SwiftUI

/// The Cards tab: every deck one tap away, without opening Learn first.
/// Sessions count toward the same total as Flashcards in Learn.
struct FlashcardsTab: View {
    let completedLessonIDs: Set<String>
    @AppStorage("crabrix.learn.flashcardSessions") private var flashcardSessions = 0

    var body: some View {
        NavigationStack {
            FlashcardsView(completedLessonIDs: completedLessonIDs) { flashcardSessions += 1 }
        }
    }
}

struct FlashcardsView: View {
    let completedLessonIDs: Set<String>
    let onComplete: () -> Void

    @EnvironmentObject private var academy: AcademyContentStore
    @EnvironmentObject private var backup: LearningBackupCoordinator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var database: FlashcardReviewDatabase?
    @State private var lessonCards: [Flashcard] = []
    @State private var records: [String: FlashcardReviewRecord] = [:]
    @State private var mode: FlashcardMode?
    @State private var finishedMode: FlashcardMode?
    @State private var queue: [Flashcard] = []
    @State private var index = 0
    @State private var revealed = false
    @State private var requeued: Set<String> = []
    @State private var attemptID = UUID().uuidString
    @State private var isLoading = true
    @State private var reviewed = 0
    @State private var remembered = 0
    @State private var again = 0
    @State private var dragX: CGFloat = 0
    @State private var fly: CGSize = .zero
    @State private var isLeaving = false
    @State private var flips = 0
    @State private var lastGrade: FlashcardGrade?
    @State private var gradeTick = 0
    @State private var menuAppeared = false
    @State private var errorMessage: String?

    private var current: Flashcard? { queue.indices.contains(index) ? queue[index] : nil }
    private var eligible: [Flashcard] { FlashcardDeck.learned(lessonCards, completedLessonIDs: completedLessonIDs) }
    private var reviewDue: Int { FlashcardReviewQueue.due(eligible, records: records, now: Date()).count }

    var body: some View {
        Group {
            if isLoading {
                CrabrixLoadingView("Preparing your cards…", placement: .centered)
            } else if let mode, let card = current {
                session(mode: mode, card: card)
            } else {
                ScrollView {
                    VStack(spacing: 18) {
                        if let finishedMode { summary(finishedMode) } else { menu }
                        errorView
                    }
                    .padding(20).padding(.bottom, 60)
                    .frame(maxWidth: 680).frame(maxWidth: .infinity)
                }
            }
        }
        .foregroundStyle(CrabrixTheme.primary)
        .background(CrabrixTheme.background.ignoresSafeArea())
        .navigationTitle("Flashcards")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: flips)
        .sensoryFeedback(trigger: gradeTick) { _, _ in
            switch lastGrade {
            case .easy: .impact(weight: .medium, intensity: 0.8)
            case .hard: .impact(weight: .light, intensity: 0.6)
            case .again, nil: .impact(flexibility: .soft, intensity: 0.7)
            }
        }
        .task { await load() }
        .onAppear { refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .flashcardReviewSaved)) { _ in
            if mode == nil { refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .learningProgressRestored)) { _ in
            if mode == nil { refresh() }
        }
    }

    @ViewBuilder private var errorView: some View {
        if let errorMessage {
            Text(errorMessage).font(.callout).foregroundStyle(CrabrixTheme.coral)
                .accessibilityIdentifier("flashcards-save-error")
        }
    }

    // MARK: - Deck menu

    private var menu: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                Image(systemName: "rectangle.stack.fill")
                    .font(.system(size: 44)).foregroundStyle(CrabrixTheme.coral)
                    .symbolEffect(.bounce, value: menuAppeared)
                    .accessibilityHidden(true)
                Text("What do you want to practise?").font(.title2.bold()).multilineTextAlignment(.center)
                Text("Tap a card to flip it. Swipe right if it was easy, left if you didn’t know.")
                    .font(.callout).foregroundStyle(CrabrixTheme.muted).multilineTextAlignment(.center)
            }
            .padding(.top, 12).padding(.bottom, 6)

            ForEach(Array(FlashcardMode.allCases.enumerated()), id: \.element) { position, deck in
                deckTile(deck)
                    .opacity(menuAppeared || reduceMotion ? 1 : 0)
                    .offset(y: menuAppeared || reduceMotion ? 0 : 24)
                    .animation(.spring(response: 0.42, dampingFraction: 0.82).delay(Double(position) * 0.06),
                               value: menuAppeared)
            }
            if database == nil {
                Button("Try again") { Task { await load() } }.buttonStyle(.bordered)
            }
            Text("Your review history is saved on this device.")
                .font(.caption).foregroundStyle(CrabrixTheme.muted).multilineTextAlignment(.center)
                .padding(.top, 6)
        }
        .onAppear { menuAppeared = true }
    }

    private func tint(_ deck: FlashcardMode) -> Color {
        switch deck {
        case .review: CrabrixTheme.coral
        case .syntax: CrabrixTheme.blue
        case .interview: CrabrixTheme.violet
        }
    }

    private struct DeckStatus {
        let badge: String
        let detail: String
        let canStart: Bool
    }

    private func status(_ deck: FlashcardMode) -> DeckStatus {
        let now = Date()
        switch deck {
        case .review:
            if eligible.isEmpty {
                return DeckStatus(badge: "LOCKED", detail: "Finish a lesson to add its questions here", canStart: false)
            }
            if reviewDue == 0 {
                return DeckStatus(badge: "CAUGHT UP", detail: "\(eligible.count) cards · come back when one is due", canStart: false)
            }
            return DeckStatus(badge: "\(reviewDue) DUE", detail: "\(eligible.count) cards from your lessons", canStart: true)
        case .syntax, .interview:
            let cards = FlashcardStarterDeck.cards(for: deck)
            let fresh = FlashcardStarterDeck.newCount(cards, records: records)
            let due = FlashcardStarterDeck.dueCount(cards, records: records, now: now)
            if fresh == 0 && due == 0 {
                return DeckStatus(badge: "CAUGHT UP", detail: "All \(cards.count) cards learned · reviews return when due", canStart: false)
            }
            let parts = [fresh > 0 ? "\(fresh) new" : nil, due > 0 ? "\(due) to review" : nil].compactMap { $0 }
            return DeckStatus(badge: fresh == cards.count ? "NEW" : "\(cards.count - fresh)/\(cards.count)",
                              detail: parts.joined(separator: " · "), canStart: true)
        }
    }

    private func deckTile(_ deck: FlashcardMode) -> some View {
        let state = status(deck)
        let color = tint(deck)
        return Button { start(deck) } label: {
            HStack(spacing: 14) {
                Image(systemName: deck.systemImage)
                    .font(.title3.weight(.semibold)).foregroundStyle(color)
                    .frame(width: 46, height: 46)
                    .background(color.opacity(0.14), in: CrabrixCardShape(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(deck.title).font(.headline)
                        Text(state.badge).font(.caption2.monospaced().bold())
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .foregroundStyle(state.canStart ? color : CrabrixTheme.muted)
                            .background((state.canStart ? color : CrabrixTheme.muted).opacity(0.14), in: Capsule())
                    }
                    Text(deck.subtitle).font(.callout).foregroundStyle(CrabrixTheme.muted)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Text(state.detail).font(.caption.monospaced()).foregroundStyle(CrabrixTheme.muted)
                }
                Spacer(minLength: 4)
                Image(systemName: state.canStart ? "play.fill" : "checkmark")
                    .font(.callout.bold()).foregroundStyle(state.canStart ? color : CrabrixTheme.muted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .crabrixPanel(cornerRadius: 18)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlashcardPressStyle())
        .disabled(!state.canStart || database == nil)
        .opacity(state.canStart ? 1 : 0.62)
        .accessibilityElement(children: .combine)
        .accessibilityHint(state.canStart ? "Starts a session" : state.detail)
        .accessibilityIdentifier("flashcards-deck-\(deck.rawValue)")
    }

    // MARK: - Summary

    private func summary(_ deck: FlashcardMode) -> some View {
        VStack(spacing: 18) {
            Image(systemName: "sparkles")
                .font(.system(size: 48)).foregroundStyle(tint(deck))
                .symbolEffect(.bounce, value: reviewed)
                .padding(.top, 24).accessibilityHidden(true)
            Text("A little stronger, card by card.").font(.title2.bold()).multilineTextAlignment(.center)
            HStack(spacing: 28) {
                summaryStat("Cards", reviewed)
                summaryStat("Felt easy", remembered)
                summaryStat("Again", again)
            }
            if status(deck).canStart {
                Button { start(deck) } label: {
                    Label("Keep going", systemImage: "play.fill")
                        .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent).tint(tint(deck))
                .foregroundStyle(CrabrixTheme.onAccent)
                .accessibilityIdentifier("flashcards-continue")
            } else {
                Label("You’re caught up in \(deck.title).", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(CrabrixTheme.mint)
            }
            Button {
                withAnimation(.snappy) { finishedMode = nil; menuAppeared = false }
            } label: {
                Label("Choose another deck", systemImage: "square.stack")
                    .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 10)
            }
            .buttonStyle(.bordered).tint(CrabrixTheme.primary)
            .accessibilityIdentifier("flashcards-decks")
        }
        .transition(.scale(scale: 0.94).combined(with: .opacity))
    }

    private func summaryStat(_ title: String, _ value: Int) -> some View {
        VStack(spacing: 4) {
            Text("\(value)").font(.title.bold()).monospacedDigit().contentTransition(.numericText())
            Text(title).font(.caption).foregroundStyle(CrabrixTheme.muted)
        }
    }

    // MARK: - Session

    private func session(mode: FlashcardMode, card: Flashcard) -> some View {
        VStack(spacing: 16) {
            sessionHeader(mode: mode, card: card)
            ZStack {
                stackBehind(mode: mode)
                cardView(mode: mode, card: card)
                    .id("\(index)-\(card.id)")
                    .transition(reduceMotion ? .opacity : .asymmetric(
                        insertion: .scale(scale: 0.9).combined(with: .opacity).combined(with: .offset(y: 26)),
                        removal: .identity))
                    .padding(.bottom, peek)
            }
            .frame(maxWidth: .infinity, maxHeight: 620)
            .frame(maxHeight: .infinity)
            .animation(.snappy(duration: 0.25), value: peek)
            errorView
        }
        .padding(.horizontal, 20).padding(.top, 12)
        .frame(maxWidth: 680).frame(maxWidth: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) { actions(mode: mode) }
    }

    private func sessionHeader(mode: FlashcardMode, card: Flashcard) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(mode.sessionLabel, systemImage: mode.systemImage)
                    .font(.caption.monospaced().bold()).foregroundStyle(tint(mode))
                Spacer()
                Text("\(index + 1) / \(queue.count)").font(.caption.monospaced()).monospacedDigit()
                    .contentTransition(.numericText())
                Button(action: endSession) {
                    Image(systemName: "xmark").font(.caption.bold())
                        .frame(width: 30, height: 30)
                        .background(CrabrixTheme.panel, in: Circle())
                }
                .buttonStyle(FlashcardPressStyle())
                .accessibilityLabel("End session")
                .accessibilityIdentifier("flashcards-end")
            }
            ProgressView(value: Double(index), total: Double(max(1, queue.count))).tint(tint(mode))
            HStack(alignment: .firstTextBaseline) {
                Text(card.lessonTitle).font(.headline)
                Text(card.courseTitle).font(.caption).foregroundStyle(CrabrixTheme.muted)
            }
            .id(card.id)
            .transition(.opacity)
        }
        .animation(.snappy(duration: 0.28), value: index)
        .animation(.snappy(duration: 0.28), value: queue.count)
    }

    private var stackDepth: Int { min(2, max(0, queue.count - index - 1)) }
    private var peek: CGFloat { 10 * CGFloat(stackDepth) }

    /// The next cards peek out below the current one and rise into its place
    /// as it is dragged or graded away.
    private func stackBehind(mode: FlashcardMode) -> some View {
        let pull = min(1, abs(dragX) / 160 + (isLeaving ? 1 : 0))
        return ZStack {
            ForEach((0..<stackDepth).reversed(), id: \.self) { depth in
                let level = max(0, CGFloat(depth + 1) - pull)
                RoundedRectangle(cornerRadius: 24)
                    .fill(CrabrixTheme.panel)
                    .overlay(RoundedRectangle(cornerRadius: 24).stroke(tint(mode).opacity(0.4), lineWidth: 1))
                    .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
                    .padding(.horizontal, 14 * level)
                    .padding(.top, 10 * level)
                    .padding(.bottom, max(0, peek - 10 * level))
                    .opacity(1 - 0.22 * Double(level))
            }
        }
        .accessibilityHidden(true)
    }

    private func cardView(mode: FlashcardMode, card: Flashcard) -> some View {
        let direction: CGFloat = dragX >= 0 ? 1 : -1
        let strength = min(1, abs(dragX) / 110)
        return ZStack {
            face(mode: mode, card: card, back: false)
                .modifier(FlashcardFaceRotation(angle: reduceMotion ? 0 : (revealed ? 180 : 0), back: false))
                .opacity(reduceMotion && revealed ? 0 : 1)
                .accessibilityHidden(revealed)
            face(mode: mode, card: card, back: true)
                .modifier(FlashcardFaceRotation(angle: reduceMotion ? 180 : (revealed ? 180 : 0), back: true))
                .opacity(reduceMotion && !revealed ? 0 : 1)
                .accessibilityHidden(!revealed)
        }
        .overlay(alignment: direction > 0 ? .topLeading : .topTrailing) {
            if strength > 0.05 {
                Text(direction > 0 ? "EASY" : "DON’T KNOW")
                    .font(.headline.monospaced().bold())
                    .foregroundStyle(direction > 0 ? CrabrixTheme.mint : CrabrixTheme.coral)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .overlay(RoundedRectangle(cornerRadius: 8)
                        .stroke(direction > 0 ? CrabrixTheme.mint : CrabrixTheme.coral, lineWidth: 3))
                    .rotationEffect(.degrees(direction > 0 ? -12 : 12))
                    .opacity(strength)
                    .padding(26)
                    .accessibilityHidden(true)
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: revealed)
        .contentShape(Rectangle())
        .onTapGesture { flip() }
        .offset(x: dragX + fly.width, y: fly.height)
        .rotationEffect(.degrees(reduceMotion ? 0 : Double(dragX + fly.width) / 24), anchor: .bottom)
        .opacity(isLeaving && reduceMotion ? 0 : 1)
        .gesture(HorizontalSwipeGesture(changed: { translation in
            guard !isLeaving else { return }
            dragX = translation
        }, ended: { translation, velocity in
            guard !isLeaving else { return }
            if abs(translation) > 100 || (abs(velocity) > 650 && abs(translation) > 30) {
                grade(translation < 0 ? .again : .easy)
            } else {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { dragX = 0 }
            }
        }))
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: revealed ? "Show question" : "Show answer") { flip() }
        .accessibilityIdentifier("flashcard-\(revealed ? "answer" : "question")")
    }

    private func face(mode: FlashcardMode, card: Flashcard, back: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: back ? "sparkles" : "questionmark")
                    .foregroundStyle(back ? CrabrixTheme.mint : tint(mode))
                Text(back ? mode.backLabel : mode.frontLabel).font(.caption.monospaced().bold())
                Spacer()
                Image(systemName: "arrow.trianglehead.2.clockwise.rotate.90")
                    .foregroundStyle(CrabrixTheme.muted)
                    .accessibilityHidden(true)
            }
            Divider().overlay(CrabrixTheme.border)
            ViewThatFits(in: .vertical) {
                faceContent(card, back: back)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                ScrollView { faceContent(card, back: back) }
                    .scrollBounceBehavior(.basedOnSize)
            }
            HStack(spacing: 6) {
                Image(systemName: "hand.tap")
                Text(back ? "Tap to see the question" : "Tap to flip")
                if back, let lastGrade, lastGrade == .again {
                    Text("· it comes back later").foregroundStyle(CrabrixTheme.coral)
                }
            }
            .font(.caption).foregroundStyle(CrabrixTheme.muted)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
        }
        .padding(22).frame(maxWidth: .infinity, maxHeight: .infinity)
        .crabrixPanel(cornerRadius: 24)
        .overlay(RoundedRectangle(cornerRadius: 24)
            .stroke((back ? CrabrixTheme.mint : tint(mode)).opacity(0.45), lineWidth: 1.5))
    }

    private func faceContent(_ card: Flashcard, back: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if back {
                Text(LocalizedStringKey(card.answer)).font(card.answerCode == nil ? .title3 : .body)
                    .fixedSize(horizontal: false, vertical: true)
                if let code = card.answerCode { codeBlock(code, large: true) }
            } else {
                Text(LocalizedStringKey(card.prompt)).font(.title2.bold())
                    .fixedSize(horizontal: false, vertical: true)
                if let code = card.code { codeBlock(code, large: false) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Code wraps instead of scrolling sideways, so a sideways swipe always grades.
    private func codeBlock(_ code: String, large: Bool) -> some View {
        Text(code).font(large ? .footnote.monospaced() : .caption.monospaced())
            .foregroundStyle(CrabrixTheme.lessonCode)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(CrabrixTheme.background, in: CrabrixCardShape(cornerRadius: 12))
    }

    private func actions(mode: FlashcardMode) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach(FlashcardGrade.allCases, id: \.rawValue) { value in
                    Button { grade(value) } label: {
                        VStack(spacing: 6) {
                            Image(systemName: value == .again ? "arrow.counterclockwise" : (value == .hard ? "circle.lefthalf.filled" : "checkmark"))
                                .font(.title3.weight(.semibold)).foregroundStyle(gradeTint(value))
                            Text(value.title).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.8)
                                .foregroundStyle(CrabrixTheme.primary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(gradeTint(value).opacity(0.16), in: CrabrixCardShape(cornerRadius: 13))
                        .overlay(CrabrixCardShape(cornerRadius: 13).stroke(gradeTint(value).opacity(0.45), lineWidth: 1))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(FlashcardPressStyle())
                    .disabled(isLeaving)
                    .accessibilityLabel(value == .hard ? "Hard to remember" : value.title)
                    .accessibilityIdentifier("flashcards-grade-\(value.rawValue)")
                }
            }
            Text("Tap the card to flip · swipe ← don’t know · → easy")
                .font(.caption).foregroundStyle(CrabrixTheme.muted)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
        .frame(maxWidth: 680).frame(maxWidth: .infinity)
        .background(CrabrixTheme.background)
    }

    private func gradeTint(_ value: FlashcardGrade) -> Color {
        switch value {
        case .again: CrabrixTheme.coral
        case .hard: CrabrixTheme.amber
        case .easy: CrabrixTheme.mint
        }
    }

    // MARK: - Actions

    private func flip() {
        guard !isLeaving else { return }
        revealed.toggle()
        flips += 1
    }

    private func load() async {
        guard database == nil else { return }
        isLoading = true
        errorMessage = nil
        do {
            await academy.prepare()
            let repository = academy.repository
            let loaded = try await Task.detached(priority: .userInitiated) {
                let database = try FlashcardReviewDatabase(url: FlashcardReviewDatabase.defaultURL())
                return (database, try database.records(), repository.map { FlashcardDeck.cards(from: $0) } ?? [])
            }.value
            database = loaded.0
            records = loaded.1
            lessonCards = loaded.2
        } catch { errorMessage = error.localizedDescription }
        isLoading = false
    }

    /// Re-reads saved reviews and installed lessons while the deck menu shows.
    private func refresh() {
        guard let database, mode == nil, !isLoading else { return }
        let repository = academy.repository
        Task {
            guard let loaded = try? await Task.detached(priority: .userInitiated, operation: {
                (try database.records(), repository.map { FlashcardDeck.cards(from: $0) } ?? [])
            }).value, mode == nil else { return }
            records = loaded.0
            lessonCards = loaded.1
        }
    }

    private func start(_ deck: FlashcardMode) {
        let now = Date()
        var generator = SystemRandomNumberGenerator()
        let cards: [Flashcard] = switch deck {
        case .review: FlashcardReviewQueue.session(from: eligible, records: records, now: now, using: &generator)
        case .syntax, .interview: FlashcardStarterDeck.session(from: FlashcardStarterDeck.cards(for: deck),
                                                               records: records, now: now)
        }
        guard !cards.isEmpty else { return }
        reviewed = 0; remembered = 0; again = 0
        requeued = []
        resetCard()
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.38, dampingFraction: 0.84)) {
            queue = cards
            index = 0
            finishedMode = nil
            mode = deck
        }
    }

    private func grade(_ value: FlashcardGrade) {
        guard let card = current, let database, !isLeaving else { return }
        lastGrade = value
        gradeTick += 1
        reviewed += 1
        if value == .easy { remembered += 1 }
        if value == .again {
            again += 1
            // One more look in this session, after the cards in between.
            if !requeued.contains(card.id) {
                requeued.insert(card.id)
                queue.append(card)
            }
        }
        persist(card: card, grade: value, database: database, eventID: attemptID)

        let width: CGFloat = 640
        let target: CGSize = switch value {
        case .again: CGSize(width: -width, height: 40)
        case .easy: CGSize(width: width, height: 40)
        case .hard: CGSize(width: 0, height: 900)
        }
        let leave = reduceMotion ? Animation.easeOut(duration: 0.12) : .easeIn(duration: 0.2)
        withAnimation(leave) {
            isLeaving = true
            fly = CGSize(width: target.width - dragX, height: target.height)
        } completion: {
            advance()
        }
    }

    private func advance() {
        let finished = index + 1 >= queue.count
        if finished {
            onComplete()
            withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
                finishedMode = mode
                mode = nil
                queue = []
                index = 0
            }
            resetCard()
            return
        }
        // The departed card is already off screen; the next one springs in.
        resetCard()
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.34, dampingFraction: 0.8)) {
            index += 1
        }
    }

    private func endSession() {
        let ended = mode
        withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
            finishedMode = reviewed > 0 ? ended : nil
            mode = nil
            queue = []
            index = 0
            menuAppeared = reviewed > 0
        }
        if reviewed > 0 { onComplete() }
        resetCard()
    }

    private func persist(card: Flashcard, grade: FlashcardGrade, database: FlashcardReviewDatabase, eventID: String) {
        backup.beginReviewWrite()
        Task {
            defer { backup.endReviewWrite() }
            do {
                let record = try await Task.detached(priority: .utility) {
                    try database.review(card: card, grade: grade, eventID: eventID, now: Date())
                }.value
                records[card.id] = record
                NotificationCenter.default.post(name: .flashcardReviewSaved, object: nil)
            } catch { errorMessage = error.localizedDescription }
        }
    }

    private func resetCard() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            revealed = false
            dragX = 0
            fly = .zero
            isLeaving = false
        }
        attemptID = UUID().uuidString
    }
}

/// A quick press-down that makes taps feel immediate.
private struct FlashcardPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

private nonisolated struct FlashcardFaceRotation: AnimatableModifier {
    var angle: Double
    let back: Bool
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
    func body(content: Content) -> some View {
        content
            .opacity((angle < 90) != back ? 1 : 0)
            .rotation3DEffect(.degrees(angle + (back ? 180 : 0)), axis: (x: 0, y: 1, z: 0), perspective: 0.35)
    }
}
