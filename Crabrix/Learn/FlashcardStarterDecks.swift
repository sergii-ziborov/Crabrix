import Foundation

/// What a Flashcards run is for. Review follows the learner's completed lessons;
/// the starter decks are open to everyone from the first launch.
enum FlashcardMode: String, CaseIterable, Identifiable, Sendable {
    case review, syntax, interview

    var id: String { rawValue }

    var title: String {
        switch self {
        case .review: "Review lessons"
        case .syntax: "Rust syntax"
        case .interview: "Interview basics"
        }
    }

    var subtitle: String {
        switch self {
        case .review: "Ideas from lessons you completed, spaced so they stick"
        case .syntax: "How to write let, match, structs, traits and more"
        case .interview: "Short, common questions interviewers ask first"
        }
    }

    var systemImage: String {
        switch self {
        case .review: "arrow.triangle.2.circlepath"
        case .syntax: "chevron.left.forwardslash.chevron.right"
        case .interview: "person.2.wave.2"
        }
    }

    var sessionLabel: String {
        switch self {
        case .review: "REVIEW"
        case .syntax: "SYNTAX"
        case .interview: "INTERVIEW"
        }
    }

    var frontLabel: String {
        switch self {
        case .review: "THINK FIRST"
        case .syntax: "HOW DO YOU WRITE IT?"
        case .interview: "QUESTION"
        }
    }

    var backLabel: String {
        switch self {
        case .review: "THE IDEA"
        case .syntax: "SYNTAX"
        case .interview: "A GOOD ANSWER"
        }
    }
}

/// Built-in decks for learning Rust syntax and common interview basics.
/// Each card is its own topic, so a session can hold the full session size.
enum FlashcardStarterDeck {
    static let syntaxCourseID = "starter-syntax"
    static let interviewCourseID = "starter-interview"

    static func cards(for mode: FlashcardMode) -> [Flashcard] {
        switch mode {
        case .review: []
        case .syntax: syntax
        case .interview: interview
        }
    }

    /// Reviews that are due come first, then new cards in the authored order,
    /// from the simplest syntax upward.
    static func session(from cards: [Flashcard], records: [String: FlashcardReviewRecord], now: Date,
                        limit: Int = FlashcardDeck.sessionSize) -> [Flashcard] {
        let due = cards.filter { card in
            guard let record = records[card.id] else { return false }
            return record.revision != card.revision || record.mastery.isDue(at: now)
        }.sorted { (records[$0.id]?.mastery.dueAt ?? now) < (records[$1.id]?.mastery.dueAt ?? now) }
        let fresh = cards.filter { records[$0.id] == nil }
        let reviews = min(due.count, fresh.isEmpty ? limit : limit / 3)
        var result = Array(due.prefix(reviews)) + Array(fresh.prefix(max(0, limit - reviews)))
        if result.count < limit { result += due.dropFirst(reviews).prefix(limit - result.count) }
        return result
    }

    static func newCount(_ cards: [Flashcard], records: [String: FlashcardReviewRecord]) -> Int {
        cards.filter { records[$0.id] == nil }.count
    }

    static func dueCount(_ cards: [Flashcard], records: [String: FlashcardReviewRecord], now: Date) -> Int {
        cards.filter { card in
            guard let record = records[card.id] else { return false }
            return record.revision != card.revision || record.mastery.isDue(at: now)
        }.count
    }

    private struct Entry {
        let slug: String
        let topic: String
        let prompt: String
        let answer: String
        var code: String? = nil
    }

    private static func build(_ entries: [Entry], courseID: String, courseTitle: String,
                              kind: Flashcard.Kind, codeOnBack: Bool) -> [Flashcard] {
        entries.map { entry in
            let id = "\(courseID)/\(entry.slug)"
            return Flashcard(id: id, courseID: courseID, courseTitle: courseTitle, lessonID: id,
                             lessonTitle: entry.topic, kind: kind, prompt: entry.prompt, answer: entry.answer,
                             code: codeOnBack ? nil : entry.code, answerCode: codeOnBack ? entry.code : nil)
        }
    }

