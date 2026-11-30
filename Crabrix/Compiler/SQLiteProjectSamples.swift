import Foundation

/// Starter files for the std-only SQLite template. The program reaches the
/// project's database through the `crabrix_sql` host import
/// (ProjectSQLDatabase.link), so it needs no crates.
enum SQLiteProjectSamples {
    static let databaseName = "app.db"
    static let migrationPath = "migrations/001_init.sql"

    /// Cargo.toml table that makes Run attach the project database.
    static let manifestMetadata = """
    [package.metadata.crabrix]
    database = "\(databaseName)"
    """

    static let migration = #"""
    -- Safe to apply more than once: the program runs it before every command.
    CREATE TABLE IF NOT EXISTS notes (
        id INTEGER PRIMARY KEY,
        title TEXT NOT NULL CHECK (length(title) BETWEEN 1 AND 120),
        done INTEGER NOT NULL DEFAULT 0 CHECK (done IN (0, 1)),
        created_at TEXT NOT NULL DEFAULT (datetime('now'))
    );

    CREATE INDEX IF NOT EXISTS notes_done ON notes (done, id);

    """#

    static let database = #"""
    //! A small wrapper over the Crabrix SQL host bridge.
    //!
    //! Inside Crabrix, the program sends `{sql, params}` JSON to the project's
    //! SQLite database through the `crabrix_sql` WebAssembly import. The database
    //! is a real SQLite file that belongs to this project, such as `app.db`.

    /// One value bound to a `?1`, `?2`, ... placeholder.
    pub enum Value<'a> {
        Int(i64),
        Text(&'a str),
    }

    /// A result row. SQLite values arrive as text; NULL arrives as `None`.
    pub type Row = Vec<Option<String>>;

    /// Runs a script of statements without parameters, such as a migration.
    pub fn execute_script(sql: &str) -> Result<(), String> {
        call(sql, &[]).map(|_| ())
    }

    /// Runs one parameterized statement and returns the number of changed rows.
    pub fn execute(sql: &str, params: &[Value]) -> Result<usize, String> {
        let response = call(sql, params)?;
        let start = response
            .find("\"changes\":")
            .ok_or("the database reply has no change count")?
            + "\"changes\":".len();
        let digits: String = response[start..]
            .chars()
            .take_while(char::is_ascii_digit)
            .collect();
        digits.parse().map_err(|_| "invalid change count".into())
    }

    /// Runs one parameterized query and returns its rows.
    pub fn query(sql: &str, params: &[Value]) -> Result<Vec<Row>, String> {
        let response = call(sql, params)?;
        let start = response
            .find("\"rows\":")
            .ok_or("the database reply has no rows")?
            + "\"rows\":".len();
        parse_rows(&response[start..]).ok_or_else(|| "the database reply is not valid JSON".into())
    }

    fn call(sql: &str, params: &[Value]) -> Result<String, String> {
        let params: Vec<String> = params
            .iter()
            .map(|value| match value {
                Value::Int(number) => number.to_string(),
                Value::Text(text) => quote(text),
            })
            .collect();
        let request = format!(
            "{{\"sql\":{},\"params\":[{}]}}",
            quote(sql),
            params.join(",")
        );
        let response = host_query(&request)?;
        if response.starts_with("{\"error\":") {
            Err(response)
        } else {
            Ok(response)
        }
    }

    #[cfg(target_arch = "wasm32")]
    fn host_query(request: &str) -> Result<String, String> {
        #[link(wasm_import_module = "crabrix_sql")]
        unsafe extern "C" {
            #[link_name = "crabrix_sql_query"]
            fn crabrix_sql_query(
                request: *const u8,
                length: usize,
                output: *mut u8,
                capacity: usize,
            ) -> i32;
        }
        let mut output = vec![0u8; 65536];
        // Both buffers stay alive for the whole synchronous host call.
        let size = unsafe {
            crabrix_sql_query(
                request.as_ptr(),
                request.len(),
                output.as_mut_ptr(),
                output.len(),
            )
        };
        if size < 0 || size as usize > output.len() {
            return Err("the database reply exceeds 64 KiB; add LIMIT".into());
        }
        output.truncate(size as usize);
        String::from_utf8(output).map_err(|_| "the database returned invalid UTF-8".into())
    }

    #[cfg(not(target_arch = "wasm32"))]
    fn host_query(_request: &str) -> Result<String, String> {
        Err("run this program in Crabrix, where cargo run reaches app.db".into())
    }

    /// Encodes text as a JSON string.
    pub fn quote(text: &str) -> String {
        let mut output = String::from("\"");
        for character in text.chars() {
            match character {
                '"' => output.push_str("\\\""),
                '\\' => output.push_str("\\\\"),
                '\n' => output.push_str("\\n"),
                '\r' => output.push_str("\\r"),
                '\t' => output.push_str("\\t"),
                c if c < ' ' => output.push_str(&format!("\\u{:04x}", c as u32)),
                c => output.push(c),
            }
        }
        output.push('"');
        output
    }

