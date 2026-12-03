import { pageMetadata, pageUrl } from "@/lib/seo";
import { StructuredData } from "@/components/structured-data";
import Link from "next/link";
import { courseSnapshot, courseLessons, isBridgeCourse, publishedCounts } from "@/lib/courses";
import { bridgeAudience } from "@/lib/bridges";
import { CourseIcon } from "@/components/course-icon";
import { aiLearningEnabled } from "@/lib/flags";
import { AIFeedback, AIPageView } from "@/components/ai-learning-client";
import { FEEDBACK_MAIL } from "@/lib/ai-learning";

const counts = publishedCounts();

export const metadata = pageMetadata({"title": `Learn Rust Free: ${counts.rustLessons} Lessons and ${counts.atlasSteps} Algorithm Atlas Steps`, "description": "Learn Rust Basics, ownership, Cargo, Tokio, SQLite, Axum and algorithms with examples and infographics. Complete lessons, code and exercises, no registration.", "path": "/learn/"});

export default function LearnPage() {
  const snapshot = courseSnapshot();
  const bridges = snapshot.courses.filter(isBridgeCourse);
  const academy = snapshot.courses.filter(course => !isBridgeCourse(course));
  return (
    <div className="site-shell">
      <StructuredData data={{ "@context": "https://schema.org", "@type": "ItemList",
        name: "Crabrix Rust courses", numberOfItems: snapshot.courses.length,
        itemListElement: snapshot.courses.map((course, index) => ({ "@type": "ListItem",
          position: index + 1, url: pageUrl(`/learn/${course.id}/`),
        })),
      }} />
      <div className="page-intro">
        <p className="eyebrow">The Crabrix Academy · free on the web</p>
        <h1>Learn Rust, one real idea at a time.</h1>
        <p className="lede">Read all {counts.rustLessons} guided Rust lessons in {counts.rustCourses} courses and the Algorithm Atlas&rsquo;s {counts.atlasSteps} steps ({counts.atlasPatterns} patterns, {counts.atlasStepsPerPattern} steps each) for free, with complete explanations, code and infographics. No registration required. The app adds offline reading, editable projects, local compilation, practice and progress, and checks {counts.codeCheckedPractices} practices by compiling and running your code.</p>
        <p className="card-meta">{counts.courses} courses · {counts.rustLessons} lessons · {counts.atlasSteps} Atlas steps · same curriculum as the app · free without registration</p>
      </div>
      {bridges.length > 0 && <section className="bridge-entry" aria-labelledby="coming-from">
        <h2 id="coming-from">Already write C or Node.js? Start from what you know.</h2>
        <div className="catalog-grid">
          {bridges.map(course => (
            <Link prefetch={false} className="course-card bridge-card-link" href={`/learn/${course.id}`} key={course.id}>
              <span className="card-kicker">For {bridgeAudience(course.id)?.audience ?? course.level} · {courseLessons(course).length} side-by-side lessons</span>
              <div className="course-card-heading"><CourseIcon course={course.id} /><h3>{course.title}</h3></div>
              <p>{course.subtitle}</p>
              <span className="card-meta">See {bridgeAudience(course.id)?.language} and Rust side by side, then skip the Academy lessons you already know →</span>
            </Link>
          ))}
        </div>
      </section>}
      {aiLearningEnabled() && <section className="with-ai-entry" aria-labelledby="learn-with-ai">
        <Link prefetch={false} className="course-card with-ai-card" href="/learn/with-ai/">
          <span className="card-kicker">Optional · Claude, Codex, Cursor</span>
          <h2 id="learn-with-ai">Learn Rust with your AI agent</h2>
          <p>Connect your agent to Crabrix Academy: it teaches from these lessons and exercises, and you write the code. Everything here works without it, too.</p>
          <span className="card-meta">Set up your agent →</span>
        </Link>
        <AIPageView page="learn" />
        <AIFeedback mode="prompted" mail={FEEDBACK_MAIL} />
      </section>}
      <div className="catalog-grid">
        {academy.map((course) => (
          <Link prefetch={false} className="course-card" href={`/learn/${course.id}`} key={course.id}>
            <span className="card-kicker">{course.level} · {course.units.length} units</span>
            <div className="course-card-heading"><CourseIcon course={course.id} /><h2>{course.title}</h2></div>
            <p>{course.subtitle}</p>
            <span className="card-meta">{courseLessons(course).length} lessons{course.id === "algorithms" ? " · step-by-step visuals" : ""} →</span>
          </Link>
        ))}
      </div>
    </div>
  );
}
