# Changelog

## 9 December — 1.2.5: Cards tab

- **Cards tab** next to Learn, opening on three decks: Review lessons, Rust syntax (50 cards) and Interview basics (37 questions). The new decks are built in and work without a downloaded course.
- **Flashcards interaction:** tap to flip; grades and swipes send the card away and bring the next one straight in; card stack, swipe stamps and haptics; a Don’t know card returns once in the same session; × ends a session early.
- `Flashcard.answerCode` is hashed only when present, so lesson card revisions and schedules are unchanged.
- Tests: `FlashcardStarterDeckTests`, `FlashcardsUITests`. Every syntax snippet compiles with rustc 1.99.

## 8 December — 1.2.4: SQLite fixes, Run at breakpoints

- SQLite: NOT NULL on text primary keys, compound index column order, CSV separator detection and choice.
- Run stops at Rust breakpoints; Debug keeps borrow lifetimes when previewing locals.
- Assigned reviews in Learn with AI need fresh evidence.
- Build 152 was rejected by an automated launch check that could not be reproduced; the same commit rebuilt with Xcode 27.1 RC (build 153) was approved.

## 3 December — 1.2.3: SQLite browser, checked Cargo labs, one catalog

- **SQLite browser**
  - It now opens databases on a device. `SQLITE_OPEN_NOFOLLOW` refused the `/var` → `/private/var` link in every container path, so the app now resolves the folder with realpath(3).
  - New: a table designer (types, keys, constraints, foreign keys, STRICT) and column, table and index edits.
  - New: CSV/TSV import into a new typed table or an existing one, in one transaction, and running `.sql` files.
  - New: duplicate or delete a row with a long press.
  - New: highlighted SQL with a key row, Explain (an EXPLAIN QUERY PLAN tree), relations in Schema, and an ER diagram.
- **QA-01, `cargo-harness-v1`**
  - A Cargo lab may now carry an app-private check that runs after the learner's `main` and prints a nonce verdict (`docs/lesson-cargo-harness.md`).
  - Printing the marker, deleting assertions, exiting early and redefining `assert!` no longer pass.
  - Tokio and Axum 1.2.0 use it.
- **Catalog 30**
  - It brings Tokio and Axum 1.2.0 (harnessed) and Algorithms 1.0.9 (QA-02: Dijkstra, Bellman-Ford and Jump Game II now test unreachable `-1`).
- **Learning link, MCP-03**
  - Assignments have the states pending, completed, credited and review_requested, the same as crabrix 0.8.0.
  - Bridge credits close an assignment; a review closes only on a new completion.
- **Site, CAT-01 and WEB-01**
  - The site publishes the 12 courses of the app's catalog, and a consistency test guards against drift.
  - Bridge credits are reported as released.
  - Counts come from the snapshot, and the proc-macro support is stated precisely.
  - `/ai/` uses SDK 0.8.0.

## 1 December — 1.2.2 build 144: longer courses, course overviews, Learn fixes

- Signed catalog 29 replaces 28. Tokio, SQLite and Axum move to 1.1.0, with 22, 21
  and 21 lessons; the packs are in the `tokio-sqlite-axum-1.1-2026-12-01`
  pre-release. Each course opens with a "Why" lesson that uses measured numbers.
  An installed 1.0.0 course shows Update, and lesson IDs and progress are kept.
- Every course path has "About this course" (`CourseOverview`). Tokio, Axum and
  SQLite also explain why they were chosen and compare themselves with OS threads,
  Next.js and PostgreSQL (`docs/course-overview-benchmarks.md`).
- Lessons: a horizontal swipe that starts on a code block scrolls the code instead
  of turning the page.
- Library: after a download finishes, the list scrolls to the course in My courses
  and outlines it.
- Course path: the lesson number is gone and titles wrap to two lines, using the
  room beside the node.
- New gate: `CrabrixLearnFeedbackGate`.

## 30 November — 1.2.2: Tokio, SQLite and Axum

- Three new courses, bundled through signed catalog 28 (packs are in the
  `tokio-sqlite-axum-2026-11-30` pre-release): Tokio in Practice (12 lessons),
  SQLite for Your App (11) and Axum: Routers, State and Extractors (11). They use
  only capabilities 1.1.8 already supports.