    /// Parses the `[[..], ..]` rows array: each cell is a JSON string or null.
    pub fn parse_rows(json: &str) -> Option<Vec<Row>> {
        let mut chars = json.chars().peekable();
        let mut rows = Vec::new();
        expect(&mut chars, '[')?;
        if skip_spaces(&mut chars) == Some(']') {
            chars.next();
            return Some(rows);
        }
        loop {
            expect(&mut chars, '[')?;
            let mut row = Vec::new();
            if skip_spaces(&mut chars) == Some(']') {
                chars.next();
            } else {
                loop {
                    match skip_spaces(&mut chars)? {
                        'n' => {
                            for letter in "null".chars() {
                                expect(&mut chars, letter)?;
                            }
                            row.push(None);
                        }
                        '"' => row.push(Some(string(&mut chars)?)),
                        _ => return None,
                    }
                    match next_token(&mut chars)? {
                        ',' => continue,
                        ']' => break,
                        _ => return None,
                    }
                }
            }
            rows.push(row);
            match next_token(&mut chars)? {
                ',' => continue,
                ']' => return Some(rows),
                _ => return None,
            }
        }
    }

    type Chars<'a> = std::iter::Peekable<std::str::Chars<'a>>;

    fn skip_spaces(chars: &mut Chars) -> Option<char> {
        while chars.peek()?.is_whitespace() {
            chars.next();
        }
        chars.peek().copied()
    }

    fn next_token(chars: &mut Chars) -> Option<char> {
        skip_spaces(chars)?;
        chars.next()
    }

    fn expect(chars: &mut Chars, wanted: char) -> Option<()> {
        (next_token(chars)? == wanted).then_some(())
    }

    fn string(chars: &mut Chars) -> Option<String> {
        expect(chars, '"')?;
        let mut output = String::new();
        loop {
            match chars.next()? {
                '"' => return Some(output),
                '\\' => match chars.next()? {
                    'n' => output.push('\n'),
                    'r' => output.push('\r'),
                    't' => output.push('\t'),
                    'b' => output.push('\u{8}'),
                    'f' => output.push('\u{c}'),
                    'u' => {
                        let mut code = hex4(chars)?;
                        if (0xd800..0xdc00).contains(&code) {
                            (chars.next()? == '\\' && chars.next()? == 'u').then_some(())?;
                            let low = hex4(chars)?;
                            code = 0x10000 + ((code - 0xd800) << 10) + low.checked_sub(0xdc00)?;
                        }
                        output.push(char::from_u32(code)?);
                    }
                    other => output.push(other),
                },
                c => output.push(c),
            }
        }
    }

    fn hex4(chars: &mut Chars) -> Option<u32> {
        (0..4).try_fold(0, |value, _| Some(value * 16 + chars.next()?.to_digit(16)?))
    }

    #[cfg(test)]
    mod tests {
        use super::*;

