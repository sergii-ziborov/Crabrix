import Foundation
import SQLite3
import XCTest
@testable import Crabrix

final class ProjectDatabaseBrowserTests: XCTestCase {
    private var base: URL!
    private let projectID = UUID()

    override func setUpWithError() throws {
        base = FileManager.default.temporaryDirectory.appending(path: "dbview-" + UUID().uuidString)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: base)
    }

    private func fixture() throws -> URL {
        let entry = try ProjectDatabaseDirectory.create(projectID: projectID, name: "tasks.db", base: base)
        try SQLiteBrowserConnection.with(entry.url) { db in
            _ = try db.run("""
                create table tasks(id integer primary key, title text not null, done boolean default 0, score real, note);
                create table pairs(k text primary key, v integer) without rowid;
                create table files(id integer primary key, data blob);
                create table odd(rowid text, v);
                create view open_tasks as select id, title from tasks where done = 0;
                insert into tasks(title, score, note) values ('Write tests', 1.5, 'Swift'), ('Ship', null, null);
                insert into pairs values ('a', 1);
                insert into files(data) values (x'00010203');
                insert into odd values ('r', 1);
                """)
        }
        return entry.url
    }

    // MARK: Names and paths shared with the terminal

    func testNamesFollowTheTerminalRules() throws {
        for name in ["tasks.db", "tasks.sqlite", "tasks", "a-b_C9.db"] {
            XCTAssertTrue(ProjectDatabaseDirectory.isValidName(name), name)
        }
        for name in ["", "../x.db", "a/b.db", "x.txt", "a b.db", "x.db-journal", ".db", String(repeating: "a", count: 78) + ".db"] {
            XCTAssertFalse(ProjectDatabaseDirectory.isValidName(name), name)
        }
        XCTAssertEqual(try ProjectDatabaseDirectory.newDatabaseName(" notes "), "notes.db")
        XCTAssertEqual(try ProjectDatabaseDirectory.newDatabaseName("notes.sqlite"), "notes.sqlite")
        XCTAssertThrowsError(try ProjectDatabaseDirectory.newDatabaseName("my notes"))
        XCTAssertThrowsError(try ProjectDatabaseDirectory.newDatabaseName("notes.txt"))
    }

    func testCreateListAndDeleteDatabases() throws {
        XCTAssertEqual(ProjectDatabaseDirectory.list(projectID: projectID, base: base), [])
        let created = try ProjectDatabaseDirectory.create(projectID: projectID, name: "b.db", base: base)
        XCTAssertGreaterThan(created.byteCount, 0, "A new database has a real SQLite header")
        try ProjectDatabaseDirectory.create(projectID: projectID, name: "a.sqlite", base: base)
        XCTAssertThrowsError(try ProjectDatabaseDirectory.create(projectID: projectID, name: "b.db", base: base))
        let root = try ProjectDatabaseDirectory.root(projectID: projectID, base: base)
        try Data().write(to: root.appending(path: "b.db-journal"))
        try Data().write(to: root.appending(path: "readme.txt"))
        XCTAssertEqual(ProjectDatabaseDirectory.list(projectID: projectID, base: base).map(\.name), ["a.sqlite", "b.db"])
        XCTAssertEqual(ProjectDatabaseDirectory.list(projectID: UUID(), base: base), [])

        try ProjectDatabaseDirectory.delete(projectID: projectID, name: "b.db", base: base)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appending(path: "b.db-journal").path))
        XCTAssertEqual(ProjectDatabaseDirectory.list(projectID: projectID, base: base).map(\.name), ["a.sqlite"])
        XCTAssertThrowsError(try ProjectDatabaseDirectory.delete(projectID: projectID, name: "../a.sqlite", base: base))
        try ProjectDatabaseDirectory.removeAll(projectID: projectID, base: base)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.path))
    }

    func testTerminalAndBrowserShareTheSameFile() throws {
        let entry = try ProjectDatabaseDirectory.create(projectID: projectID, name: "shared.db", base: base)
        _ = try ProjectSQLDatabase.open(projectID: projectID, name: "shared.db", base: base)
            .execute("CREATE TABLE t(x INTEGER); INSERT INTO t VALUES (1)")
        try SQLiteBrowserConnection.with(entry.url) { db in
            XCTAssertEqual(try db.tables().map(\.name), ["t"])
            _ = try db.run("insert into t values (2)")
        }
        let terminal = try ProjectSQLDatabase.open(projectID: projectID, name: "shared.db", base: base)
        XCTAssertEqual(try terminal.execute("SELECT sum(x) FROM t").rows, [["3"]])
    }

    @MainActor
    func testTerminalSQLiteCommandCreatesADatabaseTheNavigatorLists() async throws {
        let project = CrabrixProject(name: "db", files: ["main.rs": "fn main(){}"], entryFile: "main.rs", provenance: nil)
        defer { try? ProjectSQLDatabase.remove(projectID: project.id) }
        let terminal = ProjectTerminalSession()
        terminal.command = "sqlite3 notes.db 'CREATE TABLE notes(body TEXT)'"
        terminal.submit(project: project, isBusy: false, onCheck: {}, onRun: {})
        for _ in 0..<100 where terminal.lines.last?.kind != .success { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertEqual(terminal.lines.last?.kind, .success, terminal.lines.map(\.text).joined(separator: "\n"))
        let navigator = ProjectDatabaseNavigator()
        navigator.attach(projectID: project.id)
        XCTAssertEqual(navigator.entries.map(\.name), ["notes.db"])
        XCTAssertNil(navigator.create(named: "plans"))
        XCTAssertEqual(navigator.entries.map(\.name), ["notes.db", "plans.db"])
        XCTAssertNotNil(navigator.create(named: "plans"), "An existing database is never replaced")
        navigator.openPending()
        XCTAssertEqual(navigator.opened?.name, "plans.db")
        XCTAssertNil(navigator.delete(try XCTUnwrap(navigator.entries.first)))
        XCTAssertEqual(navigator.entries.map(\.name), ["plans.db"])
    }

    // MARK: Browser connection

    func testTablesColumnsAndReadOnlyKinds() throws {
        try SQLiteBrowserConnection.with(try fixture()) { db in
            let tables = try db.tables()
            XCTAssertEqual(tables.map(\.name), ["files", "odd", "pairs", "tasks", "open_tasks"])
            let byName = Dictionary(uniqueKeysWithValues: tables.map { ($0.name, $0) })
            XCTAssertEqual(byName["tasks"]?.rows, 2)
            XCTAssertEqual(byName["open_tasks"]?.rows, 2)
            XCTAssertEqual(byName["tasks"]?.rowIDColumn, "rowid")
            XCTAssertEqual(byName["odd"]?.rowIDColumn, "_rowid_", "A column named rowid hides that alias")
            XCTAssertNil(byName["pairs"]?.rowIDColumn, "WITHOUT ROWID tables are read-only")
            XCTAssertTrue(byName["open_tasks"]?.isView == true)
            XCTAssertFalse(byName["open_tasks"]?.isEditable == true)
            XCTAssertTrue(byName["tasks"]?.sql.hasPrefix("CREATE TABLE tasks") == true)

            let columns = try db.columns(of: "tasks")
            XCTAssertEqual(columns.map(\.name), ["id", "title", "done", "score", "note"])
            XCTAssertEqual(columns.map(\.type), ["INTEGER", "TEXT", "boolean", "REAL", ""])
            XCTAssertEqual(columns.filter(\.notNull).map(\.name), ["title"])
            XCTAssertEqual(columns.filter(\.primaryKey).map(\.name), ["id"])

            let pairs = try XCTUnwrap(byName["pairs"])
            XCTAssertEqual(try db.page(of: pairs, columns: db.columns(of: "pairs")).rowIDs, [])
            XCTAssertThrowsError(try db.insertRow(into: pairs, values: [.init(column: "k", value: .text("b"))]))
            XCTAssertThrowsError(try db.deleteRow(from: try XCTUnwrap(byName["open_tasks"]), rowID: 1))
            let files = try db.page(of: try XCTUnwrap(byName["files"]), columns: db.columns(of: "files"))
            XCTAssertEqual(files.result.rows, [[.integer(1), .blob(4)]])
        }
    }

    func testTypedBindingFollowsDeclaredAffinity() {
        func column(_ type: String) -> SQLiteColumn { SQLiteColumn(name: "c", type: type, notNull: false, primaryKey: false) }
        XCTAssertEqual(SQLiteBrowserConnection.typed("12", for: column("INTEGER")), .integer(12))
        XCTAssertEqual(SQLiteBrowserConnection.typed("1.5", for: column("int")), .real(1.5))
        XCTAssertEqual(SQLiteBrowserConnection.typed("abc", for: column("INTEGER")), .text("abc"))
        XCTAssertEqual(SQLiteBrowserConnection.typed("12", for: column("VARCHAR(20)")), .text("12"))
        XCTAssertEqual(SQLiteBrowserConnection.typed("3", for: column("DOUBLE")), .real(3))
        XCTAssertEqual(SQLiteBrowserConnection.typed("1", for: column("BOOLEAN")), .integer(1))
        XCTAssertEqual(SQLiteBrowserConnection.typed("2.25", for: column("DECIMAL(10,2)")), .real(2.25))
        XCTAssertEqual(SQLiteBrowserConnection.typed("7", for: column("")), .integer(7))
        XCTAssertEqual(SQLiteBrowserConnection.typed("", for: column("INTEGER")), .text(""))
        let columns = [column("INTEGER"), SQLiteColumn(name: "d", type: "TEXT", notNull: false, primaryKey: false),
                       SQLiteColumn(name: "e", type: "BLOB", notNull: false, primaryKey: false)]
        XCTAssertEqual(SQLiteBrowserConnection.assignments(fields: ["c": "5", "d": "x"], nulls: ["d"], columns: columns),
                       [.init(column: "c", value: .integer(5)), .init(column: "d", value: .null)])
    }

    func testRowEditsByRowIDWithNullsAndDeletes() throws {
        try SQLiteBrowserConnection.with(try fixture()) { db in
            let tasks = try XCTUnwrap(try db.tables().first { $0.name == "tasks" })
            let columns = try db.columns(of: "tasks")
            // A new row leaves the primary key NULL so SQLite assigns it.
            let added = SQLiteBrowserConnection.assignments(fields: ["title": "Review", "score": "4"], nulls: ["id"], columns: columns)
            XCTAssertEqual(try db.insertRow(into: tasks, values: added), 1)
            XCTAssertEqual(try db.execute("select id, typeof(score), done from tasks where title = 'Review'").rows,
                           [[.integer(3), .text("real"), .integer(0)]])

            let page = try db.page(of: tasks, columns: columns)
            XCTAssertEqual(page.rowIDs, [1, 2, 3])
            XCTAssertEqual(page.result.columns, ["id", "title", "done", "score", "note"])
            let edit = SQLiteBrowserConnection.assignments(fields: ["title": "Write more tests", "done": "1", "note": ""], nulls: ["score"], columns: columns)
            XCTAssertEqual(try db.updateRow(in: tasks, rowID: 1, values: edit), 1)
            XCTAssertEqual(try db.execute("select title, done, score, note, typeof(done) from tasks where id = 1").rows,
                           [[.text("Write more tests"), .integer(1), .null, .text(""), .text("integer")]],
                           "Empty text in an untyped column binds as text and reads back; NULL stays NULL")
            XCTAssertThrowsError(try db.updateRow(in: tasks, rowID: 1, values: [.init(column: "title", value: .null)]), "NOT NULL holds")

            XCTAssertEqual(try db.deleteRow(from: tasks, rowID: 2), 1)
            XCTAssertEqual(try db.page(of: tasks, columns: columns).rowIDs, [1, 3])
            let odd = try XCTUnwrap(try db.tables().first { $0.name == "odd" })
            XCTAssertEqual(try db.updateRow(in: odd, rowID: 1, values: [.init(column: "v", value: .integer(9))]), 1)
            XCTAssertEqual(try db.execute("select rowid, v from odd").rows, [[.text("r"), .integer(9)]])
        }
    }

    func testSQLTabReportsChangesAndKeepsSafetyLimits() throws {
        let url = try fixture()
        try SQLiteBrowserConnection.with(url) { db in
            let changed = try db.run("update tasks set done = 1; insert into tasks(title) values ('x');")
            XCTAssertFalse(changed.isQuery)
            XCTAssertEqual(changed.changes, 3)
            XCTAssertEqual(try db.run("create table extra(x)").changes, 0)
            let rows = try db.run("select title from tasks order by id")
            XCTAssertEqual(rows.columns, ["title"])
            XCTAssertEqual(rows.rows.count, 3)
            XCTAssertThrowsError(try db.run("begin; insert into tasks(title) values ('left open')"))
            XCTAssertEqual(try db.run("select count(*) from tasks").rows, [[.integer(3)]], "An open transaction is rolled back")
            XCTAssertThrowsError(try db.run("attach database ':memory:' as other"))
            XCTAssertThrowsError(try db.run("pragma writable_schema = 1"))
            XCTAssertThrowsError(try db.run("pragma journal_mode = wal"))
            XCTAssertThrowsError(try db.run("select load_extension('x')"))
            XCTAssertEqual(try db.run("pragma table_info(tasks)").rows.count, 5)
            XCTAssertEqual(try db.run("select count(*) from pragma_table_info('tasks')").rows, [[.integer(5)]])
            XCTAssertThrowsError(try db.run("select * from missing"))
            let many = try db.run("with recursive n(i) as (select 1 union all select i + 1 from n limit 1500) select i from n")
            XCTAssertEqual(many.rows.count, SQLiteBrowserConnection.maximumRows)
            XCTAssertTrue(many.isTruncated)
        }
    }

    func testLikeFilterAcrossColumnsAndPaging() throws {
        let url = try fixture()
        try SQLiteBrowserConnection.with(url) { db in
            _ = try db.run("with recursive n(i) as (select 1 union all select i + 1 from n limit 248) insert into tasks(title) select 'row ' || i from n")
            let tasks = try XCTUnwrap(try db.tables().first { $0.name == "tasks" })
            XCTAssertEqual(tasks.rows, 250)
            let columns = try db.columns(of: "tasks")
            XCTAssertEqual(try db.page(of: tasks, columns: columns).result.rows.count, 100)
            XCTAssertEqual(try db.page(of: tasks, columns: columns, limit: 200).rowIDs.last, 200)
            XCTAssertEqual(try db.page(of: tasks, columns: columns, filter: "swift").rowIDs, [1], "Matches the note column, ignoring case")
            XCTAssertEqual(try db.page(of: tasks, columns: columns, filter: "1.5").rowIDs, [1], "Numbers match as text")
            XCTAssertEqual(try db.page(of: tasks, columns: columns, filter: "row 24").rowIDs.count, 10)
            XCTAssertEqual(try db.page(of: tasks, columns: columns, filter: "nothing here").rowIDs, [])
        }
    }

    func testWritesWaitForATerminalLockInsteadOfFailing() throws {
        let url = try fixture()
        var other: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &other), SQLITE_OK)
        defer { sqlite3_close(other) }
        XCTAssertEqual(sqlite3_exec(other, "BEGIN IMMEDIATE; INSERT INTO tasks(title) VALUES ('terminal');", nil, nil, nil), SQLITE_OK)
        sqlite3_busy_timeout(other, 2000)
        nonisolated(unsafe) let holder = other
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.3) { sqlite3_exec(holder, "COMMIT", nil, nil, nil) }
        try SQLiteBrowserConnection.with(url) { db in
            XCTAssertEqual(try db.run("insert into tasks(title) values ('browser')").changes, 1)
            XCTAssertEqual(try db.run("select count(*) from tasks").rows, [[.integer(4)]])
        }
    }

    @MainActor
    func testBrowserModelLoadsPagesEditsAndRunsSQL() async throws {
        let url = try fixture()
        try SQLiteBrowserConnection.with(url) { db in
            _ = try db.run("with recursive n(i) as (select 1 union all select i + 1 from n limit 148) insert into tasks(title) select 'row ' || i from n")
        }
        let model = DatabaseBrowserModel(name: "tasks.db", url: url)
        await model.reload()
        XCTAssertEqual(model.selectedTable?.name, "files")
        await model.select("tasks")
        XCTAssertEqual(model.page.result.rows.count, 100)
        XCTAssertTrue(model.canShowMore)
        await model.showMore()
        XCTAssertEqual(model.page.result.rows.count, 150)
        XCTAssertFalse(model.canShowMore)

        model.startEditing(row: 0)
        var edit = try XCTUnwrap(model.editing)
        XCTAssertEqual(edit.rowID, 1)
        XCTAssertEqual(edit.fields["title"], "Write tests")
        edit.fields["title"] = "Edited"
        let saved = await model.save(edit)
        XCTAssertNil(saved)
        XCTAssertEqual(model.page.result.rows.first?[1], .text("Edited"))

        model.query = "delete from tasks where id > 2"
        await model.runQuery()
        XCTAssertEqual(model.queryMessage, "Done. 148 rows changed.")
        XCTAssertEqual(model.selectedTable?.rows, 2, "Tables reload after SQL")
        model.query = "select nonsense"
        await model.runQuery()
        XCTAssertNil(model.queryResult)

        await model.select("pairs")
        XCTAssertFalse(model.canEditRows)
        model.editing = nil
        model.startEditing(row: 0)
        XCTAssertNil(model.editing)
    }
}