- New templates: Tokio Tasks (tokio 1.54.1 `rt` + `sync`, bounded mpsc, watch
  shutdown, JoinSet), Axum Router (in memory) (axum 0.8.9 with the measured 22-crate
  lockfile, State, `Path` on `/tasks/{id}`, 200/201/404/409 through `oneshot`) and
  SQLite App (migrations, a small `db.rs` over the SQL bridge, tests). A project whose
  `Cargo.toml` declares `[package.metadata.crabrix] database = "app.db"` gets that
  database on Run and on `cargo run`.
- Terminal: one-tap commands come from the project files (cargo run/test/check/fmt,
  `sqlite3 <db> .read <migration>`); commands that need arguments fill the prompt.
- SQLite browser: a DATABASES section in the file navigator, New SQLite Database,
  Data / Schema / SQL views, row editing with NULL and typed values, and Open in the
  Terminal. The terminal and the browser share the same database names and paths.

## 23 November — Rust at a glance and What Rust Is

- Both bridge courses (1.0.1) open with "Rust at a glance": compiled ahead of time,
  no garbage collector or built-in runtime, what safe Rust rules out, reading rustc
  diagnostics. Rust Basics 1.0.10 starts with "What Rust Is" (also on the website).
  Signed catalog 27 is bundled; packs are in the `bridge-theory-2026-11-23` pre-release.
  The UI test now also covers updating an installed bridge course.

## 23 November — Rust for C and Node.js developers

- Two new courses, 17 lessons each: Rust for C Developers and Rust for Node.js
  Developers. Every lesson shows C or JavaScript/TypeScript next to Rust and lists
  what changes; 26 of 34 end in a compiled port. Signed catalog 26 is bundled with
  the 1.1.9 candidate; packs are in the `language-bridges-2026-11-23` pre-release.
- App: `bridge-lessons-v1`. A C / Rust switcher on iPhone, side by side on iPad.
  Finishing a bridge lesson marks the Academy lessons it covers as "Known from C"
  or "Known from Node.js": they unlock the path and count for progress, but give
  no XP or achievements, and their recall cards join Flashcards. Credits are in
  backups; resetting a bridge course takes them back.
- Website: `/learn/rust-for-c-developers/` and `/learn/rust-for-nodejs-developers/`
  with side-by-side code, a "Skip what you already know" map, links from every
  covered Academy lesson, and C/JavaScript highlighting.

## 5 November — Crabrix 1.1.6 submitted, local Academy projects and SEO

- App 1.1.6 (129): TestFlight Internal QA and App Review, with manual publication.
  Updated Academy catalog 20, curriculum counts and offline content license.
- Five existing lessons include pinned local Serde/Tokio Cargo projects, qualified
  in the app and browser. Course updates retain progress and opened projects.
- Website: authenticated lesson-to-Playground links, related reading, accurate
  modification dates, intrinsic image sizes and an audited 833-URL sitemap.
- QA: interrupted-transfer simulation now waits for actual progress. The signed
  simulator run reports 698 passed, 57 skipped and zero failures.
- [Signed delivery and Apple readback](docs/app-store/release-1.1.6-build129.json).

## 3 November — Playground files keep stable IDs (R2), Crabrix 1.1.5 and MCP 0.4.0

- Relay: each room records its document format. A room with stable file IDs refuses a
  client that does not read that format with a clear "update Crabrix" message, before
  any rate limit or participant slot, and allows a 512 KiB snapshot. Rooms in the
  existing format and released apps, SDKs and browser tabs keep working unchanged.
- Website: a new room format, still behind an internal flag, lets everyone in a room
  rename, move or delete files while others type: an edit made during a rename stays
  in the same file, and a deleted file's text waits in a Recovery list until someone
  clears it. A project that cannot run stays editable and exportable.
- App 1.1.5: joins those rooms, follows another participant's rename, shows how many
  deleted files can be restored in the browser, and turns read only while a shared
  project cannot run. Course downloads no longer freeze the screen. Build 127 is in
  internal TestFlight.
- Crabrix MCP 0.4.0 (npm, crates.io, Go): an agent can plan renames, moves and deletes
  and apply them only if the room has not changed since, and a retried call does not
  apply twice. New rooms still use the existing format. The website offers 0.4.0.

## 2 November — Code screen edges, Playground workspace and Crabrix MCP 0.3.5

- App 1.1.4: code runs to the screen edges, under floating tabs that move to the top
  row in landscape; iPad uses one header row; lessons reflow on rotation; Return and
  Delete near the end of a file no longer scroll sideways; the horizontal scroll bar
  sits above the tabs; the empty last line has a number.
