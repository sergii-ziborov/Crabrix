import Foundation
import XCTest
@testable import Crabrix

final class CourseBootstrapTests: XCTestCase {
    func testFirstLaunchDecisionPersistsBeforeNewProgressIsWritten() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

        XCTAssertEqual(CourseLaunchPolicy.resolve(defaults: defaults, supportRoot: root), .newLearner)
        defaults.set(Data("new progress".utf8), forKey: "crabrix.progress.state.v1")
        XCTAssertEqual(CourseLaunchPolicy.resolve(defaults: defaults, supportRoot: root), .newLearner)
    }

    func testLegacyProgressOrProjectsSelectFullOfflineMigration() throws {
        let progressSuite = UUID().uuidString
        let progressDefaults = try XCTUnwrap(UserDefaults(suiteName: progressSuite))
        defer { progressDefaults.removePersistentDomain(forName: progressSuite) }
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        progressDefaults.set(["basics-intro"], forKey: "crabrix.learn.completedLessonIDs")
        XCTAssertEqual(
            CourseLaunchPolicy.resolve(defaults: progressDefaults, supportRoot: root),
            .existingLearner
        )

        let projectSuite = UUID().uuidString
        let projectDefaults = try XCTUnwrap(UserDefaults(suiteName: projectSuite))
        defer { projectDefaults.removePersistentDomain(forName: projectSuite) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: root.appending(path: "project-index.json"))
        XCTAssertEqual(
            CourseLaunchPolicy.resolve(defaults: projectDefaults, supportRoot: root),
            .existingLearner
        )

        let settingsSuite = UUID().uuidString
        let settingsDefaults = try XCTUnwrap(UserDefaults(suiteName: settingsSuite))
        defer { settingsDefaults.removePersistentDomain(forName: settingsSuite) }
        settingsDefaults.set("dark", forKey: "crabrix.appearance")
        XCTAssertEqual(
            CourseLaunchPolicy.resolve(defaults: settingsDefaults,
                                       supportRoot: root.appending(path: "empty")),
            .existingLearner
        )
    }

    func testFreshInstallOffersCatalogWithoutInstallingCourses() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let bootstrap = try CourseBootstrap(
            bundle: .main, root: root, appVersion: SemanticVersion("1.1")
        )
        let installed = try await bootstrap.activateBundledBaseline(for: .newLearner)
        XCTAssertTrue(installed.courses.isEmpty)
        let activeCatalog = try bootstrap.bundledCatalog()
        XCTAssertEqual(activeCatalog.courses.count, 15, "Tokio and Axum list 1.1.0 and 1.2.0")
        for course in ["tokio", "axum"] {
            let harnessed = try XCTUnwrap(activeCatalog.courses.first { $0.courseID == course && $0.contentVersion == "1.2.0" })
            XCTAssertTrue(harnessed.requiredCapabilities.contains("cargo-harness-v1"), course)
            XCTAssertEqual(harnessed.minimumAppVersion, "1.2.3", course)
            XCTAssertEqual(CourseUpdatePlanner.latestCompatible(in: activeCatalog, appVersion: SemanticVersion("1.2.3")!)["\(course)|en"]?.contentVersion, "1.2.0")
            XCTAssertEqual(CourseUpdatePlanner.latestCompatible(in: activeCatalog, appVersion: SemanticVersion("1.2.2")!)["\(course)|en"]?.contentVersion, "1.1.0",
                           "an app without the harness keeps the 1.1.0 pack")
        }
        for course in ["tokio", "sqlite", "axum"] {
            let entry = try XCTUnwrap(activeCatalog.courses.first { $0.courseID == course }, course)
            XCTAssertEqual(entry.requiredCapabilities.sorted(),
                           ["coursepack-v1", "lesson-illustrations-v1", "workflow-terminal-v1"], course)
        }
        for bridge in ["rust-for-c-developers", "rust-for-nodejs-developers"] {
            XCTAssertTrue(try XCTUnwrap(activeCatalog.courses.first { $0.courseID == bridge })
                .requiredCapabilities.contains("bridge-lessons-v1"), bridge)
        }
        // Read straight from the file so this does not need an edit per release.
        let activeCatalogBytes = try Data(contentsOf: XCTUnwrap(
            Bundle.main.url(forResource: "ActiveCourseCatalog", withExtension: nil)
        ).appending(path: "catalog.v1.json"))
        let signedPayload = try CoursePackVerifier.signedPayload(
            activeCatalogBytes, domain: CoursePackVerifier.catalogDomain, keyring: bootstrap.keyring()
        ).0
        let signedSequence = try XCTUnwrap(
            JSONSerialization.jsonObject(with: signedPayload) as? [String: Any]
        )["sequence"] as? Int
        XCTAssertEqual(activeCatalog.sequence, signedSequence)
        // Ahead of the pinned migration archive, whichever release this is.
        let activeAlgorithms = try XCTUnwrap(activeCatalog.courses.first { $0.courseID == "algorithms" })
        XCTAssertGreaterThan(try XCTUnwrap(SemanticVersion(activeAlgorithms.contentVersion)), try XCTUnwrap(SemanticVersion("1.0.1")))
        XCTAssertEqual(
            activeCatalog.courses.first { $0.courseID == "examples" }?.requiredCapabilities,
            ["coursepack-v1", "examples-gallery-v1"]
        )
        let afterRelaunch = try await bootstrap.activateBundledBaseline(for: .newLearner)
        XCTAssertTrue(afterRelaunch.courses.isEmpty)

        let packs = try XCTUnwrap(Bundle.main.url(forResource: "MigrationCoursePacks", withExtension: nil))
        // The offline migration archive is deliberately pinned. Advancing the
        // fresh-install catalog must not substitute its remote archive here.
        let migrationCatalog = try CoursePackVerifier.catalog(
            bytes: Data(contentsOf: packs.appending(path: "catalog.v1.json")),
            keyring: bootstrap.keyring(), lastAcceptedSequence: 0
        )
        let entry = try XCTUnwrap(migrationCatalog.courses.first { $0.courseID == "basics" })
        let installer = try CourseInstaller(root: root, appVersion: XCTUnwrap(SemanticVersion("1.1")))
        _ = try await installer.install(
            descriptorBytes: Data(contentsOf: packs.appending(path: "basics.descriptor.json")),
            downloadedArchive: packs.appending(path: entry.archiveURL.lastPathComponent),
            keyring: bootstrap.keyring()
        )
        let selected = try await bootstrap.loadInstalled()
        XCTAssertEqual(selected.courses.map(\.id), ["basics"])
        let selectedAfterRelaunch = try await bootstrap.activateBundledBaseline(for: .newLearner)
        XCTAssertEqual(selectedAfterRelaunch.courses.map(\.id), ["basics"])
    }

    func testCatalogOlderThanTheBundledOneIsUpToDateAndNeverReplacesIt() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let bootstrap = try CourseBootstrap(bundle: .main, root: root, appVersion: SemanticVersion("1.1"))
        let keyring = try bootstrap.keyring()
        let bundled = try bootstrap.bundledCatalog()
        let packs = try XCTUnwrap(Bundle.main.url(forResource: "MigrationCoursePacks", withExtension: nil))
        let older = try Data(contentsOf: packs.appending(path: "catalog.v1.json"))
        let active = try Data(contentsOf: XCTUnwrap(
            Bundle.main.url(forResource: "ActiveCourseCatalog", withExtension: nil)
        ).appending(path: "catalog.v1.json"))
        let stateURL = root.appending(path: "state.json")
        let client = CourseCatalogClient(stateURL: stateURL, keyring: keyring, bundled: bundled)
        let oldCatalog = try CoursePackVerifier.catalog(bytes: older, keyring: keyring, lastAcceptedSequence: 0)
        XCTAssertLessThan(oldCatalog.sequence, bundled.sequence)

        // First launch: the server lags the app, which is up to date, not an error,
        // and the old catalog is not saved as the accepted one.
        let lagging = try await client.accept(older)
        XCTAssertEqual(lagging.sequence, bundled.sequence)
        XCTAssertFalse(FileManager.default.fileExists(atPath: stateURL.path))

        // The same catalog the app shipped with is not a rollback.
        let accepted = try await client.accept(active)
        XCTAssertEqual(accepted.sequence, bundled.sequence)
        let accepted2 = try await client.accept(active)
        XCTAssertEqual(accepted2.sequence, bundled.sequence)
        let savedAfterRefresh = try await client.current()
        XCTAssertEqual(savedAfterRefresh?.sequence, bundled.sequence)

        // A signed catalog older than one already accepted is still refused.
        let lowerFloor = CourseCatalogClient(stateURL: stateURL, keyring: keyring, bundled: oldCatalog)
        do {
            _ = try await lowerFloor.accept(older)
            XCTFail("A catalog older than the accepted one replaced it")
        } catch CoursePackError.rollback {}

        // After an app update: saved state older than the new bundle, and the server
        // still serving exactly that saved catalog. Every check used to fail here.
        let updatedRoot = root.appending(path: "updated")
        let savedOlder = updatedRoot.appending(path: "state.json")
        let beforeUpdate = CourseCatalogClient(stateURL: savedOlder, keyring: keyring, bundled: oldCatalog)
        _ = try await beforeUpdate.accept(older)
        let afterUpdate = CourseCatalogClient(stateURL: savedOlder, keyring: keyring, bundled: bundled)
        let sameBytes = try await afterUpdate.accept(older)
        XCTAssertEqual(sameBytes.sequence, bundled.sequence)
        let stillSaved = try await afterUpdate.current()
        XCTAssertEqual(stillSaved?.sequence, oldCatalog.sequence)
        XCTAssertEqual(CourseCatalogClient.newest(saved: stillSaved, bundled: bundled)?.sequence, bundled.sequence)
        // And the next catalog is accepted over that older saved state.
        let advanced = try await afterUpdate.accept(active)
        XCTAssertEqual(advanced.sequence, bundled.sequence)
        let savedAdvanced = try await afterUpdate.current()
        XCTAssertEqual(savedAdvanced?.sequence, bundled.sequence)

        XCTAssertLessThan(oldCatalog.sequence, bundled.sequence)
        XCTAssertEqual(CourseCatalogClient.newest(saved: oldCatalog, bundled: bundled)?.sequence, bundled.sequence)
        XCTAssertEqual(CourseCatalogClient.newest(saved: bundled, bundled: oldCatalog)?.sequence, bundled.sequence)
        XCTAssertEqual(CourseCatalogClient.newest(saved: nil, bundled: bundled)?.sequence, bundled.sequence)
        XCTAssertEqual(CourseCatalogClient.newest(saved: oldCatalog, bundled: nil)?.sequence, oldCatalog.sequence)
    }

    func testBundledBaselineInstallsOfflineAndRelaunchKeepsIdentity() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer {
            if FileManager.default.fileExists(atPath: root.path) {
                try? FileManager.default.removeItem(at: root)
            }
        }
        let bootstrap = try CourseBootstrap(
            bundle: .main, root: root, appVersion: SemanticVersion("1.1")
        )
        let first = try await bootstrap.activateBundledBaseline()
        let second = try await bootstrap.activateBundledBaseline()
        XCTAssertEqual(first.courses.map(\.id), second.courses.map(\.id))
        XCTAssertEqual(first.courses.flatMap(\.units).flatMap(\.lessons).count, 742)
        XCTAssertEqual(
            first.loaded.mapValues(\.archiveSHA256), second.loaded.mapValues(\.archiveSHA256)
        )
    }

    func testInstalledPracticeDecksMatchCompleteLegacyBaseline() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try await CourseBootstrap(
            bundle: .main, root: root, appVersion: SemanticVersion("1.1")
        ).activateBundledBaseline()

        XCTAssertEqual(repository.practiceQuestions(), RustQuestionBank.all)
        XCTAssertEqual(repository.recallSnippets(), CodeRecallDeck.all)
        XCTAssertEqual(
            repository.trainableTermPairs().sorted { $0.id < $1.id },
            TermTrainDeck.all.sorted { $0.id < $1.id }
        )
    }

    func testInstalledAtlasMethodMetadataMatchesLegacyBaseline() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try await CourseBootstrap(
            bundle: .main, root: root, appVersion: SemanticVersion("1.1")
        ).activateBundledBaseline()
        let methods = repository.algorithmMethods()
        let legacy = AlgorithmCourseCatalog.categories

        XCTAssertEqual(methods.count, legacy.count)
        for (method, category) in zip(methods, legacy) {
            XCTAssertEqual(method.id, category.id)
            XCTAssertEqual(method.title, category.title)
            XCTAssertEqual(method.subtitle, category.subtitle)
            XCTAssertEqual(method.systemImage, category.systemImage)
            XCTAssertEqual(method.achievementTitle, category.achievementTitle)
            XCTAssertEqual(method.patternIDs, category.patterns.map(\.id))
        }
    }

    func testProfileTotalsReflectInstalledPacksAfterAtlasRemoval() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let bootstrap = try CourseBootstrap(
            bundle: .main, root: root, appVersion: SemanticVersion("1.1")
        )
        let complete = try await bootstrap.activateBundledBaseline()
        XCTAssertEqual(complete.learningTotals(), CourseLearningTotals(
            installedLessons: 742, rustLessons: 142,
            atlasStudySteps: 400, atlasChallenges: 200
        ))

        let installer = try CourseInstaller(root: root, appVersion: SemanticVersion("1.1"))
        try await installer.uninstall(courseID: "algorithms", language: "en")
        let remaining = try await bootstrap.loadInstalled()
        XCTAssertEqual(remaining.learningTotals(), CourseLearningTotals(
            installedLessons: 142, rustLessons: 142,
            atlasStudySteps: 0, atlasChallenges: 0
        ))
    }

    @MainActor
    func testAtlasAchievementsUseInstalledMethodMetadataWithoutReaward() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try await CourseBootstrap(
            bundle: .main, root: root, appVersion: SemanticVersion("1.1")
        ).activateBundledBaseline()
        let suite = "crabrix.atlas.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = CrabrixProgressStore(defaults: defaults)
        store.configureAcademy(repository: repository)
        let methods = repository.algorithmMethods()

        XCTAssertEqual(store.atlasMethodCount, methods.count)
        XCTAssertEqual(store.atlasPatternCount, 200)
        for method in methods {
            let family = try XCTUnwrap(store.achievementFamilies.first {
                $0.id == "algorithm-\(method.id)"
            })
            XCTAssertEqual(family.title, method.achievementTitle)
            XCTAssertEqual(family.systemImage, method.systemImage)
        }

        let firstPattern = try XCTUnwrap(methods.first?.patternIDs.first)
        let challenge = try XCTUnwrap(repository.challenge(
            for: "algorithm.\(firstPattern).challenge"
        ))
        XCTAssertTrue(store.recordAlgorithmSolved(challenge: challenge))
        let earned = store.state.unlockedAchievementIDs
        store.clearCelebration()
        store.configureAcademy(repository: repository)
        XCTAssertEqual(store.state.unlockedAchievementIDs, earned)
        XCTAssertTrue(store.pendingCelebration.isEmpty)
        XCTAssertFalse(store.recordAlgorithmSolved(challenge: challenge))

        let reopened = CrabrixProgressStore(defaults: defaults)
        XCTAssertEqual(reopened.atlasMethodCount, methods.count)
        XCTAssertEqual(reopened.atlasPatternCount, 200)
        XCTAssertTrue(reopened.earnedAchievements.contains {
            $0.id == "algorithm-\(methods[0].id).0"
        })
        let installer = try CourseInstaller(root: root, appVersion: SemanticVersion("1.1"))
        try await installer.uninstall(courseID: "algorithms", language: "en")
        let withoutAtlas = try await CourseBootstrap(
            bundle: .main, root: root, appVersion: SemanticVersion("1.1")
        ).loadInstalled()
        reopened.configureAcademy(repository: withoutAtlas)
        XCTAssertEqual(reopened.atlasMethodCount, methods.count)
        XCTAssertEqual(reopened.state.unlockedAchievementIDs, earned)
        XCTAssertTrue(reopened.pendingCelebration.isEmpty)

        // A pre-CoursePack state has no metadata snapshot yet. Preserve its
        // earned id until the verified bundled Atlas supplies the definition.
        let legacySuite = "crabrix.atlas.legacy.\(UUID().uuidString)"
        let legacyDefaults = try XCTUnwrap(UserDefaults(suiteName: legacySuite))
        defer { legacyDefaults.removePersistentDomain(forName: legacySuite) }
        let earnedID = "algorithm-\(methods[0].id).0"
        var legacy = CrabrixProgressState()
        legacy.achievementCatalogVersion = CrabrixAchievementCatalog.version - 1
        legacy.unlockedAchievementIDs = [earnedID]
        legacyDefaults.set(try JSONEncoder().encode(legacy), forKey: "crabrix.progress.state.v1")
        let migrated = CrabrixProgressStore(defaults: legacyDefaults)
        XCTAssertTrue(migrated.state.unlockedAchievementIDs.contains(earnedID))
        migrated.configureAcademy(repository: repository)
        XCTAssertTrue(migrated.earnedAchievements.contains { $0.id == earnedID })
        XCTAssertTrue(migrated.pendingCelebration.isEmpty)
    }

    func testDeletingLocalMaterialDoesNotReactivateItOnRelaunch() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let bootstrap = try CourseBootstrap(
            bundle: .main, root: root, appVersion: SemanticVersion("1.1")
        )
        let first = try await bootstrap.activateBundledBaseline()
        let lessonID = try XCTUnwrap(first.course(id: "basics")?.units.first?.lessons.first?.id)
        let openSession = try XCTUnwrap(CourseSession(lessonID: lessonID, repository: first))
        let lesson = try XCTUnwrap(first.lesson(id: lessonID))
        let execution = try XCTUnwrap(CourseLessonExecution(lesson: lesson, session: openSession))
        let pinnedHint = try XCTUnwrap(execution.hint)
        let installer = try CourseInstaller(root: root, appVersion: SemanticVersion("1.1"))
        try await installer.uninstall(courseID: "basics", language: "en")

        let afterRelaunch = try await bootstrap.activateBundledBaseline()
        XCTAssertNil(afterRelaunch.course(id: "basics"))
        XCTAssertNotNil(openSession.repository.lesson(id: lessonID))
        XCTAssertEqual(execution.hint, pinnedHint)
        XCTAssertEqual(execution.sessionToken, openSession.token)
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: root.appending(path: "basics/en/1.0.1/course.json").path
        ))
        XCTAssertEqual(afterRelaunch.courses.count, first.courses.count - 1)
    }

    func testAttemptEvidenceDecodesOldRecordsWithoutInventingCourseVersion() throws {
        let evidence = LessonAttemptEvidence(
            lessonID: "borrowing", projectRevision: "source-hash",
            validatorVersion: LessonAttemptEvidence.validatorVersion,
            compilerVersion: "legacy-rustc", result: .passed,
            diagnosticCodes: [], stdoutHash: nil, completedAt: Date(timeIntervalSince1970: 0)
        )
        let encoded = try JSONEncoder().encode(evidence)
        var legacyObject = try XCTUnwrap(
            JSONSerialization.jsonObject(with: encoded) as? [String: Any]
        )
        legacyObject.removeValue(forKey: "identity")
        let legacyBytes = try JSONSerialization.data(withJSONObject: legacyObject)
        let restored = try JSONDecoder().decode(LessonAttemptEvidence.self, from: legacyBytes)

        XCTAssertEqual(restored.lessonID, "borrowing")
        XCTAssertEqual(restored.projectRevision, "source-hash")
        XCTAssertNil(restored.identity)

        let identity = LessonAttemptIdentity(
            courseID: "ownership", language: "en", contentVersion: "1.0.1",
            lessonID: "borrowing", exerciseID: "borrowing",
            validatorVersion: LessonAttemptEvidence.validatorVersion,
            toolchainID: "artifacts-test-7", projectID: UUID(),
            projectRevision: "source-hash"
        )
        let modern = LessonAttemptEvidence(
            lessonID: evidence.lessonID, projectRevision: evidence.projectRevision,
            validatorVersion: evidence.validatorVersion,
            compilerVersion: evidence.compilerVersion, result: evidence.result,
            diagnosticCodes: evidence.diagnosticCodes, stdoutHash: evidence.stdoutHash,
            completedAt: evidence.completedAt, identity: identity
        )
        XCTAssertEqual(try JSONDecoder().decode(
            LessonAttemptEvidence.self, from: JSONEncoder().encode(modern)
        ), modern)
    }
}
