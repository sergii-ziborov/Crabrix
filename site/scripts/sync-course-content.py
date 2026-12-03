#!/usr/bin/env python3
"""Pin the public Crabrix CoursePack authoring corpus for the free web Learn pages."""

import argparse
import json
import shutil
import struct
import zipfile
import subprocess
from pathlib import Path


SITE = Path(__file__).resolve().parents[1]
# Learning courses: every course in the app's active catalog except the Examples package.
# tests/catalog-consistency.test.mjs fails when the app catalog has a course missing here.
COURSE_IDS = ("basics", "ownership", "projects", "concurrency", "interview", "systems", "algorithms",
              "tokio", "sqlite", "axum")
# "Rust for … developers" courses, synced when the source checkout has them.
BRIDGE_COURSE_IDS = ("rust-for-c-developers", "rust-for-nodejs-developers")
# Not a course: a gallery of editable projects, published as content/academy-examples.json.
EXAMPLES_PACKAGE_ID = "examples"
ATLAS_COURSE_ID = "algorithms"
ATLAS_STEPS_PER_PATTERN = 3
# Check kinds the app grades by compiling and running the learner's code: a Cargo lab run, an
# exact-output Rust challenge or a compiler-diagnostic repair. The other kind, "reasoning", is
# an answered question. Only the count is published; checks themselves are never exported.
CODE_CHECK_KINDS = {"compilerRun", "algorithmChallenge", "repair"}
# Site-side additions to the course repository's academy/learning-paths.json, until
# academy/build_paths.py includes the Tokio, SQLite and Axum courses. A course already in a
# path is left alone, so this becomes a no-op once the course repository adds it.
PATH_EXTENSIONS = {
    "async-rust": {
        "courses": ("tokio",), "before": "interview",
        "description": "Futures and runtimes, join and select, pinning, cancellation safety, blocking, task "
                       "ownership, backpressure and graceful shutdown, then Tokio in practice: bounded queues, "
                       "shared state, worker pools and stuck-task debugging, with interview questions to check "
                       "understanding.",
    },
    "rust-backend": {
        "courses": ("tokio", "sqlite", "axum"), "before": None,
        "description": "Errors with context, validated data, a CLI contract, HTTP routing and JSON, SQL with "
                       "transactions, diagnostics and a repeatable release, then async task ownership and "
                       "backpressure. Then the three backend courses: Tokio in practice, SQLite for your app "
                       "and Axum routers, state and extractors.",
    },
}