- Website: imports are reviewed before they change anything and can add part of a
  project; a local draft has no room timer; Copy to local detaches from a room; a
  keyboard file tree with in-page dialogs; Undo lasts across files; one theme for the
  whole site; `/ai/` replaces `/playground/mcp/`, with a public `bootstrap.json`.
- Relay: conditional writes also check a state generation, so a replaced snapshot
  refuses an edit prepared before it. Older clients keep working unchanged.
- Crabrix MCP 0.3.5: see the SDK changelog.

## 1 November — Audit fixes, Academy catalog 17 and 1.1.4 candidate

- All 754 lessons reviewed against real rustc and Cargo runs. False claims, truncated
  rules, generic misconceptions, stale diagrams and markup corrected across seven
  courses. Atlas gained 117 adversarial cases; 94 known wrong solutions now fail.
- App: per-lesson answer order, Academy per-course isolation, lab resume, stricter and
  fairer lesson evidence, project import as a copy, safer autosave and ZIP limits,
  Cargo-compatible SemVer partials, native Playground room compaction. Duo layout,
  editor geometry and the keyboard strip are unchanged.
- Website (Hetzner image `audit-8c2a117`): return paths for Atlas lessons, lockout and
  relay abuse limits, IPv6 /64 client keys, preview bounds. The privacy policy now
  discloses the keyed room-creator hash kept for a room's lifetime.
- Crabrix SDK/MCP 0.3.4 is on npm, crates.io and the Go module tag, and installs as a
  Claude Code plugin. All 14 tools passed against the production relay. The relay now
  keeps a room under the 2,000,000 character message that shipped clients accept.
- Not changed by design: undo for the keyboard strip, the Duo keyboard button and
  strip typing share. The Playground end-to-end format still lacks sequence binding.

## 29 October — Interview content update and next app candidate

- Published production-signed Interview Prep 1.1.0 in catalog sequence 16: all
  forty existing topics revised, twelve focused Rust topics added. Existing IDs,
  order and correct-answer positions remain stable. Website lessons, images,
  sitemap and SEO reflect 52 interview topics and 754 Academy lessons/steps.
- Both phone/iPad Simulators passed 39 native checks plus one UI flow, including
  signed update/tamper checks, image decoding and actual offline execution of all
  twelve new worked programs. Course tooling passed 20 tests; website passed 35
  tests, type checking, production build and six public viewport/theme checks.
- The next app-code candidate supplies stable compatibility reason codes, exact
  subjects and manual next steps in the existing preflight sheet and cargo tree.
  Runtime allocation/timeout/trap causality remains open. This candidate is not
  part of signed build 120, which continues waiting for App Review unchanged.
- [Delivery and scope](docs/interview-prep-2026-10-29.md).

## 1.1.3 (120) — explicit local MCP execution, TestFlight

- MCP 0.2.0 adds signed discovery, default-off permission for selected operations,
  local Check/Build/Run/Debug, paged diagnostics/locals, Step/Continue and owned Stop.
  Shared execution accepts standard-library Rust and local modules only; private
  project inputs/packages are excluded. Normal offline Cargo and web modes remain.
- Other participants receive reported output only. Their compiler stays idle;
  reports cannot certify local builds or award learning progress. Grants expire
  and revoke on background/disconnect; source changes stop stale jobs.
- 36 Node and 36 native cases on each device type passed. The registry-installed
  bridge, production website and two Simulator apps passed code, Unicode selections,
  links, Build/Run/Debug and passive output. Both native UI flows retained four tabs.
- Signed 120 is VALID / IN_BETA_TESTING and selected for App Review,
  WAITING_FOR_REVIEW, with manual publication. All 19 store screenshots retained.
  npm, download archive, guide, capability record and site are published.
- Today's original Rust maintainer funding guide has 2082 words, three generated
  illustrations including an infographic, and verified lesson/article links.

## 1.1.3 (119) — Shared source integrity, TestFlight

- Remote room edits retain private local configuration and prepared text sources.
  Shared deletions still apply; over-budget merges fail before replacing source.
- Native GitHub/Gist/Rust Playground origin validation works in JavaScriptCore.
- 26 fresh phone/iPad Simulator cases passed, including real CRDT changes, store
  reopen and editable export. Retains qualified TypeScript/preflight/Rust tools.
- Signed 119 is VALID / IN_BETA_TESTING, selected for App Review WAITING_FOR_REVIEW.
  Public guide/capabilities are updated; MCP setup cards now keep equal height
  on narrow phones too, with six candidate and six public checks.
- At build 119 delivery the separate published bridge was 0.1.1; runtime controls
  were not yet enabled. Build 120 above records their later qualification and delivery.

