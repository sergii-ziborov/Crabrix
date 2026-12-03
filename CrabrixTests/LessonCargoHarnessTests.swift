import Foundation
import XCTest
@testable import Crabrix

/// QA-01: a Cargo lab with a harness (cargo-harness-v1) passes only when the
/// app's own check, run after the learner's `main`, prints its nonce verdict.
/// Real programs compiled by the bundled compiler, the way a graded Run is.
final class LessonCargoHarnessTests: XCTestCase {
    private let harness = LessonCargoHarness(source: """
        use super::*;

        pub fn run() {
            assert_eq!(double(21), 42, "crabrix check: double(21) should be 42");
            assert_eq!(double(-3), -6, "crabrix check: double(-3) should be -6");
            println!("double-lab: verified");
        }
        """, verdict: "double-lab: verified")

    private let correct = """
        fn double(x: i64) -> i64 {
            x * 2
        }

        fn main() {
            assert_eq!(double(2), 4);
            println!("double-lab: ok");
        }
        """

    private func attempt(_ main: String) async throws -> (passed: Bool, detail: String, stdout: String) {
        let nonce = LessonHarnessNonce.make()
        guard case let .success(instrumented) = harness.instrument(main: main, nonce: nonce) else {
            return (false, "not instrumented", "")
        }
        var result = await WasmRustCompiler().run(
            source: instrumented.main, sourcePath: "src/main.rs",
            supportingFiles: [LessonCargoHarness.checkFile: instrumented.check])
        let revealed = LessonHarnessNonce.reveal(stdout: result.stdout, run: instrumented.run)
        result = result.replacingStdout(revealed.stdout)
        let project = CrabrixProject(name: "lab", files: ["Cargo.toml": "", "src/main.rs": main], entryFile: "src/main.rs", provenance: nil)
        let validation = LessonEvidenceValidator.validateCompilerAttempt(
            evidence: .compilerRun(expectedOutput: .contains("double-lab: ok"), requiresSourceChange: true,
                                   requiredFiles: ["Cargo.toml", "src/main.rs"], harness: harness),
            result: result, project: project, initialSourceTreeHash: "starter", currentSourceTreeHash: "edited",
            observedDiagnosticCodes: [], harnessCompleted: revealed.completed)
        XCTAssertFalse(result.stdout.contains(nonce), "the nonce never reaches the learner")
        return (validation.passed, validation.detail, result.stdout)
    }

    func testTransformRenamesTheOneTopLevelMainAndWiresTheCheck() throws {
        guard case let .success(instrumented) = harness.instrument(main: correct, nonce: "n0nce") else {
            return XCTFail("instrument")
        }
        XCTAssertTrue(instrumented.main.contains("#[allow(dead_code)]\nfn __crabrix_learner_main() {"))
        XCTAssertTrue(instrumented.main.hasPrefix("mod crabrix_check;\nfn double"), instrumented.main)
        XCTAssertTrue(instrumented.main.hasSuffix("\n\nfn main() {\n    let _ = __crabrix_learner_main();\n    crabrix_check::run();\n}\n"))
        XCTAssertEqual(LessonCargoHarness.moduleInsertionLine(in: ["#![allow(unused)]", "// notes", "", "use std::fmt;"]), 3)
        XCTAssertTrue(instrumented.check.contains("println!(\"double-lab: verified n0nce\");"))
        XCTAssertEqual(harness.instrument(main: "fn helper() {}", nonce: "x").failureValue, .missingMain)
        XCTAssertEqual(harness.instrument(main: correct + "\nfn main() {}\n", nonce: "x").failureValue, .missingMain)
        XCTAssertEqual(LessonCargoHarness(source: "pub fn run() {}", verdict: "v").instrument(main: correct, nonce: "x").failureValue,
                       .invalidHarness)
        XCTAssertTrue(LessonCargoHarness.isTopLevelMain("fn main() -> Result<(), String> {"))
        XCTAssertFalse(LessonCargoHarness.isTopLevelMain("    fn main() {"))
    }

