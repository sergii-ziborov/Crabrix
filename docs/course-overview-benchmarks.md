# Course overview benchmarks

The numbers in the Axum and SQLite course overviews (`Crabrix/Learn/CourseOverview.swift`) were measured on 1 Dec 2026. Nothing was quoted from elsewhere.

**Machine:** Apple M4 with 10 cores and 24 GiB RAM, running macOS 27.2. ApacheBench 2.3, without keep-alive.

**Versions:**
- rustc 1.99.0, axum 0.8.9, tokio 1.54.1 (`rt-multi-thread`, `macros`, `net`), hyper 1.13.0
- Node 22.13.1 with Express 5.3.0, and Next.js 15.5.29 with React 19.3.1 and TypeScript 5.9.3

**Method:** each server serves one endpoint, `GET /api/hello` → `{"message":"hello"}`. Each one ran `ab -n 20000 -c 50` twice, and the second (warm) run is the one reported.
- Memory is RSS, read with `ps`. Peak memory was sampled every 200 ms.
- CPU is the user+sys time the server's process tree used during the run.
- Next.js was built with `next build` and served with `next start` in production mode.

| Metric | Axum | Express 5 | Next.js 15 |
|---|---|---|---|
| Idle RSS | 2.9 MB | 57.6 MB | 179.9 MB |
| Peak RSS under load | 3.1 MB | 94.8 MB | 287.6 MB |
| Requests/s | 21,176 | 10,794 | 1,845 |
| Mean / p99 latency | 2.4 / 13 ms | 4.6 / 13 ms | 27.1 / 144 ms |
| CPU for 20,000 requests | 0.68 s | 2.15 s | 9.42 s |
| Cold start, median | 6.6 ms | 166 ms | 794 ms |
| Deploy size | 1.6 MiB binary | 3.8 MiB node_modules | ~323 MiB (production node_modules + .next, without the build cache) |

**SQLite vs PostgreSQL:**
- The SQLite program uses rusqlite 0.43.0 (bundled SQLite 3.54.1). It opens a database, creates a table and inserts one row.
  - Its release binary is 2.19 MiB, against 0.41 MiB for an empty Rust binary.
  - Its max RSS is about 3.2 MiB, against 1.8 MiB for the empty binary.
- `postgres:17-alpine` (PostgreSQL 17.12) is idle at 21.6 MiB across 6 processes. That figure comes from `docker stats` and does not include the Docker VM.

**Caveats:**
- These numbers come from one laptop with background load.
- Next.js is a full-stack framework, and this test uses none of its page rendering.
- The table compares runtime cost; it is not a verdict on the frameworks.