## 1.1.3 (118) — offline TypeScript and project preflight, TestFlight

- Original TypeScript 5.9.3 and 100 ES/DOM declaration files in a disposable local
  WebKit Worker. Real assignment/argument/property errors, local modules, TSX and
  supported browser tsconfig. Exact Problems navigation; independent Run/Build.
- Explicit npm install/ci retains declared @types, original dependency declarations,
  their normal dependency closure and licenses. Check/Run never download types.
  No Node/Bun process, arbitrary scripts, compiler plugins or backend execution.
- Source/entry/resource/compiler-bound Files preflight; separate Check/Build/Run/
  Debug evidence, early known-profile gates and retryable compiler failures.
  Cargo feature diff, unchanged-revision guard and full original-manifest backup.
- Browser-specific package controls, diagnostic help and explicit optional web
  AI explanation; source changes/backgrounding/Stop discard stale checker work.
- 184 final phone/iPad Simulator checks passed without failures/skips, including
  keyboard and existing semantic import/Apply/Undo/Debug routes. No physical-device
  timing or hard JS heap-cap claim. Signed 118 is VALID / IN_BETA_TESTING and
  selected for App Review, WAITING_FOR_REVIEW. The public guide, original captures,
  notices and capability record are published; the release receipt records delivery.

## 1.1.3 (116) — local Rust semantic tools, TestFlight

- Bundled import-free rust-analyzer Worker, pinned standard-library source and
  prepared dependencies; definitions, scoped references, type/signature lookup,
  receiver-aware completion, import previews and semantic rename.
- Exact revision/ABA guards, full-tree Undo, bounded local dependency reads and
  Stop; unsupported generated-source/proc-macro analysis stays explicit.
- 68 final phone/iPad Simulator cases passed without failures or skips, including
  the full completion/import/apply/Undo UI route and keyboard/Tokio Debug regressions.
  Original captures and source/artifact identities accompany the qualification.
- Signed build 116 is VALID / IN_BETA_TESTING; review selection and public
  delivery are tracked in its release receipt.

## 1.1.3 (115) — offline Atlas and clearer Shared participants

- Optional signed offline Atlas sections, 400 recordings for 600 lesson steps,
  exact values and source hashes. Native stepping, personal copy and return to
  lesson; current edited source runs/debugs independently of the original replay.
  Thirty-four native cases plus the full UI route passed on phone/iPad Simulators.
- Downloadable local MCP bridge, encrypted Shared rooms, revision-checked edits,
  relative selections, expiry, explicit creator-only closure and original notices.
  MCP, Chromium and two actual Simulator editors passed the same collaborative
  flow; all three local compilers/debuggers were exercised. Website/download
  publication is recorded separately. The exact-source signed build 115 reached
  TestFlight and App Review; its receipt records the selected build and metadata.

## Playground MCP 0.1.1 — npm and website

- Published `crabrix-playground-mcp@0.1.1`; registry and website archives match.
  A clean install and the installed official-SDK/production-room/browser-local
  flow passed. Equal-size setup cards and pinned installation instructions were
  verified on mobile/tablet/desktop. Runtime commands remain the eight existing
  room/document tools; client-local execution permissions are a later phase.

## 1.1.3 (114) — native Git, TestFlight and App Review

- Real local Git history in storage independent of editable-project snapshots.
  Status, per-file diff, selected commits, History, previewed Restore and branches.
- Shared revision guards, opaque/hidden-file and executable-mode preservation;
  native terminal and Project settings entry without changing editor geometry.
- GitHub HTTPS clone/fetch, clean fast-forward pull and explicit non-force push;
  private access in repository-scoped device-only Keychain, visible Stop.
- Complete `.crabrixrepo` archives retain real commit IDs, branches, binary files
  and modes; importing creates a new local project. Tokens and package caches
  stay outside exports. Text-project exports keep their existing scope.
- Opaque Git worktree inputs participate in local compiler/cache identity,
  `include_bytes!`, Debug and saved-build evidence. Neither Git metadata nor
  credentials enter the guest filesystem.
- Standard desktop Git interoperability, actual private HTTPS/cancellation,
  and 18 native cases plus four UI scenarios on each phone/iPad Simulator passed.
  Signed build114 is VALID / IN_BETA_TESTING / WAITING_FOR_REVIEW; the public
  guide, capability record and source/license downloads are updated.

## 1.1.3 (113) — TestFlight and App Review

