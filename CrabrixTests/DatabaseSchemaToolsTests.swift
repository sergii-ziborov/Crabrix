import Foundation
import XCTest
@testable import Crabrix

/// 1.2.3 database browser: opening on iPhone, the table designer, schema edits,
/// relations and the diagram graph, query plans, CSV import and SQL highlighting.
final class DatabaseSchemaToolsTests: XCTestCase {
    private var base: URL!
    private let projectID = UUID()

    override func setUpWithError() throws {
        base = FileManager.default.temporaryDirectory.appending(path: "dbtools-" + UUID().uuidString)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: base)
    }

    private func database(_ name: String = "app.db") throws -> URL {
        try ProjectDatabaseDirectory.create(projectID: projectID, name: name, base: base).url
    }

    // MARK: Opening

    /// On iPhone the container is under /var, a link to /private/var, and
    /// SQLITE_OPEN_NOFOLLOW refused every database ("unable to open database file").
    func testOpensADatabaseWhoseFolderPathRunsThroughASymbolicLink() throws {
        let real = try database().deletingLastPathComponent()
        let link = base.appending(path: "linked")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        let viaLink = link.appending(path: "app.db")
        XCTAssertNoThrow(try SQLiteBrowserConnection.with(viaLink) { try $0.tables() })
        XCTAssertFalse(SQLiteBrowserConnection.openablePath(viaLink).contains("/linked/"))
    }

    func testStillRefusesADatabaseFileThatIsItselfALink() throws {
        let real = try database()
        let link = real.deletingLastPathComponent().appending(path: "alias.db")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        XCTAssertThrowsError(try SQLiteBrowserConnection.with(link) { try $0.tables() })
    }

    // MARK: Table designer

    func testDesignerCreatesTablesWithKeysConstraintsAndForeignKeys() throws {
        let url = try database()
        var users = SQLiteTableDefinition(name: "users")
        users.columns.append(SQLiteColumnDefinition(name: "email", type: "TEXT", notNull: true, unique: true))
        var posts = SQLiteTableDefinition(name: "posts", columns: [
            SQLiteColumnDefinition(name: "id", type: "INTEGER", primaryKey: true, autoIncrement: true),
            SQLiteColumnDefinition(name: "title", type: "TEXT", notNull: true, defaultValue: "untitled", check: "length(title) > 0"),
            SQLiteColumnDefinition(name: "user_id", type: "INTEGER", notNull: true,
                                   referencesTable: "users", referencesColumn: "id", onDelete: "CASCADE"),
        ])
        posts.strict = true
        XCTAssertTrue(posts.sql.contains("\"title\" TEXT NOT NULL DEFAULT 'untitled' CHECK (length(title) > 0)"), posts.sql)
        XCTAssertTrue(posts.sql.contains("REFERENCES \"users\"(\"id\") ON DELETE CASCADE"), posts.sql)
        XCTAssertTrue(posts.sql.hasSuffix(") STRICT;"))
        try SQLiteBrowserConnection.with(url) { db in
            try db.createTable(users)
            try db.createTable(posts)
            _ = try db.run("insert into users(name, email) values ('Ann', 'a@x'); insert into posts(user_id) values (1);")
            XCTAssertEqual(try db.run("select title from posts").rows, [[.text("untitled")]])
            XCTAssertThrowsError(try db.run("insert into posts(user_id) values (99)"), "foreign keys are enforced")
            XCTAssertThrowsError(try db.run("insert into users(name, email) values ('B', 'a@x')"), "UNIQUE")
            _ = try db.run("delete from users")
            XCTAssertEqual(try db.run("select count(*) from posts").rows, [[.integer(0)]], "ON DELETE CASCADE")
            let keys = try db.foreignKeys(of: "posts")
            XCTAssertEqual(keys.map(\.target), ["users"])
            XCTAssertEqual(keys.first?.columns, ["user_id"])
            XCTAssertEqual(keys.first?.onDelete, "CASCADE")
        }
    }

    func testDesignerReportsProblemsBeforeRunningSQL() {
        XCTAssertEqual(SQLiteTableDefinition(name: "").problems.first, "Name the table.")
        var duplicate = SQLiteTableDefinition(name: "t")
        duplicate.columns.append(SQLiteColumnDefinition(name: "ID", type: "TEXT"))
        XCTAssertTrue(duplicate.problems.contains("Column names must be different."))
        var strict = SQLiteTableDefinition(name: "t")
        strict.strict = true
        strict.columns.append(SQLiteColumnDefinition(name: "n", type: "NUMERIC"))
        XCTAssertFalse(strict.problems.isEmpty)
        var composite = SQLiteTableDefinition(name: "pairs", columns: [
            SQLiteColumnDefinition(name: "a", type: "TEXT", primaryKey: true),
            SQLiteColumnDefinition(name: "b", type: "TEXT", primaryKey: true),
        ])
        XCTAssertTrue(composite.sql.contains("PRIMARY KEY (\"a\", \"b\")"), composite.sql)
        composite.name = "pairs"
        XCTAssertEqual(SQLiteColumnDefinition.defaultExpression("open"), "'open'")
        XCTAssertEqual(SQLiteColumnDefinition.defaultExpression("0"), "0")
        XCTAssertEqual(SQLiteColumnDefinition.defaultExpression("current_timestamp"), "CURRENT_TIMESTAMP")
        XCTAssertEqual(SQLiteColumnDefinition.defaultExpression("it's"), "'it''s'")
    }

    func testDesignerKeepsExplicitNotNullOnTextPrimaryKey() throws {
        let url = try database()
        let definition = SQLiteTableDefinition(name: "people", columns: [
            SQLiteColumnDefinition(name: "slug", type: "TEXT", primaryKey: true, notNull: true)
        ])
        try SQLiteBrowserConnection.with(url) { db in
            try db.createTable(definition)
            XCTAssertEqual(try db.run("SELECT \"notnull\" FROM pragma_table_info('people')").rows, [[.integer(1)]])
            XCTAssertThrowsError(try db.run("INSERT INTO people VALUES (NULL)"))
            _ = try db.run("INSERT INTO people VALUES ('ann')")
        }
    }

    // MARK: Schema changes

    func testRenamesAddsAndDropsColumnsTablesAndIndexes() throws {
        let url = try database()
        try SQLiteBrowserConnection.with(url) { db in
            _ = try db.run("create table tasks(id integer primary key, title text); insert into tasks(title) values ('a');")
            try db.addColumn(SQLiteColumnDefinition(name: "done", type: "INTEGER", notNull: true, defaultValue: "0"), to: "tasks")
            XCTAssertThrowsError(try db.addColumn(SQLiteColumnDefinition(name: "k", type: "TEXT", unique: true), to: "tasks"))
            try db.renameColumn("title", in: "tasks", to: "name")
            XCTAssertEqual(
                SQLiteBrowserConnection.createIndexSQL(on: "tasks", columns: ["done", "name"], unique: false),
                "CREATE INDEX \"idx_tasks_done_name\" ON \"tasks\" (\"done\", \"name\");"
            )
            try db.createIndex(on: "tasks", columns: ["done", "name"], unique: false)
            XCTAssertEqual(try db.indexes(of: "tasks").map(\.columns), [["done", "name"]])
            try db.dropIndex("idx_tasks_done_name")
            try db.dropColumn("done", from: "tasks")
            XCTAssertEqual(try db.columns(of: "tasks").map(\.name), ["id", "name"])
            try db.renameTable("tasks", to: "todo")
            XCTAssertEqual(try db.run("select name from todo").rows, [[.text("a")]])
            XCTAssertEqual(try db.emptyTable("todo"), 1)
            try db.dropTable(try XCTUnwrap(db.tables().first))
            XCTAssertEqual(try db.tables(), [])
        }
    }

    // MARK: Relations and the diagram

    func testGraphPutsReferencedTablesInEarlierColumnsAndListsIncomingKeys() throws {
        let url = try database()
        try SQLiteBrowserConnection.with(url) { db in
            _ = try db.run("""
                create table users(id integer primary key, name text);
                create table posts(id integer primary key, user_id integer references users(id));
                create table comments(id integer primary key, post_id integer references posts(id),
                                      author_id integer references users(id), parent_id integer references comments(id));
                create view recent as select * from posts;
                """)
            let graph = try db.schemaGraph()
            XCTAssertEqual(graph.levels.map { $0.map(\.table.name).sorted() }, [["recent", "users"], ["posts"], ["comments"]])
            XCTAssertEqual(graph.references(to: "users").map(\.table).sorted(), ["comments", "posts"])
            XCTAssertEqual(graph.foreignKeys.count, 4, "a self-reference is kept")
            let snapshot = try db.snapshot(selecting: "users")
            XCTAssertEqual(snapshot.references.map(\.table).sorted(), ["comments", "posts"])
            XCTAssertTrue(snapshot.foreignKeys.isEmpty)
            let placement = DatabaseDiagramView.placement(for: graph)
            XCTAssertEqual(placement.frames.count, 4)
            XCTAssertLessThan(try XCTUnwrap(placement.frames["users"]).minX, try XCTUnwrap(placement.frames["comments"]).minX)
        }
    }

    // MARK: Query plan

    func testExplainShowsAScanUntilAnIndexTurnsItIntoASearch() throws {
        let url = try database()
        try SQLiteBrowserConnection.with(url) { db in
            _ = try db.run("create table tasks(id integer primary key, owner text, done integer);")
            let before = try db.queryPlan("select * from tasks where owner = 'ann';")
            XCTAssertEqual(before.flatMap { $0.flattened.map(\.step.kind) }, [.scan])
            try db.createIndex(on: "tasks", columns: ["owner"], unique: false)
            let after = try db.queryPlan("select * from tasks where owner = 'ann' order by done")
            let kinds = after.flatMap { $0.flattened.map(\.step.kind) }
            XCTAssertTrue(kinds.contains(.search), "\(after)")
            XCTAssertTrue(kinds.contains(.temporary), "ORDER BY on a column outside the index sorts")
            XCTAssertEqual(try db.queryPlan("select * from tasks where id = 1").first?.kind, .search)
            XCTAssertThrowsError(try db.queryPlan("select 1; delete from tasks"), "a second statement never runs")
            XCTAssertThrowsError(try db.queryPlan("explain select 1"))
            XCTAssertEqual(try db.run("select count(*) from tasks").rows, [[.integer(0)]])
        }
    }

    // MARK: CSV

    func testCSVParsesQuotesEmbeddedLinesSeparatorsAndHeaders() throws {
        let csv = try CSVTable.parse("\u{FEFF}name,note,,name\r\n\"Ann, A.\",\"said \"\"hi\"\"\nthen left\",1,x\r\nBob,,2,y\n")
        XCTAssertEqual(csv.header, ["name", "note", "column3", "name_2"])
        XCTAssertEqual(csv.rows, [["Ann, A.", "said \"hi\"\nthen left", "1", "x"], ["Bob", "", "2", "y"]])
        XCTAssertEqual(try CSVTable.parse("a;b\n1;2").delimiter, ";")
        XCTAssertEqual(try CSVTable.parse("a\tb\n1\t2").rows, [["1", "2"]])
        XCTAssertThrowsError(try CSVTable.parse("a\n\"open"))
        XCTAssertThrowsError(try CSVTable.parse(""))
        let typed = CSVTable(header: ["n", "r", "zip", "t"], rows: [["1", "1.5", "007", "x"], ["-2", "2", "010", ""]])
        XCTAssertEqual((0..<4).map(typed.inferredType), ["INTEGER", "REAL", "TEXT", "TEXT"])
        XCTAssertEqual(CSVTable.tableName(fromFile: "My Tasks (2).csv"), "my_tasks_2")
        XCTAssertEqual(CSVTable.tableName(fromFile: "2024 sales.csv"), "t_2024_sales")
    }

    func testCSVDetectsSeparatorOutsideTheEntireQuotedHeader() throws {
        let text = "\u{FEFF}\r\nkey;\"name, first, last, suffix\"\"\t\t\ncontinued\"\r\n1;Ann"
        let csv = try CSVTable.parse(text)
        XCTAssertEqual(csv.delimiter, ";")
        XCTAssertEqual(csv.header, ["key", "name, first, last, suffix\"\t\t\ncontinued"])
        XCTAssertEqual(csv.rows, [["1", "Ann"]])
    }

    func testCSVCanOverrideAnAmbiguousSeparator() throws {
        let text = "name,department;team\nAnn,Research;Core"
        XCTAssertEqual(try CSVTable.parse(text).delimiter, ",")
        let csv = try CSVTable.parse(text, delimiter: ";")
        XCTAssertEqual(csv.header, ["name,department", "team"])
        XCTAssertEqual(csv.rows, [["Ann,Research", "Core"]])
    }

    func testImportCreatesATypedTableOrFillsAnExistingOneInOneTransaction() throws {
        let url = try database()
        try SQLiteBrowserConnection.with(url) { db in
            let created = try db.importCSV(try CSVTable.parse("id,name,score\n1,Ann,9.5\n2,Bob,\n"), into: "people")
            XCTAssertEqual(created, .init(table: "people", inserted: 2, createdTable: true, skippedColumns: []))
            XCTAssertEqual(try db.columns(of: "people").map(\.type), ["INTEGER", "TEXT", "REAL"])
            XCTAssertEqual(try db.run("select score from people order by id").rows, [[.real(9.5)], [.null]])

            _ = try db.run("create table tasks(id integer primary key, title text not null unique)")
            let filled = try db.importCSV(try CSVTable.parse("Title,extra\nwrite,1\nship,2\n"), into: "tasks")
            XCTAssertEqual(filled.inserted, 2)
            XCTAssertEqual(filled.skippedColumns, ["extra"])
            XCTAssertThrowsError(try db.importCSV(try CSVTable.parse("title\nnew\nwrite\n"), into: "tasks")) { error in
                XCTAssertTrue(error.localizedDescription.hasPrefix("Row 3:"), error.localizedDescription)
            }
            XCTAssertEqual(try db.run("select count(*) from tasks").rows, [[.integer(2)]], "a failed import adds nothing")
            XCTAssertThrowsError(try db.importCSV(try CSVTable.parse("nothing\n1\n"), into: "tasks"))
        }
    }

    // MARK: Highlighting

    func testSQLHighlightingCoversKeywordsFunctionsTypesAndComments() {
        let sql = "WITH t AS (SELECT count(*) AS n FROM tasks) -- total\nSELECT n, row_number() OVER (ORDER BY n) FROM t WHERE x = 'a' LIMIT 5;"
        let tokens = SyntaxHighlighter.tokens(in: sql, filePath: "query.sql")
        let text = { (token: SyntaxToken) in (sql as NSString).substring(with: token.range) }
        XCTAssertTrue(tokens.contains { $0.kind == .keyword && text($0).uppercased() == "WITH" })
        XCTAssertTrue(tokens.contains { $0.kind == .keyword && text($0).uppercased() == "OVER" })
        XCTAssertTrue(tokens.contains { $0.kind == .macro && text($0) == "count" })
        XCTAssertTrue(tokens.contains { $0.kind == .macro && text($0) == "row_number" })
        XCTAssertTrue(tokens.contains { $0.kind == .comment && text($0) == "-- total" })
        XCTAssertTrue(tokens.contains { $0.kind == .string && text($0) == "'a'" })
        XCTAssertTrue(tokens.contains { $0.kind == .number && text($0) == "5" })
    }
}
