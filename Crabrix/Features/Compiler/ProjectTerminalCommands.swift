import Foundation

/// One tap target above the terminal prompt.
struct ProjectTerminalCommand: Hashable, Identifiable, Sendable {
    let line: String
    /// The command needs more words, so the chip fills the prompt instead of running.
    var needsArgument = false

    var id: String { line }
    var title: String {
        needsArgument ? line.trimmingCharacters(in: .whitespaces) + " …" : line
    }
}

/// Terminal command suggestions found from the project's own files.
enum ProjectTerminalCommands {
    static let fallbackDatabase = "app.db"

    /// `[package.metadata.crabrix] database = "app.db"` names the project-local
    /// SQLite database that Run attaches. Invalid names are ignored here and
    /// still rejected by ProjectSQLDatabase.open.
    static func declaredDatabase(inManifest source: String?) -> String? {
        guard let source, source.contains("crabrix"),
              let document = try? TOMLParser.parse(source),
              let name = document["package"]?.tableValue?["metadata"]?.tableValue?["crabrix"]?
                .tableValue?["database"]?.stringValue,
              !name.isEmpty
        else { return nil }
        return name
    }

    /// Migration scripts directly inside a `migrations` folder, in apply order.
    static func migrations(in files: [String: String]) -> [String] {
        files.keys.filter { path in
            let components = path.split(separator: "/")
            return components.count >= 2 && components[components.count - 2] == "migrations"
                && path.lowercased().hasSuffix(".sql")
        }
        .sorted()
    }

    static func suggestions(for files: [String: String]) -> [ProjectTerminalCommand] {
        let general = ["help", "ls", "tree", "history"].map { ProjectTerminalCommand(line: $0) }
        let clear = ProjectTerminalCommand(line: "clear")
        if files.keys.contains(where: { ($0 as NSString).lastPathComponent == "package.json" }) {
            let npm = ["npm install", "npm ci", "npm run build", "npm run dev"].map { ProjectTerminalCommand(line: $0) }
            return npm + general + [clear]
        }

        var project: [ProjectTerminalCommand] = []
        let manifest = files["Cargo.toml"]
        let isCargo = manifest != nil || files.keys.contains { $0.hasSuffix(".rs") }
        let declared = declaredDatabase(inManifest: manifest)
        if isCargo {
            project += ["cargo run", "cargo test", "cargo check", "cargo fmt --check"]
                .map { ProjectTerminalCommand(line: $0) }
            project.append(ProjectTerminalCommand(line: "cargo run -- ", needsArgument: true))
        }

        let migrations = migrations(in: files)
        if !migrations.isEmpty || declared != nil {
            let database = declared ?? fallbackDatabase
            project += migrations.prefix(3).map { ProjectTerminalCommand(line: "sqlite3 \(database) .read \($0)") }
            project.append(ProjectTerminalCommand(line: "sqlite3 \(database) ", needsArgument: true))
            // Without a declaration, plain Run has no database; name it explicitly.
            if isCargo, declared == nil {
                project.append(ProjectTerminalCommand(line: "cargo run --database \(database)"))
            }
        }

        if isCargo {
            project += ["cargo build", "cargo tree", "cargo metadata"].map { ProjectTerminalCommand(line: $0) }
        }
        return project + general + [clear]
    }
}