- Real libtest discovery and isolated selected-entry tests, case-sensitive filters,
  explicit unsupported profiles, bounded report, source navigation and Stop.
- Pinned bundled rustfmt for file/project, check mode, exact native Undo/Redo,
  whole-project Undo and revision/Shared budget guards. No network or AI formatter.
- Terminal and existing Project settings integration; no editor/Duo geometry changes.
- Full offline formatter notices and MPL source export.
- Delivered as VALID / IN_BETA_TESTING / WAITING_FOR_REVIEW. Git work is a separate next stage.


## 1.1.3 (111, TestFlight and App Review) — 2026-10-28

- Preserve supported hidden source/config files and round-trip 2,048 editable files through saved projects, packages and ZIPs. Detect missing snapshot files with format-3 inventories; retain legacy originals during migration.
- Show save outcomes, retry failed writes and export a current-file rescue or raw saved snapshots. Keep oversized text in the open editor and unreadable saved projects visible.
- Serialize saves, reject stale completion effects and bind current build history to source/compiler identities.
- Separate compile-only `cargo build` from Run, including selected rlib entries. Preserve bounded supported build scripts as compile-time work.
- Fix Debug generated names and owned-value/macros/formatting cases; reject unresolved resource-macro scopes explicitly.
- Qualify 68 native host cases, phone/tablet UI scenarios with documented reruns, 32 real browser compiler comparisons and eight safe unsupported cases; retain keyboard/dock geometry. [Evidence](docs/project-reliability-2026-10-28.md).
- Publish the first roadmap delivery to Internal QA and submit signed build 111 for manual App Store publication. Test/Format, Git and MCP remain separate later deliveries.

## 1.1.3 (110, TestFlight and App Review) — 2026-10-28

- Fix local Debug for the built-in Rust + Web generator and literal `include_str!` / `include_bytes!` resources. Preserve original Rust source when included as data, without changing the editable project.
- Restore single-tap breakpoint placement before Debug on compact screens by removing a redundant invisible swipe overlay. The existing Files edge-swipe gesture and editor geometry are retained.
- Include local breakpoints, stepping, active async poll frames and bounded String, Vec and concrete structure previews. Verify the actual offline Tokio current-thread path.
- Keep guest Playground sharing, live source/cursor/selection exchange, one-hour defaults, browser npm preparation and local execution. The website receives the same resource fix.
- Verify the exact generator, breakpoint, step and generated JavaScript on iPhone and iPad Simulators, plus real browser compiler parity and offline UI execution. Publish to TestFlight Internal QA and submit build 110 for manual App Store release. [Evidence](docs/app-store/release-1.1.3-build110.json).

## 1.1.2 (99, TestFlight and App Review) — 2026-10-26

- Align Settings/Learn card widths and center iPad lesson progress, navigation and Quick Practice headers. Native UI checks passed for iPhone portrait and iPad portrait/landscape with current Rust Basics content.
- Keep every dock tab above the keyboard when switching Code to Terminal with the keyboard open; restore Code helpers after Hide and refocus. Thirteen focused native editor/terminal simulator tests passed.
- Refine the retained gold appearance as Amber Circuit and add a separate midnight-blue, red and cyan Cyberpunk palette.
- Improve Learn header/action/lesson/code contrast and provide compact phone, iPad and Large Text theme selection. Twenty focused tests passed.
- Add shared file-type icons for Rust and web sources, package manifests, configs and lock files in the tree, open-file label and file menu.
- Restore full terminal height after hiding the keyboard; switch the same control between Hide and Show, including the existing Duo terminal control.
- Keep Terminal entry focused and cancel stale focus requests after dismissal. Preserve fold geometry, code helpers and dock heights.
- Share the plain Close icon across custom sheets and prominent Save across project metadata editors. Keep project names unique and adapt the terminal prompt to available width.
- Include the offline HTML/CSS/JavaScript web lab, package download progress, bounded standard-library build scripts, arm64 interpreter improvements and the 2,048-package resolver ceiling.
- Verify thirteen keyboard/editor regression tests and the earlier twenty appearance checks; inspect component renders, archive manually in Xcode Cloud and replace the previous review submission. Experimental native compiler and procedural-macro candidates remain separate.

## 1.1.1 (68, TestFlight and App Review) — 2026-10-16