def read_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def extend_learning_paths(document: dict, courses: dict[str, dict]) -> dict:
    """Apply PATH_EXTENSIONS: append whole courses, in unit order, without repeating a lesson."""
    for path in document["paths"]:
        extension = PATH_EXTENSIONS.get(path["id"])
        if not extension:
            continue
        present = {step["courseId"] for step in path["steps"]}
        missing = [course_id for course_id in extension["courses"] if course_id not in present]
        if not missing:
            continue
        seen = {(step["courseId"], step["lessonId"]) for step in path["steps"]}
        added = [{"courseId": course_id, "lessonId": lesson["id"]}
                 for course_id in missing
                 for unit in courses[course_id]["units"] for lesson in unit["lessons"]
                 if (course_id, lesson["id"]) not in seen]
        steps = path["steps"]
        at = next((index for index, step in enumerate(steps) if step["courseId"] == extension["before"]), len(steps))
        path["steps"] = steps[:at] + added + steps[at:]
        path["description"] = extension["description"]
    return document


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="checkout of sergii-ziborov/crabrix-courses")
    args = parser.parse_args()
    source = args.source.resolve()
    if not (source / "CONTENT-LICENSE.md").is_file():
        parser.error("source is not the Crabrix course repository")

    companion = source / "courses/projects/projects/route-git-review/companion"
    if companion.is_dir():
        destination = SITE / "public/examples/task-ledger-route.zip"
        destination.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(destination, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
            for path in sorted(companion.rglob("*")):
                if not path.is_file():
                    continue
                info = zipfile.ZipInfo(path.relative_to(companion).as_posix(), (1980, 1, 1, 0, 0, 0))
                info.compress_type = zipfile.ZIP_DEFLATED
                info.external_attr = 0o100644 << 16
                archive.writestr(info, path.read_bytes())

    courses = []
    bridges = tuple(course_id for course_id in BRIDGE_COURSE_IDS
                    if (source / "courses" / course_id / "course.json").is_file())
    # A course added to the course repository must be added here too (or named as not a course).
    authored = {path.parent.name for path in (source / "courses").glob("*/course.json")}
    unsynced = sorted(authored - set(COURSE_IDS) - set(BRIDGE_COURSE_IDS) - {EXAMPLES_PACKAGE_ID})
    if unsynced:
        raise ValueError(f"courses in the source checkout that this script does not publish: {unsynced}")
    code_checked = {}
    for course_id in COURSE_IDS + bridges:
        folder = source / "courses" / course_id
        course = read_json(folder / "course.json")
        units = []
        for unit_id in course["unitIDs"]:
            unit = read_json(folder / "units" / f"{unit_id}.json")
            lessons = [read_json(folder / "lessons" / f"{lesson_id}.json")
                       for lesson_id in unit["lessonIDs"]]
            if any(lesson["parentID"] != unit_id for lesson in lessons):
                raise ValueError(f"lesson parent mismatch in {course_id}/{unit_id}")
            for lesson in lessons:
                check = folder / "checks" / f"{lesson['id']}.json"
                if not check.is_file():
                    raise ValueError(f"missing check for {course_id}/{lesson['id']}")
                if read_json(check).get("evidence", {}).get("kind") in CODE_CHECK_KINDS:
                    code_checked[course_id] = code_checked.get(course_id, 0) + 1
                project = folder / 'projects' / lesson['id']
                for resource in lesson.get('resources', []):
                    if resource.get('url') == 'https://crabrix.com/examples/task-ledger-route.zip':
                        resource['url'] = '/examples/task-ledger-route.zip'

                if course_id == 'projects' and lesson['id'] in {
                    'public-api-compatibility', 'msrv-verification', 'feature-compatibility-matrix'
                }:
                    # Complete worked programs, qualified in the local WASM engine.
                    # The separate grading solution/harness is not exported.
                    files = {'main.rs': lesson['writing']['exampleCode']}
                    if lesson['id'] == 'feature-compatibility-matrix':
                        files['Cargo.toml'] = ('[package]\nname="feature-compatibility-matrix"\n'
                            'version="0.1.0"\nedition="2021"\n[features]\n'
                            'default=["details","trace"]\ndetails=[]\ntrace=[]\n')
                    lesson['playgroundProject'] = {
                        'schemaVersion': 1, 'name': lesson['id'], 'entryFile': 'main.rs',
                        'edition': '2021', 'files': files,
                    }
                if course_id == 'projects' and lesson['id'].startswith('route-'):
                    # Readings are complete std-only demonstrations. SQL readings
                    # print their statement; native private labs execute SQLite.
                    lesson['playgroundProject'] = {
                        'schemaVersion': 1, 'name': lesson['id'], 'entryFile': 'main.rs',
                        'edition': '2024', 'files': {'main.rs': lesson['writing']['exampleCode']},
                    }
                # Only the explicitly qualified Cargo demonstrations launch in
                # Playground. Grading harnesses/checks are never exported here.
                if lesson['id'] in {'serde-roundtrip-validation', 'joinset-task-ownership',
                                    'semaphore-backpressure', 'graceful-shutdown-protocol', 'async-runtime'}:
                    metadata = read_json(project / 'project.json')
                    names = ['Cargo.toml', 'Cargo.lock', 'src/main.rs']
                    lesson['playgroundProject'] = {
                        'schemaVersion': 1, 'name': metadata['name'],
                        'entryFile': metadata['entryFile'], 'edition': '2024',
                        'files': {name: (project / name).read_text(encoding='utf-8') for name in names},
                    }
                illustration = lesson.get("illustration")
                if illustration is None:
                    continue
                expected = illustration.get("path")
                allowed = {f"media/{lesson['id']}.png"}
                if course_id == "algorithms":
                    allowed.update({f"media/{unit_id}-{variant}.png" for variant in ("a", "b")})
                if expected not in allowed or not illustration.get("alt"):
                    raise ValueError(f"invalid lesson illustration in {course_id}/{lesson['id']}")
                source_image = folder / expected
                if not source_image.is_file():
                    raise ValueError(f"missing lesson illustration: {source_image}")
                with source_image.open('rb') as image:
                    header = image.read(24)
                if header[:8] != b'\x89PNG\r\n\x1a\n' or header[12:16] != b'IHDR':
                    raise ValueError(f"invalid PNG dimensions: {source_image}")
                width, height = struct.unpack('>II', header[16:24])
                if not width or not height:
                    raise ValueError(f"empty lesson illustration: {source_image}")
                illustration.update(width=width, height=height)
                destination_image = SITE / "content" / "learn-media" / course_id / Path(expected).name
                destination_image.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(source_image, destination_image)
            units.append({**unit, "lessons": lessons})
        courses.append({**course, "units": units})

    courses.sort(key=lambda course: course["order"])
    counts = {course["id"]: sum(len(unit["lessons"]) for unit in course["units"])
              for course in courses}
    atlas = next(course for course in courses if course["id"] == ATLAS_COURSE_ID)
    patterns = {lesson["algorithm"]["patternID"] for unit in atlas["units"] for lesson in unit["lessons"]}
    if (counts[ATLAS_COURSE_ID] != 600 or len(patterns) * ATLAS_STEPS_PER_PATTERN != counts[ATLAS_COURSE_ID]
            or any(count <= 0 for count in counts.values())):
        raise ValueError(f"unexpected lesson counts: {counts}, {len(patterns)} Atlas patterns")
    commit = subprocess.check_output(("git", "-C", str(source), "rev-parse", "HEAD"), text=True).strip()
    ref = subprocess.check_output(("git", "-C", str(source), "rev-parse", "--abbrev-ref", "HEAD"), text=True).strip()
    examples_package = read_json(source / "courses" / EXAMPLES_PACKAGE_ID / "course.json")
    # Count definitions: lib/catalog-counts.ts, which every page and the Academy API use.
    payload = {
        "source": "https://github.com/sergii-ziborov/crabrix-courses",
        "sourceCommit": commit,
        **({"sourceRef": ref} if ref != "HEAD" else {}),
        # The Academy API's catalogVersion: changes whenever the published corpus does.
        "catalogVersion": commit[:12],
        "courseCount": len(courses),
        "lessonCount": sum(counts.values()),
        "rustLessonCount": sum(counts.values()) - counts[ATLAS_COURSE_ID],
        "atlas": {
            "courseId": ATLAS_COURSE_ID,
            "methodCount": len(atlas["units"]),
            "patternCount": len(patterns),
            "stepsPerPattern": ATLAS_STEPS_PER_PATTERN,
            "stepCount": counts[ATLAS_COURSE_ID],
        },
        "codeCheckedPracticeCount": sum(code_checked.values()),
        "rustCodeCheckedPracticeCount": sum(code_checked.values()) - code_checked.get(ATLAS_COURSE_ID, 0),
        # The Examples package ships in the app catalog next to the courses, but it is not a course
        # and has no lessons: its projects are in content/academy-examples.json.
        "examplesPackage": {"id": EXAMPLES_PACKAGE_ID, "title": examples_package["title"],
                            "contentVersion": examples_package["contentVersion"]},
        "courses": courses,
    }
    # AI teaching metadata (not part of any CoursePack) and the Examples library for the
    # public, read-only Academy API.
    academy = source / "academy"
    if (academy / "learning-paths.json").is_file():
        paths = extend_learning_paths(read_json(academy / "learning-paths.json"),
                                      {course["id"]: course for course in courses})
        (SITE / "content" / "academy-paths.json").write_text(
            json.dumps(paths, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        shutil.copyfile(academy / "teaching-contract.md", SITE / "content" / "academy-teaching-contract.md")
    # Playground practice copies (qualified with rustc in crabrix-courses) and the portable
    # AI Learning State schema. Neither is part of a CoursePack.
    for name, target in (("practice-starters.json", "academy-practice-starters.json"),
                         ("learning-state.schema.json", "academy-learning-state.schema.json")):
        if (academy / name).is_file():
            shutil.copyfile(academy / name, SITE / "content" / target)
    gallery = source / "courses" / EXAMPLES_PACKAGE_ID / "library-projects"
    examples = []
    for project_root in sorted(path for path in gallery.iterdir() if path.is_dir()):
        metadata = read_json(project_root / "project.json")
        files = {}
        for path in sorted(project_root.rglob("*")):
            relative = path.relative_to(project_root).as_posix()
            if path.is_file() and relative not in {"project.json", "README.md"} and path.stat().st_size <= 65536:
                files[relative] = path.read_text(encoding="utf-8")
        examples.append({
            "id": metadata["id"], "title": metadata["title"], "detail": metadata["detail"],
            "difficulty": metadata["difficulty"], "category": metadata["category"],
            "concepts": metadata["concepts"], "order": metadata["order"],
            "entryFile": metadata["project"]["entryFile"],
            "readme": (project_root / "README.md").read_text(encoding="utf-8"), "files": files,
        })
    examples.sort(key=lambda example: example["order"])
    payload["examplesPackage"]["projectCount"] = len(examples)
    (SITE / "content" / "academy-examples.json").write_text(
        json.dumps({"schemaVersion": 1, "examples": examples}, ensure_ascii=False, separators=(",", ":")) + "\n",
        encoding="utf-8")

    destination = SITE / "content" / "courses.json"
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text(json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{destination}: {len(courses)} courses, {payload['rustLessonCount']} Rust lessons + "
          f"{payload['atlas']['stepCount']} Atlas steps, {payload['codeCheckedPracticeCount']} code-checked "
          f"practices, {len(examples)} examples, source {commit} ({ref})")


if __name__ == "__main__":
    main()
