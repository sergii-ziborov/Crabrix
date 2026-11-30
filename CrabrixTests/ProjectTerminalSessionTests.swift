import XCTest
@testable import Crabrix

@MainActor
final class ProjectTerminalSessionTests: XCTestCase {
    func testUnitTestAndFormatCommandsPreserveCaseAndRejectUnsupportedOptions() {
        let terminal = ProjectTerminalSession()
        let project = CrabrixProject(name: "tools", files: ["src/main.rs":"fn main(){}", "web/Foo.rs":"fn foo(){}"], entryFile: "src/main.rs", provenance: nil)
        var tests: [RustUnitTestRequest] = []
        var formats: [RustFormatRequest] = []
        func send(_ command: String, busy: Bool = false) {
            terminal.command = command
            terminal.submit(project: project, isBusy: busy, onCheck: {}, onRun: {}, onTest: { tests.append($0) }, onFormat: { formats.append($0) })
        }
        send("cargo test MyCase --bin MyApp -- --list")
        send("cargo test --lib lower")
        send("cargo fmt --check")
        send("cargo fmt")
        send("rustfmt web/Foo.rs")
        XCTAssertEqual(tests, [.init(target: .binary("MyApp"), filter: "MyCase", listOnly: true), .init(target: .library, filter: "lower")])
        XCTAssertEqual(formats, [.init(scope: .project, checkOnly: true), .init(scope: .project), .init(scope: .file("web/Foo.rs"))])
        for command in ["cargo test --all", "cargo test -- --ignored", "cargo test --lib --bin app", "cargo test --bin", "cargo fmt --all", "rustfmt ../outside.rs", "cargo test one two"] {
            send(command)
            XCTAssertEqual(terminal.lines.last?.kind, .error, command)
        }
        send("cargo test", busy: true); send("cargo fmt", busy: true)
        XCTAssertEqual(tests.count, 2); XCTAssertEqual(formats.count, 3)
    }

    func testCargoBuildUsesItsOwnOperationAndNeverFallsBackToRun() {
        let terminal = ProjectTerminalSession()
        let project = CrabrixProject(name: "build", files: ["main.rs": "fn main(){}"], entryFile: "main.rs", provenance: nil)
        var builds = 0
        terminal.command = "cargo build"
        terminal.submit(project: project, isBusy: false, onCheck: { XCTFail("Not Check") }, onRun: { XCTFail("Must not run main") }, onBuild: { builds += 1 })
        XCTAssertEqual(builds, 1)
        terminal.command = "cargo build --release"
        terminal.submit(project: project, isBusy: false, onCheck: {}, onRun: { XCTFail("Must not run") }, onBuild: { builds += 1 })
        XCTAssertEqual(builds, 1)
        XCTAssertEqual(terminal.lines.last?.kind, .error)
    }

    func testNpmPreviewAliasesAndPrefixTargetOnlyTheRequestedBrowserApp() {
        let terminal = ProjectTerminalSession()
        let project = CrabrixProject(name: "browser", files: [
            "package.json": "{}", "index.html": "",
            "web/package.json": "{\"scripts\":{\"preview\":\"vite preview\"}}", "web/index.html": "",
        ], entryFile: "index.html", provenance: nil)
        var received: [String] = []
        for command in ["npm --prefix web i", "npm run preview --prefix=web", "npm --prefix web run-script build", "npm run preview"] {
            terminal.command = command
            terminal.submit(project: project, isBusy: false, onCheck: { XCTFail("Rust check") }, onRun: { XCTFail("Rust run") }, onBrowserCommand: {
                switch $0 {
                case let .install(frozen, directory): received.append("install:\(frozen):\(directory)")
                case let .build(run, directory): received.append("build:\(run):\(directory)")
                case let .check(directory): received.append("check:\(directory)")
                }
            })
        }
        XCTAssertEqual(received, ["install:false:web", "build:true:web", "build:false:web", "build:true:"])
        terminal.command = "pwd"
        terminal.submit(project: project, isBusy: false, onCheck: {}, onRun: {})
        XCTAssertEqual(terminal.lines.last?.text, "/workspace/browser")
    }

