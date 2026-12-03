# Cargo lab harness (`cargo-harness-v1`) — QA-01

Until 1.2.2 a Cargo lab (`evidence.kind: "compilerRun"`) passed when the edited project ran and its stdout contained a marker such as `tokio-producer-consumer-lab: ok`. The assertions that guarded that line live in the learner's own `src/main.rs`. Deleting them and printing the marker therefore passed. From Crabrix 1.2.3, a lab can carry an app-private check that the learner cannot edit, silence or imitate.

## Pack format

A Cargo lab's check gains a `harness` object inside `evidence`:

```json
{
  "evidence": {
    "kind": "compilerRun",
    "expectedOutput": { "kind": "contains", "value": "tokio-producer-consumer-lab: ok" },
    "requiresSourceChange": true,
    "requiredFiles": ["Cargo.toml", "Cargo.lock", "src/main.rs"],
    "harness": {
      "source": "<Rust source of src/crabrix_check.rs>",
      "verdict": "tokio-producer-consumer-lab: verified"
    }
  }
}
```

- A course with harnessed labs lists `cargo-harness-v1` in `requiredCapabilities`. Its `minimumAppVersion` is `1.2.3`. Older apps keep the previous pack.
- `verdict` is one line: no quote, backslash, brace or newline. `source` must contain the statement `println!("<verdict>");` exactly once, as its last output.
- When a harness is present it is the authority. `expectedOutput` is kept for display, and a learner who removes their own marker line still passes if the harness passes.

## What the app compiles for a graded Run

Only a lesson Run in the lesson's project is transformed. Test, Check, Build, Debug and the terminal's `cargo run` use the learner's files unchanged. The learner's files are never modified; the app changes a private copy.

1. Take the learner's `src/main.rs`. It must contain exactly one line that starts at column 0 with `fn main()`, optionally followed by `-> <type>`, then `{` on the same line. Otherwise the attempt fails with "Keep the lab's `fn main()` in src/main.rs."
2. Rename that function to `__crabrix_learner_main` and put `#[allow(dead_code)]` on the line above it.
3. Insert `mod crabrix_check;` after the leading block of blank lines, `//` comments and `#![…]` inner attributes, before the learner's own items. A `macro_rules!` that redefines `assert!` later in the file is then out of the check's textual scope. Harnesses still write every macro as a full path (`::std::assert_eq!`) as a second defence. Append:

   ```rust

   fn main() {
       let _ = __crabrix_learner_main();
       crabrix_check::run();
   }
   ```

   The learner's `main` runs first, so Run still shows their output and their own assertions. The harness runs afterwards.
4. Add `src/crabrix_check.rs` with the harness source. In it, `println!("<verdict>");` is rewritten to `println!("<verdict> <nonce>");`. The nonce is a fresh random 32-hex-digit token for each attempt (`LessonHarnessNonce`).
5. Run. The attempt passes only if all of the following hold:
   - the process succeeds;
   - stdout ends with `"<verdict> <nonce>\n"`;
   - the source differs from the starter (`requiresSourceChange`);
   - the required files exist.

   The nonce is removed from the output the learner sees.

## Writing a harness

- Start with `use super::*;` and expose `pub fn run()`. It is a child module of the learner's crate, so it can call private items.
- Call the lab's functions and types directly and check the behaviour the lesson promises. Examples: every accepted message is delivered; the queue bound holds; shutdown returns; a router answers 200/404/409 with the right bodies; state changes.
- Do not trust anything the learner's `main` printed or computed.
- Write every macro as a full path (`::std::assert!(…, "crabrix check: <what is wrong>")`, `::std::panic!("crabrix check: …")`); only the verdict `println!` stays plain. The app shows the first `crabrix check:` line from stderr.
- Never wait forever. Bound every wait with the watchdog patterns the labs already use.
- Stay inside the lab's device profile: the same crates, features and lockfile. Add no new dependencies.
- Print the verdict exactly once, last.

## What verification must show for each harnessed lab

For each of the following, native and `wasm32-wasip1`:

- The reference solution passes with the transform applied.
- The unchanged starter fails.
- Every mutant (plausible wrong solution) fails.
- **Marker forgery fails**: the starter or a mutant whose `main` only prints the old marker (`println!("<id>: ok")`), with all assertions removed.
- **Assertion removal fails**: a mutant with the learner's assertions deleted from `main`.
- **Macro shadowing fails**: a wrong solution that redefines `assert!`, `assert_eq!`, `assert_ne!` and `panic!` with `macro_rules!`.
- **Early exit fails**: a solution whose `main` prints the verdict text and calls `std::process::exit(0)`. The verdict carries no nonce, and the harness never runs.
- A reference whose own marker line is deleted still passes.