    static let syntax: [Flashcard] = build([
        Entry(slug: "mutable-variable", topic: "Variables",
              prompt: "Declare a variable whose value can change.",
              answer: "Add `mut`. Variables are immutable by default.",
              code: "let mut count = 0;\ncount += 1;"),
        Entry(slug: "constant", topic: "Variables",
              prompt: "Declare a constant.",
              answer: "Use `const`. A constant always needs a type and is written in SCREAMING_SNAKE_CASE.",
              code: "const MAX_USERS: u32 = 100;"),
        Entry(slug: "explicit-type", topic: "Variables",
              prompt: "Give a variable an explicit type.",
              answer: "Put the type after a colon.",
              code: "let age: u8 = 30;\nlet price: f64 = 9.99;"),
        Entry(slug: "shadowing", topic: "Variables",
              prompt: "Reuse a name for a new value, even of a different type.",
              answer: "Shadow it with another `let`. It creates a new variable; the old one is hidden.",
              code: "let input = \"42\";\nlet input: i32 = input.parse().unwrap();"),
        Entry(slug: "default-number-types", topic: "Types",
              prompt: "What types do `let n = 42;` and `let x = 1.5;` get?",
              answer: "`i32` for whole numbers and `f64` for decimals, unless the context needs another type.",
              code: "let n = 42;   // i32\nlet x = 1.5;  // f64"),
        Entry(slug: "char-bool", topic: "Types",
              prompt: "Write a character and a boolean.",
              answer: "A `char` uses single quotes and holds one Unicode character. `bool` is `true` or `false`.",
              code: "let letter: char = 'R';\nlet ready: bool = true;"),
        Entry(slug: "str-and-string", topic: "Strings",
              prompt: "Write a string slice and an owned String.",
              answer: "A literal is a `&str`. `String::from` (or `.to_string()`) makes an owned, growable `String`.",
              code: "let greeting: &str = \"hi\";\nlet owned: String = String::from(\"hi\");"),
        Entry(slug: "print-variable", topic: "Strings",
              prompt: "Print a variable inside a message.",
              answer: "Put the name in braces, or use `{}` with an argument.",
              code: "println!(\"Hello, {name}!\");\nprintln!(\"Hello, {}!\", name);"),
        Entry(slug: "format", topic: "Strings",
              prompt: "Build a String from parts without printing it.",
              answer: "`format!` works like `println!` but returns a `String`.",
              code: "let full = format!(\"{first} {last}\");"),
        Entry(slug: "debug-print", topic: "Strings",
              prompt: "Print a value for debugging.",
              answer: "Use `{:?}`, or `{:#?}` for pretty output. The type must implement `Debug`.",
              code: "println!(\"{:?}\", items);\nprintln!(\"{items:#?}\");"),
        Entry(slug: "tuple", topic: "Compound types",
              prompt: "Create a tuple and read its first element.",
              answer: "Group values in parentheses and read them by position.",
              code: "let point = (3, 4);\nlet x = point.0;"),
        Entry(slug: "array", topic: "Compound types",
              prompt: "Create an array of five zeros.",
              answer: "`[value; length]` repeats a value. The type is `[i32; 5]`.",
              code: "let zeros = [0; 5];"),
        Entry(slug: "vector", topic: "Collections",
              prompt: "Create a vector and add an element.",
              answer: "Use `vec!` or `Vec::new()`, and `push` on a mutable vector.",
              code: "let mut numbers = vec![1, 2, 3];\nnumbers.push(4);"),
        Entry(slug: "hashmap", topic: "Collections",
              prompt: "Create a HashMap and insert a pair.",
              answer: "Import it from `std::collections`, then `insert(key, value)`.",
              code: "use std::collections::HashMap;\n\nlet mut ages = HashMap::new();\nages.insert(\"Ann\", 30);"),
        Entry(slug: "hashmap-get", topic: "Collections",
              prompt: "Read a value from a HashMap safely.",
              answer: "`get` returns an `Option`, so handle the missing case.",
              code: "if let Some(age) = ages.get(\"Ann\") {\n    println!(\"{age}\");\n}"),
        Entry(slug: "function", topic: "Functions",
              prompt: "Write a function that adds two `i32` values.",
              answer: "Parameters need types; `->` gives the return type. The last expression, without `;`, is returned.",
              code: "fn add(a: i32, b: i32) -> i32 {\n    a + b\n}"),
        Entry(slug: "unit-return", topic: "Functions",
              prompt: "What does a function return when its last line ends with `;`?",
              answer: "The unit value `()`. The semicolon turns the expression into a statement.",
              code: "fn log(msg: &str) {\n    println!(\"{msg}\");\n} // returns ()"),
        Entry(slug: "early-return", topic: "Functions",
              prompt: "Return early from a function.",
              answer: "Use `return` with the value.",
              code: "fn first_even(v: &[i32]) -> Option<i32> {\n    for &n in v {\n        if n % 2 == 0 { return Some(n); }\n    }\n    None\n}"),
        Entry(slug: "if-expression", topic: "Control flow",
              prompt: "Use `if` to produce a value.",
              answer: "`if` is an expression. Both branches must have the same type.",
              code: "let label = if n > 0 { \"positive\" } else { \"zero or negative\" };"),
        Entry(slug: "for-range", topic: "Control flow",
              prompt: "Loop over the numbers 0 to 4.",
              answer: "`0..5` excludes the end; `0..=4` includes it.",
              code: "for i in 0..5 {\n    println!(\"{i}\");\n}"),
        Entry(slug: "for-reference", topic: "Control flow",
              prompt: "Loop over a vector and still use it afterwards.",
              answer: "Iterate over a reference, `&items`, so the loop borrows instead of moving.",
              code: "for item in &items {\n    println!(\"{item}\");\n}\nprintln!(\"{}\", items.len());"),
        Entry(slug: "while", topic: "Control flow",
              prompt: "Repeat while a condition holds.",
              answer: "Use `while`.",
              code: "while n > 0 {\n    n -= 1;\n}"),
        Entry(slug: "loop-break-value", topic: "Control flow",
              prompt: "Write an endless loop that stops and returns a value.",
              answer: "`loop` runs until `break`; `break value` makes the loop produce that value.",
              code: "let found = loop {\n    n += 1;\n    if n % 7 == 0 { break n; }\n};"),
        Entry(slug: "match-basic", topic: "Pattern matching",
              prompt: "Match a number, with a catch-all case.",
              answer: "List patterns with `=>`. `|` joins patterns and `_` matches everything else.",
              code: "let size = match n {\n    0 => \"none\",\n    1 | 2 => \"small\",\n    _ => \"many\",\n};"),
        Entry(slug: "match-range", topic: "Pattern matching",
              prompt: "Match ranges of numbers.",
              answer: "Use inclusive range patterns with `..=`.",
              code: "let group = match age {\n    0..=12 => \"child\",\n    13..=19 => \"teen\",\n    _ => \"adult\",\n};"),
        Entry(slug: "match-option", topic: "Pattern matching",
              prompt: "Handle both cases of an `Option`.",
              answer: "Match `Some` with a binding and `None`.",
              code: "match user {\n    Some(name) => println!(\"Hi, {name}\"),\n    None => println!(\"Hi, guest\"),\n}"),
        Entry(slug: "if-let", topic: "Pattern matching",
              prompt: "Run code only when an `Option` has a value.",
              answer: "`if let` matches one pattern and skips the rest.",
              code: "if let Some(name) = user {\n    println!(\"Hi, {name}\");\n}"),
        Entry(slug: "struct", topic: "Structs",
              prompt: "Define a struct with two fields.",
              answer: "Name each field and give it a type.",
              code: "struct User {\n    name: String,\n    age: u32,\n}"),
        Entry(slug: "struct-instance", topic: "Structs",
              prompt: "Create an instance of a struct.",
              answer: "Write the struct name and set every field.",
              code: "let user = User {\n    name: String::from(\"Ann\"),\n    age: 30,\n};"),
        Entry(slug: "method", topic: "Structs",
              prompt: "Add a method to a struct.",
              answer: "Put it in an `impl` block. `&self` borrows the instance.",
              code: "impl User {\n    fn greet(&self) -> String {\n        format!(\"Hi, {}\", self.name)\n    }\n}"),
        Entry(slug: "constructor", topic: "Structs",
              prompt: "Write a `new` constructor and call it.",
              answer: "An associated function without `self`, called with `::`.",
              code: "impl User {\n    fn new(name: String) -> Self {\n        Self { name, age: 0 }\n    }\n}\n\nlet ann = User::new(String::from(\"Ann\"));"),
        Entry(slug: "derive-debug", topic: "Structs",
              prompt: "Make a struct printable with `{:?}`.",
              answer: "Derive `Debug`.",
              code: "#[derive(Debug)]\nstruct Point {\n    x: i32,\n    y: i32,\n}"),
        Entry(slug: "enum", topic: "Enums",
              prompt: "Define an enum whose variants carry data.",
              answer: "Variants can be plain, tuple-like or struct-like.",
              code: "enum Shape {\n    Empty,\n    Circle(f64),\n    Rect { w: f64, h: f64 },\n}"),
        Entry(slug: "borrow", topic: "Ownership",
              prompt: "Borrow a value immutably, then mutably.",
              answer: "`&` borrows to read; `&mut` borrows to change, and the variable must be `mut`.",
              code: "let mut text = String::from(\"hi\");\nlet len = text.len();\nlet r = &text;\nprintln!(\"{r} {len}\");\nlet m = &mut text;\nm.push('!');"),
        Entry(slug: "clone", topic: "Ownership",
              prompt: "Copy a String so both variables stay usable.",
              answer: "Call `.clone()`. Plain assignment would move it.",
              code: "let a = String::from(\"crab\");\nlet b = a.clone();\nprintln!(\"{a} {b}\");"),
        Entry(slug: "str-parameter", topic: "Ownership",
              prompt: "Write a function that accepts any text without taking ownership.",
              answer: "Take `&str`. Both `&String` and string literals can be passed.",
              code: "fn shout(text: &str) -> String {\n    text.to_uppercase()\n}"),
        Entry(slug: "result-function", topic: "Errors",
              prompt: "Declare a function that can fail.",
              answer: "Return `Result<T, E>`: `Ok(value)` or `Err(error)`.",
              code: "fn parse_age(s: &str) -> Result<u32, std::num::ParseIntError> {\n    s.parse::<u32>()\n}"),
        Entry(slug: "question-mark", topic: "Errors",
              prompt: "Pass an error up to the caller in one step.",
              answer: "Add `?`. It returns the error early, otherwise it unwraps the value.",
              code: "fn double(s: &str) -> Result<i32, std::num::ParseIntError> {\n    let n: i32 = s.parse()?;\n    Ok(n * 2)\n}"),
        Entry(slug: "unwrap-or", topic: "Errors",
              prompt: "Use a default when an `Option` is empty.",
              answer: "`unwrap_or` gives the default for `None`.",
              code: "let name = user.unwrap_or(\"guest\");"),
        Entry(slug: "trait", topic: "Traits",
              prompt: "Define a trait.",
              answer: "List the method signatures a type must provide.",
              code: "trait Speak {\n    fn speak(&self) -> String;\n}"),
        Entry(slug: "impl-trait", topic: "Traits",
              prompt: "Implement a trait for a type.",
              answer: "Write `impl Trait for Type`.",
              code: "impl Speak for Dog {\n    fn speak(&self) -> String {\n        String::from(\"woof\")\n    }\n}"),
        Entry(slug: "generic-bound", topic: "Generics",
              prompt: "Write a generic function that compares two values.",
              answer: "Add a type parameter with a trait bound.",
              code: "fn larger<T: PartialOrd>(a: T, b: T) -> T {\n    if a > b { a } else { b }\n}"),
        Entry(slug: "closure", topic: "Closures",
              prompt: "Write a closure that adds one.",
              answer: "Parameters go between pipes.",
              code: "let add_one = |x: i32| x + 1;\nassert_eq!(add_one(2), 3);"),
        Entry(slug: "map-collect", topic: "Iterators",
              prompt: "Double every number in a vector.",
              answer: "`iter().map(...)` transforms; `collect()` builds the new vector.",
              code: "let doubled: Vec<i32> = numbers.iter().map(|x| x * 2).collect();"),
        Entry(slug: "filter", topic: "Iterators",
              prompt: "Keep only the even numbers.",
              answer: "`filter` keeps items whose closure returns `true`.",
              code: "let evens: Vec<i32> = numbers.into_iter().filter(|n| n % 2 == 0).collect();"),
        Entry(slug: "use", topic: "Modules",
              prompt: "Bring a type into scope.",
              answer: "Use `use` with its path.",
              code: "use std::collections::HashSet;"),
        Entry(slug: "pub", topic: "Modules",
              prompt: "Make a function usable outside its module.",
              answer: "Mark it `pub`. Items are private by default.",
              code: "mod math {\n    pub fn square(x: i32) -> i32 { x * x }\n}\n\nlet nine = math::square(3);"),
        Entry(slug: "cast", topic: "Types",
              prompt: "Convert an `i32` to an `i64`.",
              answer: "`i64::from` for conversions that cannot lose data; `as` casts but can truncate.",
              code: "let small: i32 = 7;\nlet big = i64::from(small);\nlet byte = 300_i32 as u8; // 44"),
        Entry(slug: "comments", topic: "Basics",
              prompt: "Write a normal comment and a doc comment.",
              answer: "`//` is a comment. `///` documents the next item and appears in generated docs.",
              code: "// A note for readers\n/// Adds two numbers.\nfn add(a: i32, b: i32) -> i32 { a + b }"),
        Entry(slug: "unused-variable", topic: "Basics",
              prompt: "Keep a value you don’t use without a compiler warning.",
              answer: "Start the name with `_`, or use `_` alone to ignore the value.",
              code: "let _unused = compute();\nlet (x, _) = point;"),
    ], courseID: syntaxCourseID, courseTitle: "Rust syntax", kind: .term, codeOnBack: true)

