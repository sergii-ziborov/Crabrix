import Foundation

/// What a course is for, before the first lesson: what it covers, what the
/// learner can do at the end and, for the library courses, why this library and
/// what it costs to run next to the usual alternatives.
///
/// Kept in the app rather than in the course packs so it ships without a pack
/// schema change. Footprint numbers are measured, not quoted: see
/// `docs/course-overview-benchmarks.md` for the machine, versions and method.
struct CourseOverview: Sendable, Equatable {
    struct Comparison: Sendable, Equatable {
        /// The column headed by this course's technology, e.g. "Axum".
        let subject: String
        /// The column headed by the alternative, e.g. "Next.js".
        let alternative: String
        let rows: [Row]
    }

    struct Row: Sendable, Equatable {
        let aspect: String
        let subject: String
        let alternative: String
    }

    let about: String
    let outcomes: [String]
    /// "Why X and not Y" in a few sentences; nil for the language courses.
    var why: [String] = []
    var comparison: Comparison?
    /// Where the numbers in `comparison` come from.
    var footnote: String?
}

extension CourseOverview {
    static func forCourse(_ id: String) -> CourseOverview? {
        all[id]
    }

    private static let all: [String: CourseOverview] = [
        "basics": CourseOverview(
            about: "Rust from the first line: reading rustc, values and expressions, functions and loops, small programs, then modelling data so invalid states are hard to write.",
            outcomes: [
                "Read, edit and compile Rust and trust what rustc tells you",
                "Combine values, functions and loops into small programs",
                "Model data with structs and enums",
            ]
        ),
        "ownership": CourseOverview(
            about: "The part of Rust that is different from other languages: ownership, borrowing, lifetimes, traits and iterators, with repairs guided by what the compiler says.",
            outcomes: [
                "Know who owns a value and when it is dropped",
                "Make borrowing choices at real function boundaries",
                "Choose between static and dynamic dispatch deliberately",
            ]
        ),
        "projects": CourseOverview(
            about: "From single files to real projects: Cargo, smart pointers, tests and docs, then the whole route a service takes: Git, a reliable CLI, an HTTP API, SQL state, diagnostics and a repeatable release.",
            outcomes: [
                "Know what every Cargo file and command controls",
                "Test with properties and hostile input, keep library contracts stable",
                "Build a CLI and an HTTP API with explicit contracts",
                "Keep state in SQL and release with checks and rollback",
            ]
        ),
        "concurrency": CourseOverview(
            about: "Threads, channels and shared state, then async Rust: why Send and Sync exist, how Rust rules out data races at compile time, and how async work is pinned, cancelled and shut down.",
            outcomes: [
                "Run work on several threads without data races",
                "Reason about locks, atomics and lifetimes across threads",
                "Use async/await, cancel safely and keep blocking calls off the runtime",
            ]
        ),
        "systems": CourseOverview(
            about: "The edges of Rust: macros, unsafe code, FFI, memory layout and performance, plus how Rust runs as WebAssembly under WASI.",
            outcomes: [
                "Design macros that stay predictable and debuggable",
                "Use unsafe only where needed and state why it is sound",
                "Control layout and measure before optimising",
                "Tell the language, the WASM module and the host apart",
            ]
        ),
        "interview": CourseOverview(
            about: "52 topics a Rust interview reaches: core language, concurrency, networking, data and distributed systems, live coding and how you explain a decision.",
            outcomes: [
                "Answer with a model, not memorised jargon",
                "Show how Rust's guarantees shape a system design",
                "Turn an unclear live-coding prompt into testable Rust",
            ]
        ),
        "algorithms": CourseOverview(
            about: "200 reusable patterns, each taught twice and then proved in a Rust challenge: two pointers, sliding windows, graphs, dynamic programming and more.",
            outcomes: [
                "Recognise which pattern a problem needs",
                "Implement it in idiomatic Rust",
                "Reason about time and memory cost",
            ]
        ),
        "rust-for-c-developers": CourseOverview(
            about: "Rust for people who already write C: what replaces malloc and free, pointers and headers, and which C habits the compiler now checks for you.",
            outcomes: [
                "Map C idioms to safe Rust",
                "Skip lessons you already know from C",
            ]
        ),
        "rust-for-nodejs-developers": CourseOverview(
            about: "Rust for people who already write JavaScript or TypeScript: types that exist at run time too, no garbage collector, and how async differs from the Node event loop.",
            outcomes: [
                "Map Node and TypeScript idioms to Rust",
                "Skip lessons you already know from JavaScript",
            ]
        ),
        "tokio": CourseOverview(
            about: "Async Rust in production with Tokio: you build the runtime yourself, own every task you spawn, bound your queues, apply backpressure, share state across tasks, fan work out to a pool, retry within a budget, shut down without losing messages and debug a stuck task.",
            outcomes: [
                "Choose and build a runtime, spawn tasks and handle their failures",
                "Bound channels, batch messages and cap work in flight with a semaphore",
                "Pick the right lock across .await: Mutex, RwLock, Notify, OnceCell",
                "Fan out with broadcast and a worker pool, retry with an attempt budget",
                "Shut down cleanly, know which futures are cancel-safe, find a stuck task",
            ],
            why: [
                "Tokio is the runtime most of the Rust network stack is built on: Axum, Hyper, Tonic, reqwest and sqlx all run on it, so learning it pays off in every server you write.",
                "async-std, the main alternative for years, was discontinued in 2025. smol is small and good, but far fewer libraries target it.",
                "A Tokio task is only the state of its future, so one process can hold hundreds of thousands of them. A thread reserves its own stack (2 MiB by default for a Rust thread), so the same number of threads does not fit.",
            ],
            comparison: Comparison(
                subject: "Tokio tasks",
                alternative: "OS threads",
                rows: [
                    Row(aspect: "Memory per unit", subject: "Size of the future's state", alternative: "Own stack, 2 MiB reserved by default"),
                    Row(aspect: "Start one", subject: "An allocation, no system call", alternative: "A system call to the kernel"),
                    Row(aspect: "Best for", subject: "Waiting on network, timers, channels", alternative: "Long CPU work, blocking calls"),
                    Row(aspect: "Blocking call inside", subject: "Stalls other tasks: use spawn_blocking", alternative: "Fine, only that thread waits"),
                ]
            ),
            footnote: "Tokio is not faster at computing; it is cheaper at waiting. CPU-heavy work still belongs on threads, which the course shows with spawn_blocking."
        ),
        "axum": CourseOverview(
            about: "HTTP services in Rust with Axum: routers and nested routers, typed extractors and your own extractor, shared state, responses, status codes and content types, middleware, and a full in-memory API with CRUD, pagination and table-driven tests. You test services in memory on iPhone and serve them on desktop.",
            outcomes: [
                "Route requests to plain async functions and nest routers under a prefix",
                "Validate paths and queries, check an API key, limit body size",
                "Return the right status: 201, 204, 400, 401, 404, 409, 413, 415",
                "Build a CRUD API with pagination and request IDs",
                "Test a whole API in memory with table-driven tests",
            ],
            why: [
                "Axum and Next.js do different jobs. Next.js is a React framework for building web pages with a server attached. Axum is a backend library for APIs and services. If you need a fast, small API behind any front end, mobile app included, Axum fits; if you need server-rendered React pages, Next.js does.",
                "Axum is made by the Tokio team on top of Hyper and Tower, so its middleware (timeouts, compression, tracing, rate limits) is shared with the rest of the Rust ecosystem.",
                "Handlers are ordinary async functions: there are no macros to learn, and a wrong extractor is a compile error, not a 500 in production.",
                "Actix Web is the other mature choice and is just as fast. Axum is picked here because its handlers and tests are simpler to read on a phone screen.",
            ],
            comparison: Comparison(
                subject: "Axum",
                alternative: "Next.js",
                rows: [
                    Row(aspect: "What it is", subject: "HTTP library for APIs and services", alternative: "React framework for web pages and APIs"),
                    Row(aspect: "Deploys as", subject: "One native binary, no runtime", alternative: "Node.js + node_modules + .next build"),
                    Row(aspect: "Type errors caught", subject: "At compile time, including request shapes", alternative: "At build time in TS, not at run time"),
                    Row(aspect: "Garbage collector", subject: "None: memory freed when dropped", alternative: "V8 GC pauses under load"),
                    Row(aspect: "Memory, idle", subject: "2.9 MB", alternative: "180 MB"),
                    Row(aspect: "Memory under load", subject: "3.1 MB", alternative: "288 MB"),
                    Row(aspect: "Requests per second", subject: "21,176", alternative: "1,845"),
                    Row(aspect: "CPU for 20,000 requests", subject: "0.68 s", alternative: "9.42 s"),
                    Row(aspect: "Start to first response", subject: "~7 ms", alternative: "~0.8 s"),
                    Row(aspect: "Deploy size", subject: "1.6 MB binary", alternative: "~323 MB with node_modules"),
                    Row(aspect: "Choose it for", subject: "APIs, real-time services, low memory hosts", alternative: "Server-rendered React sites"),
                ]
            ),
            footnote: "Measured 1 Dec 2026 on an Apple M4: one JSON endpoint, ApacheBench with 20,000 requests at 50 concurrent. Axum 0.8.9 on Tokio 1.54 against Next.js 15.5 (next start). Plain Express 5 on the same test: 58 MB idle, 10,794 requests per second. Next.js also renders pages, which this test does not use; the numbers show the cost of the runtime, not a verdict on the framework."
        ),
        "sqlite": CourseOverview(
            about: "SQLite as your app's database: constraints, bound parameters, transactions, typed rows, foreign keys, upserts, migrations that keep every row, indexes you prove with EXPLAIN QUERY PLAN, then the queries apps really run (joins, aggregates, recursive CTEs, window functions, cursor pagination) and the features inside the database: views, triggers, JSON and full-text search.",
            outcomes: [
                "Design a schema the database itself keeps correct",
                "Query safely with bound parameters and transactions",
                "Migrate a live schema without losing data",
                "Read a query plan, add the index it needs, page with a cursor",
                "Answer real questions with joins, GROUP BY, CTEs and window functions",
                "Use views, triggers, JSON columns and full-text search",
            ],
            why: [
                "SQLite is a library inside your program, not a server. There is nothing to install, configure or keep running, and the whole database is one file you can copy.",
                "It is the most widely deployed database: it is inside every iPhone, Android phone, browser and Mac, which is also why Crabrix can run your app's database right here.",
                "PostgreSQL is the right choice when many machines write at once, or when you need roles, replication or a server shared by several apps. SQLite allows one writer at a time (many readers in WAL mode), which is plenty for apps, tools, prototypes and most single-server sites.",
                "The SQL you learn here carries over to PostgreSQL almost unchanged.",
            ],
            comparison: Comparison(
                subject: "SQLite",
                alternative: "PostgreSQL",
                rows: [
                    Row(aspect: "Runs as", subject: "Library inside your process", alternative: "Separate server process"),
                    Row(aspect: "Setup", subject: "None: open a file", alternative: "Install, configure, create users"),
                    Row(aspect: "Query cost", subject: "A function call", alternative: "A round trip over a socket"),
                    Row(aspect: "Writers", subject: "One at a time", alternative: "Many at once"),
                    Row(aspect: "Extra memory", subject: "No extra process: about 1.3 MB in yours", alternative: "22 MB idle, in 6 processes"),
                    Row(aspect: "Size added", subject: "About 1.9 MB to your binary", alternative: "A server install or container"),
                    Row(aspect: "Choose it for", subject: "Apps, tools, single-server sites", alternative: "Many writers, shared servers"),
                ]
            ),
            footnote: "Measured 1 Dec 2026 on an Apple M4: a Rust program with rusqlite 0.43 (SQLite 3.54, bundled) that opens a database, creates a table and inserts a row, against an idle postgres:17-alpine container."
        ),
    ]
}
