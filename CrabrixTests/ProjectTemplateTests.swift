import XCTest
@testable import Crabrix

@MainActor
final class ProjectTemplateTests: XCTestCase {
    private func makeProject(_ name: String, template: RustProjectTemplate) -> CompilerViewModel {
        let model = CompilerViewModel(
            userDefaults: UserDefaults(suiteName: "crabrix.tests.\(UUID().uuidString)")!
        )
        model.createProject(name: name, template: template)
        return model
    }

    /// Every file the template wrote, read back through the editor.
    private func files(of model: CompilerViewModel) -> [String: String] {
        let selected = model.selectedFile
        var files: [String: String] = [:]
        for path in model.fileNames {
            model.selectFile(path)
            files[path] = model.source
        }
        model.selectFile(selected)
        return files
    }

    private static func codeLines(_ source: String) -> [String] {
        source.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.hasPrefix("//") }
    }

    private func dependencies(_ files: [String: String]) throws -> [String: ManifestDependency] {
        let manifest = try CratePackageManifest.parse(try XCTUnwrap(files["Cargo.toml"]))
        XCTAssertEqual(manifest.edition, "2024")
        return Dictionary(uniqueKeysWithValues: manifest.registryDependencies(for: .wasm32WasiP1).map { ($0.alias, $0) })
    }

    func testTokioTemplateWritesTheQualifiedCurrentThreadProfile() throws {
        let model = makeProject("Tokio Demo", template: .tokio)
        let files = files(of: model)
        XCTAssertEqual(Set(files.keys), ["Cargo.toml", "Cargo.lock", "src/main.rs"])
        XCTAssertEqual(model.selectedFile, "src/main.rs")
        XCTAssertEqual(files["src/main.rs"], TokioProjectSamples.main)

        let tokio = try XCTUnwrap(try dependencies(files)["tokio"])
        XCTAssertEqual(tokio.requirementText, "=1.54.1")
        XCTAssertFalse(tokio.usesDefaultFeatures)
        XCTAssertEqual(Set(tokio.features), ["rt", "sync"])
        XCTAssertEqual(try dependencies(files).count, 1)

        let main = TokioProjectSamples.main
        for expected in ["Builder::new_current_thread()", "block_on(", "mpsc::channel", "watch::channel",
                         "JoinSet::new()", "inbox.recv().await", "#[cfg(test)]"] {
            XCTAssertTrue(main.contains(expected), expected)
        }
        // Comments may name what is outside the profile; code lines may not use it.
        let code = Self.codeLines(main)
        for outside in ["#[tokio::main]", "#[tokio::test]", "tokio::time", "tokio::net", "select!"] {
            XCTAssertFalse(code.contains { $0.contains(outside) }, outside)
        }

        let lock = try CargoLockfile.parseValidated(try XCTUnwrap(files["Cargo.lock"]))
        XCTAssertNotNil(lock.rootEntry(name: "tokio-demo", version: SemanticVersion(major: 0, minor: 1, patch: 0)))
        XCTAssertEqual(lock.pin(for: "tokio")?.version.description, "1.54.1")
        XCTAssertEqual(lock.pin(for: "pin-project-lite")?.version.description, "0.2.17")
    }

    func testAxumTemplatePinsTheRecordedOfflineGraph() throws {
        let model = makeProject("Axum Demo", template: .axum)
        let files = files(of: model)
        XCTAssertEqual(Set(files.keys), ["Cargo.toml", "Cargo.lock", "src/main.rs"])
        XCTAssertEqual(files["src/main.rs"], AxumProjectSamples.main)

        let dependencies = try dependencies(files)
        XCTAssertEqual(Set(dependencies.keys), ["axum", "tower", "tokio"])
        XCTAssertEqual(dependencies["axum"]?.requirementText, "=0.8.9")
        XCTAssertEqual(dependencies["tower"]?.requirementText, "=0.5.2")
        XCTAssertEqual(dependencies["tokio"]?.requirementText, "=1.54.1")
        XCTAssertTrue(dependencies.values.allSatisfy { !$0.usesDefaultFeatures })
        XCTAssertEqual(dependencies["tower"]?.features, ["util"])
        XCTAssertEqual(dependencies["tokio"]?.features, ["rt"])

        // docs/performance/2026-10-25-axum.json
        let qualified = [
            "bytes 1.12.1", "futures-core 0.3.34", "itoa 1.0.18", "http 1.5.0", "http-body 1.1.0",
            "pin-project-lite 0.2.17", "http-body-util 0.1.5", "mime 0.3.17", "sync_wrapper 1.0.2",
            "tower-layer 0.3.3", "tower-service 0.3.3", "axum-core 0.5.6", "futures-task 0.3.34",
            "slab 0.4.12", "futures-util 0.3.34", "matchit 0.8.4", "memchr 2.8.3",
            "percent-encoding 2.3.2", "serde_core 1.0.229", "tower 0.5.2", "axum 0.8.9", "tokio 1.54.1",
        ]
        let lock = try CargoLockfile.parseValidated(try XCTUnwrap(files["Cargo.lock"]))
        for package in qualified {
            let parts = package.split(separator: " ").map(String.init)
            XCTAssertEqual(lock.pin(for: parts[0])?.version.description, parts[1], package)
        }
        XCTAssertNotNil(lock.rootEntry(name: "axum-demo", version: SemanticVersion(major: 0, minor: 1, patch: 0)))

        let main = AxumProjectSamples.main
        for expected in ["with_state(", "Path(id): Path<u32>", "\"/tasks/{id}\"", "StatusCode::CONFLICT",
                         "StatusCode::NOT_FOUND", ".oneshot(request)", "new_current_thread()", "#[cfg(test)]"] {
            XCTAssertTrue(main.contains(expected), expected)
        }
        let code = Self.codeLines(main)
        for outside in ["derive(", "#[tokio::main]", "axum::serve", "TcpListener", "serde"] {
            XCTAssertFalse(code.contains { $0.contains(outside) }, outside)
        }
        XCTAssertTrue(RustProjectTemplate.axum.detail.contains("about two minutes"))
        XCTAssertTrue(RustProjectTemplate.axum.detail.contains("TCP serving is desktop-only"))
    }

    func testSQLiteTemplateDeclaresItsDatabaseAndUsesTheHostBridge() throws {
        let model = makeProject("Notes", template: .sqlite)
        let files = files(of: model)
        XCTAssertEqual(Set(files.keys), ["Cargo.toml", "README.md", "migrations/001_init.sql", "src/db.rs", "src/main.rs"])
        XCTAssertEqual(model.selectedFile, "src/main.rs")
        XCTAssertEqual(files["src/main.rs"], SQLiteProjectSamples.main)
        XCTAssertEqual(files["src/db.rs"], SQLiteProjectSamples.database)
        XCTAssertEqual(files["migrations/001_init.sql"], SQLiteProjectSamples.migration)
        XCTAssertTrue(try dependencies(files).isEmpty)
        XCTAssertEqual(ProjectTerminalCommands.declaredDatabase(inManifest: files["Cargo.toml"]), "app.db")

        XCTAssertTrue(SQLiteProjectSamples.main.contains(#"include_str!("../migrations/001_init.sql")"#))
        XCTAssertTrue(SQLiteProjectSamples.database.contains(#"wasm_import_module = "crabrix_sql""#))
        XCTAssertTrue(SQLiteProjectSamples.database.contains("crabrix_sql_query"))
        let readme = try XCTUnwrap(files["README.md"])
        for command in ["sqlite3 app.db .read migrations/001_init.sql", "cargo run -- add",
                        "cargo run --database scratch.db -- list", "[package.metadata.crabrix]"] {
            XCTAssertTrue(readme.contains(command), command)
        }
    }

    /// The template's SQL passes the real terminal database's authorizer and limits.
    func testSQLiteTemplateStatementsRunAgainstTheProjectDatabase() throws {
        let database = try ProjectSQLDatabase()
        _ = try database.execute(SQLiteProjectSamples.migration)
        _ = try database.execute(SQLiteProjectSamples.migration)
        let insert = try database.execute("INSERT INTO notes (title) VALUES (?1)", parameters: ["Buy oat milk"])
        XCTAssertEqual(insert.changes, 1)
        _ = try database.execute("UPDATE notes SET done = 1 WHERE id = ?1", parameters: [NSNumber(value: 1)])
        let rows = try database.execute(
            "SELECT id, title, done FROM notes WHERE title LIKE '%' || ?1 || '%' ORDER BY id",
            parameters: ["milk"]
        )
        XCTAssertEqual(rows.columns, ["id", "title", "done"])
        XCTAssertEqual(rows.rows, [["1", "Buy oat milk", "1"]])
        let reply = try database.json(Data(#"{"sql":"SELECT count(*) FROM notes","params":[]}"#.utf8))
        XCTAssertEqual(String(decoding: reply, as: UTF8.self), #"{"changes":1,"columns":["count(*)"],"rows":[["1"]]}"#)
    }

    func testTerminalRunNamesTheTemplateDatabase() throws {
        let projectID = UUID()
        defer { try? ProjectSQLDatabase.remove(projectID: projectID) }
        let input = try ProjectCommandLexer.runInput(
            ProjectCommandLexer.words("cargo run --database app.db -- add Buy milk"),
            files: SQLiteProjectSamples.files, directory: "", projectID: projectID
        )
        XCTAssertNotNil(input.database)
        XCTAssertEqual(input.arguments, ["add", "Buy", "milk"])
    }

    /// Writes each template to a host folder so desktop Cargo can build exactly
    /// what the app creates. Set TEST_RUNNER_CRABRIX_TEMPLATE_EXPORT_DIR.
    func testExportTemplatesForDesktopCargoWhenRequested() throws {
        guard let root = ProcessInfo.processInfo.environment["CRABRIX_TEMPLATE_EXPORT_DIR"] else {
            throw XCTSkip("Set CRABRIX_TEMPLATE_EXPORT_DIR to export template projects.")
        }
        for template in [RustProjectTemplate.tokio, .axum, .sqlite] {
            let model = makeProject("exported-\(template.rawValue)", template: template)
            let directory = URL(fileURLWithPath: root).appending(path: template.rawValue)
            try? FileManager.default.removeItem(at: directory)
            for (path, text) in files(of: model) {
                let url = directory.appending(path: path)
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try text.write(to: url, atomically: true, encoding: .utf8)
            }
        }
    }
}