- Show compiler, Cargo preparation and sandbox build failures in Problems, including errors without a source location.
- Keep program output separate from diagnostics, without a duplicate Run button or status/error card.
- Identify the current project above the editor; restore iPad Check and Run beside search.
- Fit Arrange Code into the screen with native reorder handles and no nested scrolling.
- Repair the reported weather-station Cargo files without changing its Rust source.
- Preserve build 60’s Term Train, unlock, progress, Academy and Duo behavior.
- Refresh all 19 Store screenshots and synchronized website/README copies; submit the main page and two search-oriented custom product pages.
- Publish canonical/social metadata and structured data across 763 public website pages while preserving free-account Academy access.

## 1.1.1 (60, TestFlight) — 2026-10-15

- Connect Term Train cards at their inner dots, with a curve that stays between the columns instead of crossing the text.
- Retry optional Face ID/device-passcode protection after a system interruption or a queued prompt losing activation. Keep explicit cancellation manual, reject stale background results, and prevent automatic prompt loops.
- Verify all eleven focused interaction tests on both iPhone and iPad simulators, then archive manually in Xcode Cloud with SDK 27.1 for Duo support.

## 1.1 (36 in Xcode Cloud; source build 26) — 2026-10-08

- Bring the Duo editor header in line with My Projects: project name and in-file search stay visible without the old top tabs and close button. Keep the Code, Problems, Output, and Terminal tabs aligned above the keyboard in laptop and landscape layouts.
- Keep the terminal input focused when its tab opens, add a visible keyboard dismiss control, and show a clearer result for completed, empty, stopped, and failed runs.
- Add in-file search to the iPad editor header. Refresh iPhone, iPad, and Duo captures for the website, README, and App Store listing.

## 1.1 (24) — 2026-10-07

- Refresh the release build, App Store screenshots, documentation, and reviewer guidance for the 1.1 candidate. No app behavior changes from build 23.

## 1.1 (23) — 2026-10-05

- Map all 37 five-tier local achievement ladders to Game Center progress while retaining the ten earlier individual milestones. Game Center remains optional and off by default.

## 1.1 (22) — 2026-10-05

- Add an off-by-default Game Center switch to Profile. When enabled, the local rating can appear on Apple's leaderboard and ten selected milestones sync to Apple achievements.
- Keep local rating, course progress, projects, and achievements working when Game Center is off or unavailable. Changing the Apple player invalidates the submission cache.
- Include the Game Center entitlement in Release, configure its leaderboard and achievements for the existing Bundle ID, and refresh the privacy and tester documentation.

## 1.1 (21) — 2026-10-05

- Add a parser-only Cargo feature profile when `syn`, `quote`, or `proc-macro2` is selected from the package catalog. The explicit manifest setting avoids the host-only `proc_macro` dependency on iPhone.
- Offer a one-tap repair for existing plain `syn` dependencies. Block incompatible package graphs before invoking rustc and show a readable dependency error in Output.
- Verify `syn 3.0.6` and its four-crate graph with a real bundled compiler Run on the iOS Simulator.
- Keep the learner on step 2 after either quick-check answer and scroll to the feedback or hint. Add a compact rating and achievements link in the lesson header.
- Let project folders create nested Rust files, text files, and module folders from their own visible add menu. Reject file and folder path collisions.

## 1.1 (20) — 2026-10-03

- Show the full project-specific guide on each of the 46 Code Examples pages before the source preview. Four examples include original local diagrams with captions and alternative text.
- Offer newer signed Examples content from the installed Examples card when available; existing editable project copies remain separate from downloaded course material.
- Add the Ferris guide to the App Store screenshot set. The signed build 20 IPA and public CoursePack identities are recorded in the [release manifest](docs/releases/1.1-build20.json).

## 1.1 (19) — 2026-10-03

- Open installed courses and Code Examples from the card body. Swipe left or use the options menu to remove a downloaded pack after confirmation; progress and copied projects stay local.
- Replace the Academy's generic course symbols with original illustrated icons, and give Cyberpunk a darker amber-accented palette and angular panels.
- Make the project manifest summary open `Cargo.toml`, and shorten the New Project import button to Files while keeping iCloud Drive available through the system picker.

## 1.1 (18) — 2026-10-03

- Present the separately downloadable Code Examples pack as a path of 46 open examples. Each example has a short description, source preview, and Open in Code action. Examples do not have lesson answers, scores, or unlock steps.
- Keep the Projects, Learn, and Settings navigation visible on the path and example pages.

## 1.1 (17) — 2026-10-03

- Added the separate signed Examples CoursePack with 46 Rust projects and individual README files.
- Preserved editable project copies and progress when a downloaded pack is removed.

See [release manifests](docs/releases/) and [validation](docs/VALIDATION.md) for exact build identities and observed checks.
