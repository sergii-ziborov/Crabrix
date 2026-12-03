import Foundation
import XCTest
@testable import Crabrix

/// SQLite for Your App 1.1.0 on the app's own runtime: every graded lab runs with
/// the bundled Rust compiler against the device's SQLite through the SQL host,
/// including its authorizer. The reference passes; each starter and every wrong
/// solution fails. Fixture: `CompilerCandidate/SQLiteCourse.json`, generated from
/// crabrix-courses `courses/sqlite/checks` and `editorial/.../sqlite/{solutions,wrong}`.
final class SQLiteCourseLabTests: XCTestCase {
    struct Fixture: Decodable {
        let contentVersion: String
        let labs: [Lab]
        struct Lab: Decodable {
            let id: String; let harness: String; let expectedOutput: String
            let reference: String; let starter: String; let mutants: [String]
        }
    }

    func testEveryGradedLabPassesItsReferenceAndRejectsStarterAndWrongSolutions() async throws {
        let root = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "CompilerCandidate", withExtension: nil))
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: root.appending(path: "SQLiteCourse.json")))
        XCTAssertEqual(fixture.contentVersion, "1.1.0")
        XCTAssertEqual(fixture.labs.count, 11)

        var modules: [String] = []
        var cases: [(name: String, passes: Bool, run: LessonHarnessNonce.Run)] = []
        for lab in fixture.labs {
            let solutions = [(lab.reference, true, "reference"), (lab.starter, false, "starter")]
                + lab.mutants.enumerated().map { ($1, false, "wrong \($0 + 1)") }
            for (solution, passes, label) in solutions {
                let nonce = try XCTUnwrap(LessonHarnessNonce.instrument(verificationSource: lab.harness,
                    expectedOutput: lab.expectedOutput, nonce: "sqlite-course-\(modules.count)"))
                let harness = nonce.source
                    .replacingOccurrences(of: "mod solution;", with: "mod solution {\n" + solution + "\n}")
                    .replacingOccurrences(of: "fn main()", with: "pub fn verify()")
                modules.append("mod lab_\(modules.count) {\n" + harness + "\n}")
                cases.append(("\(lab.id) \(label)", passes, nonce.run))
            }
        }
        let arms = modules.indices.map { "\($0) => lab_\($0)::verify()," }.joined()
        let source = "#![allow(dead_code, unused)]\n" + modules.joined(separator: "\n")
            + "\nfn main(){ match std::env::args().nth(1).unwrap().parse::<usize>().unwrap(){" + arms + "_ => panic!(\"case\")}}"

        let compiler = WasmRustCompiler()
        for (index, item) in cases.enumerated() {
            let result = await compiler.run(source: source,
                input: .init(arguments: [String(index)], database: try ProjectSQLDatabase()))
            XCTAssertEqual(result.phase, .run, item.name + result.stderr + result.detail)
            let completed = result.succeeded && LessonHarnessNonce.reveal(stdout: result.stdout, run: item.run).completed
            XCTAssertEqual(completed, item.passes, item.name + "\n" + result.stdout + result.stderr + result.detail)
        }
    }
}