    func testNpmRejectsEscapingOrMissingPrefixAndHostCommands() {
        let terminal = ProjectTerminalSession()
        let project = CrabrixProject(name: "browser", files: [
            "package.json": "{\"scripts\":{\"dev\":\"node server.js\"}}", "index.html": "",
        ], entryFile: "index.html", provenance: nil)
        for command in ["npm --prefix ../outside install", "npm --prefix missing run build", "npm --prefix", "npm --prefix= run build", "npm --prefix . --prefix . install", "npm run dev", "npm run build -- --watch", "npm install react"] {
            terminal.command = command
            terminal.submit(project: project, isBusy: false, onCheck: {}, onRun: {}, onBrowserCommand: { _ in XCTFail("Unsupported command dispatched: \(command)") })
            XCTAssertEqual(terminal.lines.last?.kind, .error, command)
        }
    }

    func testNpmCommandsRouteThroughBrowserToolsAndRespectWorkingDirectory() {
        let terminal = ProjectTerminalSession()
        let project = CrabrixProject(name: "browser", files: ["web/package.json": "{\"scripts\":{\"dev\":\"vite\"}}", "web/index.html": ""], entryFile: "web/index.html", provenance: nil)
        var received: [String] = []
        terminal.command = "cd web"
        terminal.submit(project: project, isBusy: false, onCheck: {}, onRun: {})
        for command in ["npm install", "npm ci", "npm run dev", "npm start", "npm run build", "npm run check", "npm run typecheck"] {
            terminal.command = command
            terminal.submit(project: project, isBusy: false, onCheck: { XCTFail("Rust check") }, onRun: { XCTFail("Rust run") }, onBrowserCommand: {
                switch $0 {
                case let .install(frozen, directory): received.append("install:\(frozen):\(directory)")
                case let .build(run, directory): received.append("build:\(run):\(directory)")
                case let .check(directory): received.append("check:\(directory)")
                }
            })
        }
        XCTAssertEqual(received, ["install:false:web", "install:true:web", "build:true:web", "build:true:web", "build:false:web", "check:web", "check:web"])
        terminal.command = "npm install"
        terminal.submit(project: project, isBusy: true, onCheck: {}, onRun: {}, onBrowserCommand: { _ in XCTFail("Busy") })
        XCTAssertTrue(terminal.lines.last?.text.contains("Wait") == true)
    }

    func testTerminalCommandsUseCurrentProjectSnapshot() {
        let terminal = ProjectTerminalSession()
        let project = CrabrixProject(
            name: "terminal-lab",
            files: [
                "Cargo.toml": "[package]\nname = \"terminal-lab\"\n[dependencies]\nserde = \"1\"",
                "src/main.rs": "fn main() {}",
            ],
            entryFile: "src/main.rs",
            provenance: nil
        )

        terminal.attach(to: project)
        terminal.command = "cat src/main.rs"
        terminal.submit(project: project, isBusy: false, onCheck: {}, onRun: {})
        terminal.command = "cargo tree"
        terminal.submit(project: project, isBusy: false, onCheck: {}, onRun: {})

        let transcript = terminal.lines.map(\.text).joined(separator: "\n")
        XCTAssertTrue(transcript.contains("fn main() {}"))
        XCTAssertTrue(transcript.contains("serde 1"))
    }

    func testTerminalKeepsIndependentProjectBuffers() {
        let terminal = ProjectTerminalSession()
        let first = project(named: "first")
        let second = project(named: "second")

        terminal.attach(to: first)
        terminal.command = "pwd"
        terminal.submit(project: first, isBusy: false, onCheck: {}, onRun: {})
        terminal.attach(to: second)
        XCTAssertFalse(terminal.lines.map(\.text).joined().contains("/workspace/first"))
        terminal.attach(to: first)
        XCTAssertTrue(terminal.lines.map(\.text).joined().contains("/workspace/first"))
    }

    func testSameNamedProjectsKeepIndependentTerminalState() {
        let terminal = ProjectTerminalSession()
        let first = project(named: "demo")
        let second = project(named: "demo")

        terminal.attach(to: first)
        terminal.command = "echo first"
        terminal.submit(project: first, isBusy: false, onCheck: {}, onRun: {})
        terminal.attach(to: second)

        XCTAssertEqual(terminal.projectID, second.id)
        XCTAssertFalse(terminal.lines.map(\.text).joined().contains("first"))

        terminal.command = "echo second"
        terminal.submit(project: second, isBusy: false, onCheck: {}, onRun: {})
        terminal.attach(to: first)

        let restored = terminal.lines.map(\.text).joined(separator: "\n")
        XCTAssertTrue(restored.contains("first"))
        XCTAssertFalse(restored.contains("second"))
    }

