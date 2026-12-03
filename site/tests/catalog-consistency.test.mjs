import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import semver from 'semver';
import { catalogCounts, fillCounts } from '../lib/catalog-counts.ts';

// Drift between the app, the course snapshot and the Academy API (CAT-01). The app's bundled
// catalog is the list of what learners can install; the site and MCP must publish all of it.
const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const json = path => JSON.parse(read(path));
const envelope = json('../../Crabrix/Resources/ActiveCourseCatalog/catalog.v1.json');
const appCatalog = JSON.parse(Buffer.from(envelope.payloadBase64, 'base64').toString('utf8'));
const snapshot = json('../content/courses.json');
const paths = json('../content/academy-paths.json');
const examples = json('../content/academy-examples.json');
const starters = json('../content/academy-practice-starters.json');
const EXAMPLES = 'examples';

const siteCourses = new Map(snapshot.courses.map(course => [course.id, course]));
const lessonKeys = new Set(snapshot.courses.flatMap(course =>
  course.units.flatMap(unit => unit.lessons.map(lesson => `${course.id}/${lesson.id}`))));

test('the app catalog decodes and is at least the sequence this branch bundles', () => {
  assert.equal(appCatalog.schemaVersion, 1);
  assert.ok(appCatalog.sequence >= 29, `sequence ${appCatalog.sequence}`);
  assert.ok(appCatalog.courses.some(course => course.courseID === EXAMPLES), 'the Examples package is in the app catalog');
});

test('every course in the app catalog except Examples is published, never older than the app', () => {
  const missing = [];
  for (const entry of appCatalog.courses) {
    if (entry.courseID === EXAMPLES) continue;
    const course = siteCourses.get(entry.courseID);
    if (!course) { missing.push(entry.courseID); continue; }
    assert.ok(semver.gte(course.contentVersion, entry.contentVersion),
      `${entry.courseID}: site ${course.contentVersion} is behind app ${entry.contentVersion}`);
  }
  assert.deepEqual(missing, [], 'add them to COURSE_IDS in scripts/sync-course-content.py and sync again');
});

test('the sync script publishes every app course and names Examples as not a course', () => {
  const script = read('../scripts/sync-course-content.py');
  const tuple = name => [...script.match(new RegExp(`^${name} = \\(([^)]*)\\)`, 'm'))[1].matchAll(/"([^"]+)"/g)].map(match => match[1]);
  const synced = new Set([...tuple('COURSE_IDS'), ...tuple('BRIDGE_COURSE_IDS')]);
  for (const entry of appCatalog.courses) {
    if (entry.courseID !== EXAMPLES) assert.ok(synced.has(entry.courseID), entry.courseID);
  }
  assert.match(script, new RegExp(`^EXAMPLES_PACKAGE_ID = "${EXAMPLES}"`, 'm'));
});

test('learning courses and the Examples package stay apart', () => {
  assert.ok(!siteCourses.has(EXAMPLES), 'Examples is a package of projects, not a course');
  assert.equal(snapshot.examplesPackage.id, EXAMPLES);
  assert.equal(snapshot.examplesPackage.projectCount, examples.examples.length);
  const appExamples = appCatalog.courses.find(course => course.courseID === EXAMPLES);
  assert.ok(semver.gte(snapshot.examplesPackage.contentVersion, appExamples.contentVersion));
});

test('every lesson referenced by learning paths, bridge credits and practice copies exists', () => {
  for (const path of paths.paths) for (const step of path.steps) {
    assert.ok(lessonKeys.has(`${step.courseId}/${step.lessonId}`), `${path.id}: ${step.courseId}/${step.lessonId}`);
  }
  for (const course of snapshot.courses) for (const unit of course.units) for (const lesson of unit.lessons) {
    for (const target of lesson.bridge?.credits ?? []) assert.ok(lessonKeys.has(target), `${course.id}/${lesson.id} credits ${target}`);
  }
  for (const starter of starters.starters) assert.ok(lessonKeys.has(`${starter.courseId}/${starter.lessonId}`), `starter ${starter.courseId}/${starter.lessonId}`);
});

test('the backend and async paths include the Tokio, SQLite and Axum courses', () => {
  const courses = id => new Set(paths.paths.find(path => path.id === id).steps.map(step => step.courseId));
  for (const id of ['tokio', 'sqlite', 'axum']) assert.ok(courses('rust-backend').has(id), `rust-backend: ${id}`);
  assert.ok(courses('async-rust').has('tokio'));
  for (const path of paths.paths) {
    const steps = path.steps.map(step => `${step.courseId}/${step.lessonId}`);
    assert.equal(new Set(steps).size, steps.length, `${path.id} repeats a lesson`);
  }
});

test('the snapshot carries its source, catalogVersion and consistent counts', () => {
  assert.match(snapshot.sourceCommit, /^[0-9a-f]{40}$/);
  assert.equal(snapshot.catalogVersion, snapshot.sourceCommit.slice(0, 12));
  assert.equal(snapshot.courseCount, snapshot.courses.length);
  const perCourse = snapshot.courses.map(course => course.units.reduce((sum, unit) => sum + unit.lessons.length, 0));
  assert.equal(snapshot.lessonCount, perCourse.reduce((a, b) => a + b, 0));
  const atlas = siteCourses.get(snapshot.atlas.courseId);
  const atlasSteps = atlas.units.flatMap(unit => unit.lessons);
  assert.equal(snapshot.atlas.stepCount, atlasSteps.length);
  assert.equal(snapshot.atlas.patternCount, new Set(atlasSteps.map(step => step.algorithm.patternID)).size);
  assert.equal(snapshot.atlas.patternCount * snapshot.atlas.stepsPerPattern, snapshot.atlas.stepCount);
  assert.equal(snapshot.atlas.methodCount, atlas.units.length);
  assert.equal(snapshot.rustLessonCount, snapshot.lessonCount - snapshot.atlas.stepCount);
  assert.ok(snapshot.rustCodeCheckedPracticeCount > 0 && snapshot.rustCodeCheckedPracticeCount <= snapshot.rustLessonCount);
  assert.ok(snapshot.codeCheckedPracticeCount - snapshot.rustCodeCheckedPracticeCount <= snapshot.atlas.stepCount);
});

test('published counts come from the snapshot and fill every count in the legacy pages', () => {
  const counts = catalogCounts(snapshot);
  assert.equal(counts.courses, snapshot.courses.length);
  assert.equal(counts.rustCourses, snapshot.courses.length - 1);
  assert.equal(counts.lessonsAndSteps, counts.rustLessons + counts.atlasSteps);
  assert.equal(counts.examples, examples.examples.length);
  for (const page of ['index', 'technology']) {
    const main = read(`../${page}.html`).match(/<main>([\s\S]*?)<\/main>/i)[1];
    const filled = fillCounts(main, counts);
    assert.ok((main.match(/data-count="/g) ?? []).length > 0, page);
    // Figures that were once hardcoded and drifted from the catalog.
    assert.doesNotMatch(filled, /\b(198|199|239|798|839) (guided |free )?(Rust )?lessons|[Ss]even courses|[Ss]ix language courses/, page);
  }
  assert.throws(() => fillCounts('<span data-count="lesson-total">0</span>', counts), /Unknown data-count/);
  assert.equal(fillCounts('<span data-count="rust-lessons">0</span>', counts), `<span data-count="rust-lessons">${counts.rustLessons}</span>`);
});
