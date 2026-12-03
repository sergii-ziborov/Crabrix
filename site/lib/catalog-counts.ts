import type { CourseSnapshot } from "./courses";

/**
 * The numbers the site, the App Store copy and the Academy API publish, all computed from
 * content/courses.json so no page carries its own copy. Definitions:
 *
 * - courses: learning courses in the published snapshot, the Algorithm Atlas and the two
 *   "Rust for … developers" courses included. The Examples package is not a course.
 * - rustCourses: courses other than the Algorithm Atlas.
 * - rustLessons: lessons in those courses.
 * - atlasPatterns × stepsPerPattern = atlasSteps: each Atlas pattern has three steps
 *   (a mental model, when it applies, a Rust challenge), grouped in atlasMethods chapters.
 * - lessonsAndSteps: rustLessons + atlasSteps, every lesson page on the site.
 * - codeCheckedPractices: lessons and Atlas steps whose exercise the app checks by compiling
 *   and running the learner's code: a Cargo lab run, an exact-output Rust challenge or a
 *   compiler-diagnostic repair (check kinds in the course repository's checks/). The rest end
 *   with a checked question. Atlas contributes one Rust challenge per pattern.
 * - examples: editable projects in the separate Examples package.
 */
export type CatalogCounts = {
  courses: number;
  rustCourses: number;
  rustLessons: number;
  atlasMethods: number;
  atlasPatterns: number;
  atlasStepsPerPattern: number;
  atlasSteps: number;
  lessonsAndSteps: number;
  codeCheckedPractices: number;
  rustCodeCheckedPractices: number;
  examples: number;
};

export function catalogCounts(snapshot: CourseSnapshot): CatalogCounts {
  const { atlas } = snapshot;
  return {
    courses: snapshot.courseCount,
    rustCourses: snapshot.courseCount - 1,
    rustLessons: snapshot.rustLessonCount,
    atlasMethods: atlas.methodCount,
    atlasPatterns: atlas.patternCount,
    atlasStepsPerPattern: atlas.stepsPerPattern,
    atlasSteps: atlas.stepCount,
    lessonsAndSteps: snapshot.lessonCount,
    codeCheckedPractices: snapshot.codeCheckedPracticeCount,
    rustCodeCheckedPractices: snapshot.rustCodeCheckedPracticeCount,
    examples: snapshot.examplesPackage.projectCount,
  };
}

/** `<span data-count="rust-lessons">` in the legacy HTML pages takes `rustLessons`. */
export const countAttribute = (key: keyof CatalogCounts) => key.replace(/[A-Z]/g, letter => `-${letter.toLowerCase()}`);

/** Replaces the text of every `<span data-count="…">` with the current count; unknown names throw. */
export function fillCounts(html: string, counts: CatalogCounts): string {
  const byAttribute = new Map(Object.entries(counts).map(([key, value]) => [countAttribute(key as keyof CatalogCounts), value]));
  return html.replace(/(<span data-count="([a-z-]+)">)[^<]*(<\/span>)/g, (_, start: string, name: string, end: string) => {
    const value = byAttribute.get(name);
    if (value === undefined) throw new Error(`Unknown data-count "${name}"`);
    return start + value.toLocaleString("en-US") + end;
  });
}