    func testCargoRunInvokesBuildCallback() {
        let terminal = ProjectTerminalSession()
        let project = project(named: "runner")
        var didRun = false

        terminal.command = "cargo run"
        terminal.submit(
            project: project,
            isBusy: false,
            onCheck: {},
            onRun: { didRun = true }
        )

        XCTAssertTrue(didRun)
    }

    func testCommandHistoryRestoresDraftAndStaysWithProject() {
        let terminal = ProjectTerminalSession()
        let first = project(named: "first")
        let second = project(named: "second")

        submit("pwd", to: terminal, project: first)
        submit("cargo metadata", to: terminal, project: first)
        terminal.command = "unfinished"
        terminal.recallPrevious()
        XCTAssertEqual(terminal.command, "cargo metadata")
        terminal.recallPrevious()
        XCTAssertEqual(terminal.command, "pwd")
        terminal.recallNext()
        XCTAssertEqual(terminal.command, "cargo metadata")
        terminal.recallNext()
        XCTAssertEqual(terminal.command, "unfinished")

        terminal.attach(to: second)
        XCTAssertFalse(terminal.canRecallPrevious)
        terminal.attach(to: first)
        XCTAssertTrue(terminal.canRecallPrevious)
        XCTAssertTrue(terminal.lines.map(\.text).joined().contains("Package: first"))
    }

    func testLinuxStyleListingAndNavigation() {
        let terminal = ProjectTerminalSession()
        let project = CrabrixProject(
            name: "shell-lab",
            files: [
                "Cargo.toml": "[package]",
                "src/main.rs": "fn main() {\n    println!(\"hello\");\n}",
            ],
            entryFile: "src/main.rs",
            provenance: nil
        )

        submit("ls -la", to: terminal, project: project)
        submit("cd src", to: terminal, project: project)
        submit("pwd", to: terminal, project: project)
        submit("head -n 1 main.rs", to: terminal, project: project)

        let transcript = terminal.lines.map(\.text).joined(separator: "\n")
        XCTAssertTrue(transcript.contains("drwxr-xr-x"))
        XCTAssertTrue(transcript.contains("src/"))
        XCTAssertTrue(transcript.contains("/workspace/shell-lab/src"))
        XCTAssertTrue(transcript.contains("fn main() {"))
    }

    func testSearchCommandsInspectProjectFiles() {
        let terminal = ProjectTerminalSession()
        let project = CrabrixProject(
            name: "search-lab",
            files: [
                "src/main.rs": "fn main() {\n    println!(\"crab\");\n}",
                "src/lib.rs": "pub fn crab() {}",
            ],
            entryFile: "src/main.rs",
            provenance: nil
        )

        submit("grep -inr CRAB src", to: terminal, project: project)
        submit("find . -name '*.rs'", to: terminal, project: project)
        submit("wc -l src/main.rs", to: terminal, project: project)

        let transcript = terminal.lines.map(\.text).joined(separator: "\n")
        XCTAssertTrue(transcript.contains("src/main.rs:2"))
        XCTAssertTrue(transcript.contains("./src/lib.rs"))
        XCTAssertTrue(transcript.contains("3  src/main.rs"))
    }

    func testMutationCommandsReplaceProjectSnapshot() {
        let terminal = ProjectTerminalSession()
        var files = ["main.rs": "fn main() {}"]
        let projectID = UUID()

        func project() -> CrabrixProject {
            CrabrixProject(
                id: projectID,
                name: "edit-lab",
                files: files,
                entryFile: "main.rs",
                provenance: nil
            )
        }

        let replace: ([String: String], String?) -> Bool = { replacement, _ in
            files = replacement
            return true
        }
        submit("mkdir notes", to: terminal, project: project(), onReplaceFiles: replace)
        submit("echo 'ownership notes' > notes/lesson.txt", to: terminal, project: project(), onReplaceFiles: replace)
        XCTAssertEqual(files["notes/lesson.txt"], "ownership notes\n")

        submit("cp notes/lesson.txt notes/copy.txt", to: terminal, project: project(), onReplaceFiles: replace)
        XCTAssertEqual(files["notes/copy.txt"], "ownership notes\n")

        submit("rm -r notes", to: terminal, project: project(), onReplaceFiles: replace)
        XCTAssertFalse(files.keys.contains(where: { $0.hasPrefix("notes/") }))
    }