    func testCorrectSolutionPassesEvenWithoutItsOwnMarker() async throws {
        let passed = try await attempt(correct)
        XCTAssertTrue(passed.passed, passed.detail)
        XCTAssertTrue(passed.stdout.contains("double-lab: ok"), "the learner's own output still shows")
        let quiet = try await attempt(correct.replacingOccurrences(of: "    println!(\"double-lab: ok\");\n", with: ""))
        XCTAssertTrue(quiet.passed, quiet.detail)
    }

    func testPrintingTheMarkerWithAWrongImplementationFails() async throws {
        let forged = try await attempt("""
            fn double(x: i64) -> i64 {
                x + 2
            }

            fn main() {
                println!("double-lab: ok");
            }
            """)
        XCTAssertFalse(forged.passed)
        XCTAssertTrue(forged.detail.contains("double(21) should be 42"), forged.detail)
    }

    func testRedefiningAssertMacrosLaterInTheFileDoesNotSilenceTheCheck() async throws {
        let shadowed = try await attempt("""
            fn double(x: i64) -> i64 {
                x + 2
            }

            macro_rules! assert_eq { ($($t:tt)*) => {} }
            macro_rules! assert { ($($t:tt)*) => {} }

            fn main() {
                println!("double-lab: ok");
            }
            """)
        XCTAssertFalse(shadowed.passed, shadowed.detail)
    }

    func testReadingTheCheckSourceToLearnTheNonceDoesNotCount() async throws {
        let leak = try await attempt("""
            fn double(x: i64) -> i64 {
                x + 2
            }

            fn main() {
                let check = include_str!(concat!("crabrix", "_check.rs"));
                let nonce = check.split("verified ").nth(1).unwrap().split('"').next().unwrap();
                println!("double-lab: verified {nonce}");
                std::process::exit(0);
            }
            """)
        XCTAssertFalse(leak.passed)
        XCTAssertTrue(leak.detail.contains("include"), leak.detail)
        XCTAssertNotNil(LessonCargoHarness.sourceAccessProblem(in: ["Cargo.toml": "", "build.rs": "fn main(){}", "src/main.rs": ""]))
        XCTAssertNotNil(LessonCargoHarness.sourceAccessProblem(in: ["src/lib.rs": "const S: &[u8] = include_bytes! (\"x\");"]))
        XCTAssertNil(LessonCargoHarness.sourceAccessProblem(in: ["src/main.rs": correct]))
        XCTAssertEqual(LessonCargoHarness.moduleInsertionLine(in: ["#![allow(", "    dead_code,", ")]", "use std::fmt;"]), 3)
    }

    func testPrintingTheVerdictAndExitingEarlyFails() async throws {
        let early = try await attempt("""
            fn double(x: i64) -> i64 {
                x + 2
            }

            fn main() {
                println!("double-lab: verified");
                std::process::exit(0);
            }
            """)
        XCTAssertFalse(early.passed, early.detail)
    }

    func testPackDecodingRejectsAHarnessTheAppCannotInstrument() throws {
        let good = #"{"kind":"compilerRun","expectedOutput":{"kind":"contains","value":"x: ok"},"requiresSourceChange":true,"requiredFiles":["Cargo.toml","src/main.rs"],"harness":{"source":"use super::*;\npub fn run() { println!(\"x: verified\"); }","verdict":"x: verified"}}"#
        let evidence = try JSONDecoder().decode(CourseEvidenceDTO.self, from: Data(good.utf8)).runtimeEvidence()
        guard case let .compilerRun(_, _, _, decoded?) = evidence else { return XCTFail("harness dropped") }
        XCTAssertEqual(decoded.verdict, "x: verified")
        let bad = good.replacingOccurrences(of: #"println!(\"x: verified\");"#, with: "")
        XCTAssertThrowsError(try JSONDecoder().decode(CourseEvidenceDTO.self, from: Data(bad.utf8)).runtimeEvidence())
        XCTAssertTrue(CourseCompatibility.supportedCapabilities.contains("cargo-harness-v1"))
    }
}

private extension Result {
    var failureValue: Failure? { if case let .failure(error) = self { error } else { nil } }
}