        #[test]
        fn quotes_text_as_json() {
            assert_eq!(quote("say \"hi\"\n"), r#""say \"hi\"\n""#);
        }

        #[test]
        fn parses_rows_with_nulls_and_escapes() {
            let rows = parse_rows(r#"[["1","a\/b é"],["2",null]],"changes":0}"#).unwrap();
            assert_eq!(rows.len(), 2);
            assert_eq!(rows[0][1].as_deref(), Some("a/b é"));
            assert_eq!(rows[1][1], None);
            assert_eq!(parse_rows("[]").unwrap().len(), 0);
        }

        #[test]
        fn rejects_malformed_rows() {
            assert!(parse_rows(r#"[["1""#).is_none());
            assert!(parse_rows(r#"[[1]]"#).is_none());
        }
    }

    """#

    static let main = #"""
    mod db;

    use db::Value;

    /// The schema travels with the program, so the first Run can create it.
    /// It is the same file you can apply with `sqlite3 app.db .read ...`.
    const MIGRATION: &str = include_str!("../migrations/001_init.sql");

    #[derive(Debug, PartialEq)]
    enum Command {
        Add(String),
        List,
        Done(i64),
        Search(String),
    }

    fn parse(args: &[String]) -> Result<Command, String> {
        match args {
            [] => Ok(Command::List),
            [verb, rest @ ..] if verb == "add" && !rest.is_empty() => {
                let title = rest.join(" ");
                let title = title.trim();
                if title.chars().count() > 120 {
                    return Err("keep titles to 120 characters".into());
                }
                Ok(Command::Add(title.to_string()))
            }
            [verb] if verb == "list" => Ok(Command::List),
            [verb, id] if verb == "done" => id
                .parse()
                .map(Command::Done)
                .map_err(|_| format!("not a note id: {id}")),
            [verb, text] if verb == "search" => Ok(Command::Search(text.clone())),
            _ => Err("usage: add TITLE | list | done ID | search TEXT".into()),
        }
    }

    fn main() {
        let args: Vec<String> = std::env::args().skip(1).collect();
        if let Err(error) = run(&args) {
            eprintln!("error: {error}");
            std::process::exit(1);
        }
    }

    fn run(args: &[String]) -> Result<(), String> {
        let command = parse(args)?;
        db::execute_script(MIGRATION)?;
        match command {
            Command::Add(title) => {
                db::execute(
                    "INSERT INTO notes (title) VALUES (?1)",
                    &[Value::Text(&title)],
                )?;
                println!("added: {title}");
            }
            Command::Done(id) => {
                let changed =
                    db::execute("UPDATE notes SET done = 1 WHERE id = ?1", &[Value::Int(id)])?;
                let outcome = if changed == 1 {
                    "marked done"
                } else {
                    "no such note"
                };
                println!("{outcome}");
            }
            Command::Search(text) => {
                let rows = db::query(
                    "SELECT id, title, done FROM notes WHERE title LIKE '%' || ?1 || '%' ORDER BY id",
                    &[Value::Text(&text)],
                )?;
                print_notes(&rows);
            }
            Command::List => {
                let count = db::query("SELECT count(*) FROM notes", &[])?;
                if count.first().and_then(|row| row[0].as_deref()) == Some("0") {
                    db::execute(
                        "INSERT INTO notes (title) VALUES (?1)",
                        &[Value::Text("Hello from SQLite in Crabrix")],
                    )?;
                    println!("created the first note");
                }
            }
        }
        let rows = db::query(
            "SELECT id, title, done FROM notes ORDER BY id LIMIT ?1",
            &[Value::Int(20)],
        )?;
        println!("app.db has {} note(s):", rows.len());
        print_notes(&rows);
        Ok(())
    }

    fn print_notes(rows: &[db::Row]) {
        for row in rows {
            let cell = |index: usize| row.get(index).cloned().flatten().unwrap_or_default();
            let mark = if cell(2) == "1" { "x" } else { " " };
            println!("  [{mark}] {:>3}  {}", cell(0), cell(1));
        }
    }

    #[cfg(test)]
    mod tests {
        use super::*;

        fn args(words: &[&str]) -> Vec<String> {
            words.iter().map(|word| word.to_string()).collect()
        }

        #[test]
        fn parses_commands() {
            assert_eq!(parse(&args(&[])), Ok(Command::List));
            assert_eq!(
                parse(&args(&["add", "buy", "milk"])),
                Ok(Command::Add("buy milk".into()))
            );
            assert_eq!(parse(&args(&["done", "3"])), Ok(Command::Done(3)));
            assert!(parse(&args(&["done", "three"])).is_err());
            assert!(parse(&args(&["remove"])).is_err());
        }

        #[test]
        fn the_migration_creates_the_notes_table() {
            assert!(MIGRATION.contains("CREATE TABLE IF NOT EXISTS notes"));
        }
    }

    """#

    static let readme = #"""
    # SQLite App

    A std-only Rust program that keeps notes in a real SQLite database through
    the Crabrix SQL bridge. No crates are downloaded.

    ## Run

    Press **Run**. `Cargo.toml` declares `database = "app.db"` under
    `[package.metadata.crabrix]`, so Run attaches this project's own `app.db`.
    The program applies `migrations/001_init.sql` (it is safe to repeat), adds a
    first note when the table is empty, and lists the notes. The database file
    belongs to this project on this device; it is not one of the editable files.

    ## Terminal

    ```sh
    sqlite3 app.db .read migrations/001_init.sql
    sqlite3 app.db "SELECT id, title, done FROM notes"
    cargo run -- add Buy oat milk
    cargo run -- done 1
    cargo run -- search milk
    cargo run --database scratch.db -- list
    cargo test
    ```

    `cargo run --database NAME.db` uses another project-local database for one
    run. The terminal runs one command at a time: pipelines, SQLite dot commands
    other than `.read`, `ATTACH` and `PRAGMA` are outside this profile.

    ## Files

    - `migrations/001_init.sql` creates the `notes` table.
    - `src/db.rs` wraps the bridge: `execute_script`, `execute` with `?1`
      parameters, and `query` returning rows.
    - `src/main.rs` parses `add`, `list`, `done` and `search`.

    ## On a desktop

    The `crabrix_sql` import exists only inside Crabrix. `cargo test` passes
    anywhere; a desktop `cargo run` reports that the bridge is unavailable. Use a
    desktop driver such as rusqlite or SQLx there.

    """#

    static var files: [String: String] {
        [
            "src/main.rs": main,
            "src/db.rs": database,
            migrationPath: migration,
            "README.md": readme,
        ]
    }
}