    private func submit(
        _ command: String,
        to terminal: ProjectTerminalSession,
        project: CrabrixProject,
        onReplaceFiles: (([String: String], String?) -> Bool)? = nil
    ) {
        terminal.command = command
        terminal.submit(
            project: project,
            isBusy: false,
            onCheck: {},
            onRun: {},
            onReplaceFiles: onReplaceFiles
        )
    }

    private func project(named name: String) -> CrabrixProject {
        CrabrixProject(
            name: name,
            files: ["main.rs": "fn main() {}"],
            entryFile: "main.rs",
            provenance: nil
        )
    }

    func testSQLiteChipCommandsMigrateAndQueryTheProjectDatabase() async throws {
        let terminal = ProjectTerminalSession()
        let project = CrabrixProject(name: "notes", files: SQLiteProjectSamples.files, entryFile: "src/main.rs", provenance: nil)
        defer { try? ProjectSQLDatabase.remove(projectID: project.id) }
        func send(_ command: String, until text: String) async {
            terminal.command = command
            terminal.submit(project: project, isBusy: false, onCheck: {}, onRun: {})
            for _ in 0..<100 where !terminal.lines.contains(where: { $0.text.contains(text) }) {
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
        await send("sqlite3 app.db .read migrations/001_init.sql", until: "row(s) changed")
        // Run keeps its own connection to the same file while the terminal queries it.
        let run = try ProjectSQLDatabase.open(projectID: project.id, name: "app.db")
        _ = try run.json(Data(#"{"sql":"INSERT INTO notes (title) VALUES (?1)","params":["chip"]}"#.utf8))
        await send("sqlite3 app.db \"SELECT 'notes=' || count(*) FROM notes\"", until: "notes=1")
        XCTAssertTrue(terminal.lines.contains { $0.text.contains("notes=1") }, terminal.lines.map(\.text).joined(separator: "\n"))
        XCTAssertFalse(terminal.lines.contains { $0.kind == .error }, terminal.lines.map(\.text).joined(separator: "\n"))
    }

    func testCommandChipsFollowTheProjectFiles() {
        let cargo = ProjectTerminalCommands.suggestions(for: ["Cargo.toml": "[package]\nname = \"a\"", "src/main.rs": "fn main(){}"])
        XCTAssertEqual(Array(cargo.prefix(5)).map(\.line), ["cargo run", "cargo test", "cargo check", "cargo fmt --check", "cargo run -- "])
        XCTAssertEqual(cargo.filter(\.needsArgument).map(\.line), ["cargo run -- "])
        XCTAssertFalse(cargo.contains { $0.line.hasPrefix("sqlite3") })
        XCTAssertEqual(cargo.last?.line, "clear")

        let npm = ProjectTerminalCommands.suggestions(for: ["web/package.json": "{}", "src/main.rs": "fn main(){}"])
        XCTAssertTrue(npm.contains { $0.line == "npm run build" })
        XCTAssertFalse(npm.contains { $0.line.hasPrefix("cargo") })

        let page = ProjectTerminalCommands.suggestions(for: ["index.html": "<p>hi</p>"])
        XCTAssertFalse(page.contains { $0.line.hasPrefix("cargo") || $0.line.hasPrefix("sqlite3") })
    }

    func testCommandChipsOfferMigrationsAndTheDatabaseRunAttaches() {
        var files = SQLiteProjectSamples.files
        files["Cargo.toml"] = "[package]\nname = \"notes\"\n\n" + SQLiteProjectSamples.manifestMetadata + "\n\n[dependencies]\n"
        let declared = ProjectTerminalCommands.suggestions(for: files)
        XCTAssertTrue(declared.contains(ProjectTerminalCommand(line: "sqlite3 app.db .read migrations/001_init.sql")))
        XCTAssertTrue(declared.contains(ProjectTerminalCommand(line: "sqlite3 app.db ", needsArgument: true)))
        // Run already attaches the declared database.
        XCTAssertFalse(declared.contains { $0.line.contains("--database") })

        let undeclared = ProjectTerminalCommands.suggestions(for: [
            "src/main.rs": "fn main(){}", "migrations/002_seed.sql": "", "migrations/001_init.sql": "",
            "docs/migrations.sql": "", "db/migrations/old/003.sql": "",
        ])
        XCTAssertEqual(undeclared.filter { $0.line.contains(".read") }.map(\.line), [
            "sqlite3 app.db .read migrations/001_init.sql", "sqlite3 app.db .read migrations/002_seed.sql",
        ])
        XCTAssertTrue(undeclared.contains { $0.line == "cargo run --database app.db" && !$0.needsArgument })
        XCTAssertEqual(ProjectTerminalCommand(line: "sqlite3 app.db ", needsArgument: true).title, "sqlite3 app.db …")
    }

    func testManifestDeclaresTheRunDatabase() {
        XCTAssertEqual(ProjectTerminalCommands.declaredDatabase(inManifest: "[package]\nname = \"a\"\n\n[package.metadata.crabrix]\ndatabase = \"tasks.db\"\n"), "tasks.db")
        XCTAssertNil(ProjectTerminalCommands.declaredDatabase(inManifest: "[package]\nname = \"a\"\n[package.metadata.other]\ndatabase = \"x.db\"\n"))
        XCTAssertNil(ProjectTerminalCommands.declaredDatabase(inManifest: "[package.metadata.crabrix]\ndatabase = \"\"\n"))
        XCTAssertNil(ProjectTerminalCommands.declaredDatabase(inManifest: "not toml = = crabrix"))
        XCTAssertNil(ProjectTerminalCommands.declaredDatabase(inManifest: nil))
    }
}

final class ProjectTerminalCargoTreeTests: XCTestCase {
    private func project(manifest: String) -> CrabrixProject {
        CrabrixProject(
            name: "tree-demo",
            files: ["Cargo.toml": manifest, "src/main.rs": "fn main() {}"],
            entryFile: "src/main.rs",
            provenance: nil
        )
    }

    func testFallsBackToDeclaredDependenciesBeforeResolution() {
        let rendered = ProjectTerminalSession.renderTree(
            project: project(manifest: """
            [package]
            name = "tree-demo"
            version = "0.4.0"

            [dependencies]
            smallvec = "1"
            """),
            workspace: .empty
        )

        XCTAssertTrue(rendered.hasPrefix("tree-demo v0.4.0"))
        XCTAssertTrue(rendered.contains("smallvec 1 (unresolved)"))
        XCTAssertTrue(rendered.contains("cargo fetch"))
    }

    func testReportsNoDependenciesForAPlainProject() {
        let rendered = ProjectTerminalSession.renderTree(
            project: project(manifest: "[package]\nname = \"tree-demo\"\nversion = \"0.1.0\""),
            workspace: .empty
        )
        XCTAssertTrue(rendered.contains("no dependencies"))
    }

    func testRendersTheResolvedGraphWithCompatibilityMarkers() {
        let direct = CratePackageStatus(
            package: PackageID(name: "smallvec", version: SemanticVersion("1.15.2")!),
            checksum: String(repeating: "a", count: 64),
            features: ["default"],
            compatibility: .verified,
            isDownloaded: true,
            isLocallyPatched: false,
            isDirect: true
        )
        let transitive = CratePackageStatus(
            package: PackageID(name: "cfg-if", version: SemanticVersion("1.0.4")!),
            checksum: String(repeating: "b", count: 64),
            features: [],
            compatibility: .review("runs build.rs, which Crabrix does not execute"),
            isDownloaded: true,
            isLocallyPatched: false,
            isDirect: false
        )
        let workspace = CargoWorkspaceSnapshot(
            packages: [direct, transitive],
            plan: .empty,
            warnings: [],
            lockfile: nil,
            isOfflineReady: true,
            isOfflinePinned: true,
            unresolvedDependencies: []
        )

        let rendered = ProjectTerminalSession.renderTree(
            project: project(manifest: "[package]\nname = \"tree-demo\"\nversion = \"0.1.0\""),
            workspace: workspace
        )

        XCTAssertTrue(rendered.contains("├── smallvec v1.15.2 [link-verified]"))
        XCTAssertTrue(rendered.contains("└── cfg-if v1.0.4 [review] (transitive)"))
        XCTAssertTrue(rendered.contains("offline pinned"))
    }
}