    static let interview: [Flashcard] = build([
        Entry(slug: "what-is-rust", topic: "Basics",
              prompt: "What is Rust, in one or two sentences?",
              answer: "A systems programming language focused on speed, memory safety and safe concurrency. It manages memory without a garbage collector, using ownership checked at compile time."),
        Entry(slug: "cargo", topic: "Tooling",
              prompt: "What is Cargo?",
              answer: "Rust’s build tool and package manager. It creates projects, builds and runs them, runs tests and downloads dependencies listed in `Cargo.toml`."),
        Entry(slug: "crate", topic: "Tooling",
              prompt: "What is a crate?",
              answer: "The unit Rust compiles: a library or a binary. Shared crates are published on crates.io."),
        Entry(slug: "release-build", topic: "Tooling",
              prompt: "What is the difference between `cargo build` and `cargo build --release`?",
              answer: "The default debug build compiles quickly and keeps extra checks such as integer overflow panics. `--release` turns on optimizations for a fast final program."),
        Entry(slug: "immutable-default", topic: "Variables",
              prompt: "Are Rust variables mutable by default?",
              answer: "No. Variables are immutable unless declared with `mut`. That makes changes explicit and easier to reason about."),
        Entry(slug: "shadowing-vs-mut", topic: "Variables",
              prompt: "How is shadowing different from `mut`?",
              answer: "Shadowing creates a new variable with `let`, which may even have a new type. `mut` lets you change the same variable, keeping its type."),
        Entry(slug: "ownership", topic: "Ownership",
              prompt: "What is ownership?",
              answer: "Every value has one owner. When the owner goes out of scope, the value is dropped and its memory freed. This is how Rust manages memory without a garbage collector."),
        Entry(slug: "ownership-rules", topic: "Ownership",
              prompt: "What are the three ownership rules?",
              answer: "1. Each value has an owner.\n2. There is only one owner at a time.\n3. When the owner goes out of scope, the value is dropped."),
        Entry(slug: "move", topic: "Ownership",
              prompt: "What happens when you assign a String to another variable?",
              answer: "Ownership moves. The old variable can no longer be used. Simple `Copy` types such as `i32` are copied instead."),
        Entry(slug: "copy-vs-clone", topic: "Ownership",
              prompt: "What is the difference between `Copy` and `Clone`?",
              answer: "`Copy` types are duplicated implicitly with a cheap bit copy, like integers and `bool`. `Clone` is an explicit `.clone()` call and may be expensive, like copying a String’s heap data."),
        Entry(slug: "borrowing", topic: "Borrowing",
              prompt: "What is borrowing?",
              answer: "Using a reference, `&T` or `&mut T`, to access a value without taking ownership. The owner keeps the value."),
        Entry(slug: "borrow-rule", topic: "Borrowing",
              prompt: "What is the main borrowing rule?",
              answer: "At any time you can have either any number of shared references (`&T`) or exactly one mutable reference (`&mut T`), and references must not outlive the value."),
        Entry(slug: "borrow-checker", topic: "Borrowing",
              prompt: "What does the borrow checker do?",
              answer: "It checks at compile time that references follow the borrowing rules, which prevents dangling pointers, use-after-free and data races."),
        Entry(slug: "lifetime", topic: "Borrowing",
              prompt: "What is a lifetime?",
              answer: "How long a reference is valid. The compiler usually infers lifetimes; you write annotations like `'a` only when it can’t tell how references relate."),
        Entry(slug: "string-vs-str", topic: "Strings",
              prompt: "What is the difference between `String` and `&str`?",
              answer: "`String` is owned, growable text stored on the heap. `&str` is a borrowed view of UTF-8 text, such as a literal or part of a String."),
        Entry(slug: "slice", topic: "Collections",
              prompt: "What is a slice?",
              answer: "A reference to a contiguous part of a collection, like `&[i32]` or `&str`. It stores a pointer and a length and does not own the data."),
        Entry(slug: "vec-vs-array", topic: "Collections",
              prompt: "What is the difference between an array and a `Vec`?",
              answer: "An array has a fixed length known at compile time, like `[i32; 3]`. A `Vec` can grow and shrink and stores its elements on the heap."),
        Entry(slug: "no-null", topic: "Errors",
              prompt: "Why doesn’t Rust have null?",
              answer: "It uses `Option<T>`, which is `Some(value)` or `None`. The compiler makes you handle the empty case, so null-pointer errors cannot slip through."),
        Entry(slug: "option-vs-result", topic: "Errors",
              prompt: "When do you use `Option` and when `Result`?",
              answer: "`Option` when a value may simply be missing. `Result` when an operation can fail and you want to say why, with `Ok(value)` or `Err(error)`."),
        Entry(slug: "question-operator", topic: "Errors",
              prompt: "What does the `?` operator do?",
              answer: "If the value is an error (or `None`), it returns it from the current function right away. Otherwise it unwraps the value and continues."),
        Entry(slug: "unwrap", topic: "Errors",
              prompt: "When is `unwrap()` acceptable?",
              answer: "In tests, quick prototypes, or when failure is truly impossible. In production code, handle the error, or use `expect(\"reason\")` to explain the assumption."),
        Entry(slug: "panic", topic: "Errors",
              prompt: "What is a panic?",
              answer: "An unrecoverable error that stops the current thread, for example an out-of-bounds index or `unwrap()` on `None`. Recoverable errors use `Result`."),
        Entry(slug: "match", topic: "Pattern matching",
              prompt: "What is special about `match`?",
              answer: "It compares a value against patterns and must be exhaustive: every possible case has to be handled, or the code does not compile."),
        Entry(slug: "enum", topic: "Types",
              prompt: "How are Rust enums different from enums in many other languages?",
              answer: "Each variant can carry its own data, like `Circle(f64)` or `Rect { w: f64, h: f64 }`. Together with `match`, they model states safely."),
        Entry(slug: "trait", topic: "Traits",
              prompt: "What is a trait?",
              answer: "A set of methods a type promises to provide, similar to an interface. Generic code can require a trait, for example `T: Display`."),
        Entry(slug: "derive", topic: "Traits",
              prompt: "What does `#[derive(...)]` do?",
              answer: "It generates standard trait implementations for you, such as `Debug`, `Clone` or `PartialEq`."),
        Entry(slug: "impl-vs-dyn", topic: "Traits",
              prompt: "What is the difference between `impl Trait` and `dyn Trait`?",
              answer: "`impl Trait` stands for one concrete type known at compile time (static dispatch). `dyn Trait` is a trait object resolved at run time through a vtable (dynamic dispatch), so different types can share one collection."),
        Entry(slug: "box", topic: "Smart pointers",
              prompt: "What is `Box<T>` for?",
              answer: "It puts a value on the heap with a single owner. It’s used for recursive types, large values and trait objects like `Box<dyn Error>`."),
        Entry(slug: "rc-arc", topic: "Smart pointers",
              prompt: "What are `Rc<T>` and `Arc<T>`?",
              answer: "Reference-counted pointers for shared ownership. `Rc` is for one thread; `Arc` uses atomic counting so it can be shared between threads."),
        Entry(slug: "drop", topic: "Smart pointers",
              prompt: "What is the `Drop` trait?",
              answer: "Cleanup code that runs automatically when a value goes out of scope, for example closing a file or releasing a lock."),
        Entry(slug: "closure", topic: "Functions",
              prompt: "What is a closure?",
              answer: "An anonymous function that can capture variables from where it is defined, like `|x| x + offset`."),
        Entry(slug: "lazy-iterators", topic: "Iterators",
              prompt: "Why are Rust iterators called lazy?",
              answer: "Adapters like `map` and `filter` do nothing on their own. Work happens only when the iterator is consumed, for example by `collect`, `sum` or a `for` loop."),
        Entry(slug: "macro", topic: "Basics",
              prompt: "Why does `println!` have an exclamation mark?",
              answer: "It is a macro. Macros generate code at compile time; `println!` checks the format string and its arguments while compiling."),
        Entry(slug: "modules", topic: "Basics",
              prompt: "How do you organize code into modules?",
              answer: "With `mod`. Items are private by default, `pub` makes them visible, and `use` brings paths into scope."),
        Entry(slug: "data-races", topic: "Concurrency",
              prompt: "How does Rust prevent data races?",
              answer: "Ownership and the borrowing rules, plus the `Send` and `Sync` traits. Shared mutable data across threads needs a type such as `Arc<Mutex<T>>`."),
        Entry(slug: "async", topic: "Concurrency",
              prompt: "What does `async`/`await` do in Rust?",
              answer: "An `async fn` returns a future, which does nothing until it is awaited and polled by a runtime such as Tokio. `await` pauses the task without blocking the thread."),
        Entry(slug: "unsafe", topic: "Safety",
              prompt: "What does `unsafe` allow?",
              answer: "A few extra operations, such as dereferencing raw pointers and calling unsafe functions. You promise to uphold the safety rules yourself; other checks, including the borrow checker, still apply."),
    ], courseID: interviewCourseID, courseTitle: "Interview basics", kind: .question, codeOnBack: false)
}
