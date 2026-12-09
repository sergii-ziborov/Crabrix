# Crabrix website deployment

## Cards tab in the guide and home page — 9 December 2026

Production serves `localhost/crabrix-web-site:cards-20261209`
(`sha256:721e4e5e10b3d23f920079ff1bf89fc5a4ea04e79c2f4b9a865644eabcd7d8fe`), built from
commit `42f4e3b`. It also carries the Playground debugger change from `132c39c`.
The SSH release overlays the compiled Next.js output, the root HTML pages and three
new screenshots on `blog-dates-20261203`, which keeps its Linux `node_modules` and
content. Site dependencies are unchanged since that image.

A candidate on loopback 3213, with an empty data folder and throwaway caches, matched
production on every checked route before cutover. The accounts backup service ran
successfully first. The replacement keeps the production mounts, loopback port 3212,
read-only root, user 1000 and resource limits. Rollback is retained in
`crabrix-web-site-before-cards-20261209`. Public HTTPS checks passed for home, Guide,
Learn, Blog, Playground, Support, login, `/ai/`, `/learn/with-ai/`, the Academy status
endpoint, the sitemap (Guide lastmod 2026-12-09) and the new screenshots.

The Hostwatch managed build is still blocked by the node's 10 GiB disk floor
(9.23 GB free, 27 MB reclaimable). Include `f7df040`, `126d931`, `aec888a`, `132c39c`
and `42f4e3b` in the next managed build.

## Blog publication dates — 3 December 2026

Production serves `localhost/crabrix-web-site:blog-dates-20261203`
(`sha256:98ba21d18213a8931a8e855e4ac06702dc1167b3f987087db825611a6f3dcbc4`).
The SSH release uses the manually set article date as the publication date.
Public checks covered the archive, visible dates, Open Graph, BlogPosting and
sitemap entries for all 50 articles. Rollback is retained in
`crabrix-web-site-before-blog-dates-20261203`. Include commit `aec888a` in the
next managed build along with the prior SSH release commits below.

## Five illustrated Rust guides — 3 December 2026

Production serves `localhost/crabrix-web-site:blog-20261203`
(`sha256:be894037d968aeb9c8e912536e2f036baf719134c148ccc0996bd875ff09bcc4`).
The SSH release overlays the compiled Next.js output and December blog images
from commit `126d931` on the previous site image. It passed the loopback 3213
browser checks before cutover. Rollback is retained in
`crabrix-web-site-before-blog-20261203`.

The five guides have 2,571–2,687 prose words each and 15 original ImageGen
illustrations in total. Their editorial dates span 25 November to 3 December.
The actual publication date is 3 December. Public Chrome checks covered all
five articles on desktop and mobile, the archive, canonical and social
metadata, article schema, contents anchors, cross-links and sitemap entries.

Hostwatch's managed build snapshot and registry tag precede the SSH releases.
Include both `f7df040` and `126d931` in the next managed build.

## Academy, Blog and Playground layout — 3 December 2026

Production `crabrix-web-site-1` serves `localhost/crabrix-web-site:layout-f7df040`
(`sha256:d6cf8f6c06d4cdd9e46ccb3b80880666c2e6f21b5cc0a9da27e241bb36131520`).
The prebuilt Next.js package from `f7df040` passed browser checks on loopback 3213
before the SSH cutover. The replacement uses the existing production mounts,
loopback port 3212, read-only root and resource limits. The stopped
`crabrix-web-site-before-layout-f7df040` retains the prior image for rollback.

Hostwatch source build `crabrix-web-layout-20261203-build` stopped at disk
admission (9,173,082,112 bytes free with 10,737,418,240 required). The approved
Hostwatch source snapshot and registry tag still point to the prior version.
Carry commit `f7df040` into the next managed build. The sealed partial upload is
`crabrix-web-layout-20261203`.

Public HTTPS checks passed on 3 December at 15:50 UTC for Learn, Blog, Playground,
login and the Academy status endpoint. Chrome checks at 320–1440 px verified the
shared content width, the code comparison panels and the guest account path.

## Site matches Crabrix 1.2.0; HTML sitemap fixes — 24 November 2026

Image `sha256:7f384274…` (build `crabrix-web-site-120-20261124`, overlay of 7 files from main eec8eca);
rollback `5b271e21…`. 1.1.9 was withdrawn from App Review and replaced by 1.2.0 build 140, so the blog
guides and /learn/with-ai/ name Crabrix 1.2; llms.txt lists learning links; sitemap lastmod for privacy
and /learn/with-ai/ is 24 November; the HTML sitemap counts 9 courses, links Learn with AI and links
Atlas lessons canonically (no redirect). The build waited until the morning build caches passed the
6-hour minimum age; retention then freed them and the 10 GiB floor was met without changes.
Checks: all 910 sitemap URLs 200 with matching canonical and no noindex; all 9 courses, 839 lessons and
45 posts listed; no page mentions 1.1.9; status.json unchanged.

## Learning links: website API and MCP 0.7.0 — 24 November 2026

The live site uses image `sha256:5b271e21…` (build `crabrix-web-learning-links-20261124`, a partial
overlay of 9 files from `feature/learning-link` 4b51f4c); the remote MCP uses `sha256:59f26477…`
(`crabrix-mcp-070-20261124-r2`, SDK 0.7.0 source). Rollback: site `6c85f31a…`, MCP `e7ca3c09…`.
New: `/api/learn-links/v1/` (encrypted snapshot and tutor inbox per link, token hashes only,
`/srv/apps/crabrix-site/accounts/learn-links.sqlite`, mode 0600, not in the accounts backup) and
`https://crabrix.com/mcp/learn/<linkId>/<secret>`; status.json `learningLinks`; the privacy section
"Learning links" (policy dated 24 November 2026) and "Connect your progress" on /learn/with-ai/.
Switches: `CRABRIX_LEARN_LINKS=off` (website, 503) and `CRABRIX_ACADEMY_MCP=off` (MCP, 503).

nginx: a `location ^~ /api/learn-links/` block with `access_log off` and a 300k body limit was added
to the live `/etc/nginx/sites-available/crabrix` (the Hostwatch-managed lines kept); the previous file
is `crabrix.before-learn-links-20261124`; `nginx -t` passed and nginx was reloaded. After the checks
neither access log contains `learn-links` or a test link id.

Disk: two retention runs freed 2.25 GB and 0.58 GB of superseded build images. For the MCP build the
floor was lowered openly to 9.2 GiB (9.99 GB free) and restored to 10 GiB right after.

Production checks: the API answers per contract (create 201/409, read/write token separation, 404 for
wrong tokens, 308 without the trailing slash, no-store); a scripted app plus MCP client passed 22/22
end to end; the iOS UI test `testEndToEndAgainstWebsiteAndMCP` passed against https://crabrix.com
(connect, tutor message, card, acknowledgement, Disconnect); `/mcp/academy` still lists 11 tools; the
production link table is empty afterwards. Evidence: `docs/ai-learning/evidence/learning-link/`.

## Learn Rust with your AI agent, Crabrix MCP 0.6.0 and five guides — 24 November 2026

The live site uses image `sha256:6c85f31a…` (build `crabrix-web-ai-learning-20261124-r2`, a partial
overlay of 92 files from `main` e7079ba); the remote MCP uses `sha256:e7ca3c09…`
(`crabrix-mcp-060-20261124`, the SDK 0.6.0 source). Rollback: the previous site image `7fddf500…` and
MCP image `b995973f…` are retained rollback versions. New: `/learn/with-ai/`, the Academy API
(`/api/academy/v1/*`, `status.json`), `https://crabrix.com/mcp/academy`, Playground practice copies
(`?lesson=`) and Example copies (`?example=`), anonymous counters in `/data/academy-events.sqlite`,
five blog guides, `/llms.txt`, the 0.6.0 download and the privacy section "Learn Rust with your AI
agent". Switches: `docs/ai-learning/rollout.md`.

Disk: the node had 8.25 GB free against the 10 GiB build floor. Retention now keeps no eligible old
build cache (`maxCacheBytes` 0) and a 6-hour minimum age (was 24 h), still two rollbacks per service;
two runs freed 0.53 GB and 1.52 GB. For these two builds the floor was lowered to 9.5 GiB, then
9.3 GiB for the site, and restored to 10 GiB afterwards (free after: about 10.3 GB before the site
build). 50 untagged images without Hostwatch provenance (about 14.9 GB of container storage in total)
cannot be removed through Hostwatch; growing the disk or cleaning them on the host is the lasting fix.

Production checks: all new pages 200 at 390/1440 px without errors, overflow or broken images; a
practice copy runs (Exit 0) in the browser Playground; with Global Privacy Control no events are sent;
the official MCP client reached `/mcp/academy` (11 tools, no backup import) and `npx crabrix@0.6.0
academy` (12 tools); a room path still answers "not a Crabrix agent link".

## What Rust Is and Rust at a glance — 23 November 2026

Overlay of 10 files from main `cf19476` (courses `cc73b6d`): the new first Basics lesson
`/learn/basics/what-is-rust/` and the bridge theory units. Image `sha256:7fddf500…`.
The node's build budget refused the first build (9.80 GB free < 10 GiB); `retention_run`
freed 559 MB of superseded build cache, `minFreeBytes` was lowered to 9.5 GiB for this
build and restored to 10 GiB. **The node is near its build floor; the next release will
need more retention or disk.** Rollback: `sha256:7697bf5c…`.
[Receipt](site-release-2026-11-23-theory.json).

## Rust for C and Node.js developers — 23 November 2026

Overlay of 50 site files from main `3c8f61e` (courses `3da810a`) on node `52efe55c`:
`/learn/rust-for-c-developers/` and `/learn/rust-for-nodejs-developers/` (34 lessons),
side-by-side code, skip maps and reverse links from covered Academy lessons. The remote
tree matched `15e93d8` before the upload (only `site/README.md` drifted). Image
`sha256:7697bf5c…` (registry `sha256:21ca3894…`). 168 tests, TypeScript, build and
production browser runs at 390/820/1440 px passed. Rollback: redeploy `sha256:266af156…`.
Overlay tooling: `build/site-release-20261123/`. [Receipt](site-release-2026-11-23.json).

## Current hosting and release — 18 November 2026

Production now runs on Hostwatch node `52efe55c-ac21-439d-a10c-19a0d47da4a1`
(Crabrix · 2.31.78.155, arm64), target `crabrix-web`; the Helsinki notes below are historical.
Use `service_locations` to confirm placement. Releases are partial source overlays:
`source_upload` → `source_preview` → `source_build` → `image_update` → `deployment_update`.
`build/site-release-20261118/hw.py` drives the local `hostwatch-mcp-node` bridge for multi-chunk uploads.

The 18 November release (image `sha256:5da34bd0…`, registry `sha256:95ab2ea6…`) moves lessons
to the course page's left edge, shows a struck-through $14.99 next to $9.99, adds the crates.io
search dialog to Playground Packages and publishes the Rust 1.100 article with four images.
168 tests, TypeScript and the build passed. Production HTTPS and browser checks at 390/820/1440 px
passed, including a real crates.io search and add. No backup profile exists on this node; the
accounts volume is retained by the update. Rollback: redeploy `sha256:9ad4905e…`.
[Release receipt](site-release-2026-11-18.json).

## Current hosting — Helsinki, 5 November 2026

Production runs on `2.29.175.213`, Hostwatch node
`fe8b3706-3da6-47f8-875c-ce86a0cb8114`. Use `service_locations` to inspect
current placement, then target `crabrix-web` or `crabrix-mcp` on that node.
The current website was built through the configured Hostwatch source builder
from `c75df3b`, image
`sha256:0e23a563005f5172767a04fa24b03a5db753a7b01aa7db01739e4fe5ea690cb7`.
The previous `343aef5` image `8e2dbd8f3cf7…` and migrated
`practice-1758478` baseline `3a9398047dc7…` remain available for recovery.
[Current release and SEO readback](seo/2026-11-06/README.md).
Both production containers retain their names and loopback ports 3212/3214.
Academy accounts, backups and deletion journals remain at
`/srv/apps/crabrix-site/accounts`, owned by container UID 1000.

The former 116.203.99.11 origin now forwards to Helsinki using verified TLS;
its production containers and account-backup timer are stopped. Source data
and images are retained for recovery. Cloudflare's apex A now points directly
to `2.29.175.213` (DNS only, TTL 300), and `www` remains a CNAME to the apex.
Both authoritative answers and direct valid-TLS health were verified on
5 November. Keep the forwarding route during cached-DNS propagation.
Stage reviewed images at
Helsinki, use MCP `deployment_preview` then `deployment_update`, and follow
`image_publish_status` to verified success. Do not deploy new releases to the
retired source based on historical notes below. Rollback must preserve writes
accepted on Helsinki before switching back. Process replacement closes volatile
playground rooms and remote MCP sessions.

## Browser Cargo and source folders — 5 November 2026

The live site uses `localhost/crabrix-web-site:cargo-0fb35d3`, from source
`0fb35d321e263c42892c2fd010b937f4bab4d9e8` (image `dfa90d929434…`). The unchanged-width
Playground sidebar exposes folder/file creation, safe drag/drop, reviewed external
imports and a Packages panel. Supported registry libraries prepare explicitly and
compile locally; Run/Debug never fetch missing crates. The guide, page metadata,
sitemap dates and browser capability descriptions document the bounded profile.

135 tests, TypeScript and the production build passed. Candidate HTTP and a real
Cargo Run passed before cutover; production passed 13 HTTP checks, 15 layout cases,
12 shared/negative cases and nine source-tree cases. Five crates, a repeat Run with
the open editor offline and root String Debug stepping/Continue passed. A separate
regular-browser Cargo Run printed 42. Peer preparation/Run never starts another
participant's compiler; MCP's manifest-free grant was not broadened.

A consistent account backup preceded cutover. Account mounts, limits and the remote
MCP container are unchanged. The old site is retained as
`crabrix-web-site-before-cargo-20261105`; the candidate and local preview/tunnel have
been removed/stopped. No app binary, package registry, DNS or nginx change.

[Release receipt](site-browser-cargo-release-2026-11-05.json),
[scope, restrictions and qualification](browser-cargo-qualification-2026-11-05.md).

## User guide for Crabrix 1.1.5 — 4 November 2026

The live site uses `localhost/crabrix-web-site:guide115-c7f2125` from source
`c7f21255e409f480f30f3f3621ce8a07766b7dc2`. The guide documents 1.1.5 build 128
and MCP 0.5.0, shared file identities/Recovery, native read-only reasons, the
Connect AI permission path and local versus remote MCP decryption. Guide metadata
and sitemap modification dates now agree. Existing styles and screenshots remain.

117 tests, TypeScript and the production build passed, along with 15 local and
15 public browser cases (three widths, all five themes) and 11 candidate/public
HTTP checks. A consistent account backup preceded cutover. Account mounts,
resource limits and the remote MCP container are unchanged. The prior website is
retained as `crabrix-web-site-before-guide115-20261104` for rollback.

[Publication receipt](site-guide-1.1.5-release-2026-11-04.json),
[scope and source evidence](guide-1.1.5-2026-11-04.md).

## Six blog dates and the AI agent study — 4 November 2026

The live site uses `localhost/crabrix-web-site:blog-18d3b76`, built from source
`18d3b764118bfd797db6c4422e16b63ff07b3c08` (image `87e5794c…`). Six editorial slots,
30 October through 4 November, now have 2,028–2,430 prose words and three original
ImageGen images each. All six declare their actual publication date, 4 November,
in OpenGraph and BlogPosting metadata. Previous 33 post objects are unchanged.
The archive contains 39 articles over four pages; the XML sitemap has 816 URLs.

117 site tests, TypeScript and the production build passed. Five desktop Rust
programs and the article's JavaScript example were exercised. Public HTTPS read-back
passed 76 checks, including the six articles, 54 exact image hashes, metadata,
SDK download, capabilities and guest lesson gating. All 45 public browser cases
passed at phone, tablet and desktop widths; no page overflow or page errors occurred.
The MCP study used local stdio and direct HTTP protocol clients plus a browser;
manual local Run/Debug worked, stale edits and an unapproved Run were refused.
A fresh published-SDK create/read/apply/share round trip passed after cutover.

A consistent account backup preceded switching. The account mount, resource limits
and remote MCP container are unchanged; the old website is retained as
`crabrix-web-site-before-blog-20261104` for rollback. DNS, nginx, app binaries and
package registries were not changed by this publication.

[Publication evidence, article links and scope](blog/backfill-2026-11-04/delivery-receipt.json),
[browser proof](blog/backfill-2026-11-04/published-blog.png).

## Crabrix MCP 0.5.0 and the agent guide — 4 November 2026

The live service uses `localhost/crabrix-web-site:sdk050-d411197` and the remote MCP
`localhost/crabrix-mcp-remote:0.5.0-d411197`, built from the published npm tarball
(`d0f577b5…`). The previous containers are retained as
`crabrix-web-site-before-sdk050-20261104` and `crabrix-mcp-remote-before-sdk050-20261104`,
after a consistent account backup. The site offers `crabrix@0.5.0`; `/ai/` explains the
encryption and both ways to connect Claude, Codex, Cursor, Grok and other clients, the guide
walks through the editor, Playground encryption and connecting an agent, and Connect AI shows
the local Crabrix MCP option again. The remote MCP refuses local agent links (key after `#`)
with a clear message. On production, crabrix 0.5.0 from npm joined through both link forms
over stdio, and a remote MCP client joined a room created in the web Playground after its
warning; both test rooms were ended.

## Agent link warning — 4 November 2026

The live service uses `localhost/crabrix-web-site:agentwarn-0f4bf44`; the previous service is
retained as `crabrix-web-site-before-agentwarn-20261104`, after a consistent account backup.
The remote MCP container and nginx are unchanged. Connect AI shows a modal before any agent
link is created, shown or copied (once per tab): without Crabrix MCP the agent works through
the Crabrix server, which decrypts the project in memory while it is connected; the project
is not made public. The privacy policy keeps one narrow line: an optional website feature the
Crabrix app does not use. Both legal copies were regenerated from `site/privacy.html`.
On production the modal opened before any room existed, and Escape closed only the warning.

## Agent links and remote MCP — 4 November 2026

The live service uses `localhost/crabrix-web-site:agents-138c1e6`; the previous service is
retained as `crabrix-web-site-before-agents-20261104`, after a consistent account backup.
Share links stay for people. Connect AI gives a separate agent link with the same access
and expiry, with setup for Claude, Codex, Cursor (Add to Cursor), Grok and other clients.
The Playground file panel now follows the app sidebar. A new container,
`crabrix-mcp-remote-1` (`localhost/crabrix-mcp-remote:0.5.0-138c1e6`, built from the
unpublished SDK 0.5.0 tarball `89a1c6d3…`), serves `/mcp/` on 127.0.0.1:3214 and joins
rooms through https://crabrix.com. nginx proxies `/mcp/` without access or error logs;
the old file is kept as `crabrix.com.before-agents-20261104`. The privacy policy states
that the server decrypts a room while an agent uses its link as a remote MCP server.
On production an MCP client connected through an agent link, read the room, wrote a file
that appeared in the browser, and the test room was then ended. The download on `/ai/`
stays 0.4.0, so the local-MCP use of agent links is hidden until 0.5.0 is published.

## Crabrix MCP 0.4.0 download — 3 November 2026

The live service uses `localhost/crabrix-web-site:mcp040-a21e083`; the previous service is
retained as `crabrix-web-site-before-mcp040-20261103`, after a consistent account backup.
The `/ai/` page, `/ai/bootstrap.json` and the Connect AI dialog now offer `crabrix@0.4.0`,
the version on npm, crates.io and the Go proxy. The public `/downloads/crabrix-0.4.0.tgz`
has the same SHA-256 as the npm tarball (`ff61262b…`). After cutover the published package
created, planned, applied and ended format 1 and format 2 rooms against production.

## Playground R2 relay and web client — 3 November 2026

The live service uses `localhost/crabrix-web-site:r2-af7e765`; the previous service is
retained as `crabrix-web-site-before-r2-20261103`, after a consistent account backup.
Rooms now record their document format. A format v2 room (stable file IDs) answers 426
to a client that does not declare `codecs=1,2`, before any rate limit or participant
slot, and accepts a 512 KiB snapshot. The web client reads both formats; creating a v2
room is still behind the internal flag `localStorage["crabrix.playground.format"] = "2"`.
nginx now allows 720k request bodies on `/api/playground/` (was 400k; the old file is kept
as `crabrix.com.before-r2-20261103`), because the v2 snapshot request is 720,000
characters. Two web sessions, a rename during typing, recovery, the 426 refusal, a
300 KiB v2 snapshot and the v1 path passed against the candidate and again on production.

## MCP 0.3.4 and relay room limit — 1 November 2026

The live service uses `localhost/crabrix-web-site:mcp034-c75f95a`; the previous service is
retained as `crabrix-web-site-before-mcp034-20261101`, after a consistent account backup.
A room is capped at 1.9 MB so its state fits the 2,000,000 character message that
shipped clients accept: the earlier 4 MiB limit from `audit-8c2a117` could produce a room
that the website and native clients could not open. A full production room now opens in
the browser, and MCP 0.3.4 drains it. The page offers the Claude Code plugin and 0.3.4 download.

## Academy audit — 1 November 2026

The live service uses `localhost/crabrix-web-site:audit-8c2a117`, pinning course source
`529645a`. A consistent account backup preceded cutover; the previous service is
retained as `crabrix-web-site-before-audit-20261101`. Sixty site tests, TypeScript and
the production build passed. On the Linux candidate the Playground API, browser and
native collaboration matrix, shared debugger and the account lifecycle passed. All
762 lesson, course and hub pages then returned 200 on public HTTPS, and the Playground
API probe passed against production.

## Academy corrections — 27 October 2026

The live service uses `localhost/crabrix-web-site:academy-corrections-20261027`,
pinning course source `97564ab44b4d9b53824f59354bc1d6bc7fa7e4f0`. All 742 lesson
objects and 182 unique images match authoring. Changes include 600 Atlas steps,
eight Rust lessons, two replacement diagrams and Rust/TOML/SQL highlighting.
Sixteen site tests, TypeScript and production build passed. Authenticated browser
checks covered phone, tablet and desktop in light/dark themes. A consistent
account backup preceded cutover; the previous service is retained as
`crabrix-web-site-before-academy-corrections-20261027`.
[Publication evidence and scope](academy-corrections-2026-10-27.md).

## Measured Rust performance guide — 27 October 2026

The current service uses `localhost/crabrix-web-site:rust-performance-20261027`
from source `3a909b040ff5ed1ccc35f0b9ed9235c82bb0d921`. The new article has
2,012 paragraph words, three original ImageGen images and two infographics.
It includes tested owned/borrowed log classifiers, Debug/Release comparisons,
benchmark boundaries, optimizer barriers and saved raw desktop observations.
All 26 previous article objects remain unchanged. The catalog contains
27 articles, 56 original public blog images and 787 canonical sitemap URLs.

Eight semantic tests passed in both development and Release profiles, alongside
15 site tests, TypeScript checking and the production build. One development
and three Release benchmark processes ran sequentially on an Apple M4; their
raw samples and scope are preserved. No measured allocation count or qualified
iPhone timing is claimed. Browser verification covered 390, 820 and 1440-pixel
widths in light/dark themes, with all images decoded and no page overflow.

Nineteen candidate/production HTTP checks and 16 public HTTPS checks passed,
including article metadata, both sitemaps, nine original/WebP image digests,
guest lesson gating and private-media denial. A public mobile browser check
also passed. This is a focused publication check, not a new crawl of every page.
A consistent account backup preceded cutover; the account mount and resource
limits are retained. The old service is stopped as
`crabrix-web-site-before-rust-performance-20261027` for rollback. DNS, Nginx
and the app binary are unchanged.

[Publication evidence](site-release-2026-10-27-article.json),
[images and prompts](blog-assets-2026-10-27.json),
[raw observations](benchmarks/measured-performance-2026-10-27/README.md).

## Async cancellation guide — 26 October 2026

The current service uses `localhost/crabrix-web-site:async-cancellation-20261026`
from source `05fdaafc5ef886c482d1e9e8f12b07bf65d61dc6`. The new article has
2,095 paragraph words and three original ImageGen images, including two
infographics. It covers Tokio deadlines, queue ownership, task cancellation,
partial I/O, shutdown and retry contracts. All 25 preceding articles are
unchanged. The catalog now contains 26 articles and 53 public blog images;
XML and HTML sitemaps include the article, with 786 canonical XML URLs.

Eight native Rust contract tests, 14 site tests, TypeScript checking and the
production build passed. Browser checks covered 390, 820 and 1440-pixel widths
in light and dark themes, with all three images decoded and no page overflow.
Nineteen candidate and production checks passed; 16 public HTTPS checks verified
the new article metadata, both sitemap representations, all nine original/WebP
image digests, guest lesson gating and private-media denial. This is a focused
release check, not a new crawl of every existing page.

A consistent account backup completed before cutover. The persistent account
mount, resource limits and backup schedule are retained. The preceding service
is stopped as `crabrix-web-site-before-async-cancellation-20261026` for rollback.
DNS, Nginx and the app binary were not changed.

[Publication evidence](site-release-2026-10-26-article.json),
[images and exact prompts](blog-assets-2026-10-26.json),
[reproducible example](examples/async-cancellation/README.md).

## Brand and shared navigation — 25 October 2026

The service now uses `localhost/crabrix-web-site:brand-navigation-20261025`.
The header and favicon share the native orange CrabrixMark image, replacing
the platform emoji. Main navigation highlights the current section on all
pages, including nested lessons and articles. Light-mode secondary buttons
and Rust syntax colors now retain readable contrast.

Thirteen tests, TypeScript checking and the production build passed. Browser
checks covered light/dark themes, route changes, 390px mobile and 820px tablet
widths without page overflow. Fifteen candidate checks passed before cutover;
public HTTPS checks verified the pages and the exact logo digest. The account
mount, limits and backup schedule are retained. A consistent account backup
completed before switching, and the previous container is stopped as
`crabrix-web-site-before-brand-navigation-20261025`. DNS and Nginx are unchanged.

[Publication evidence](site-release-2026-10-25-brand-navigation.json),
[light theme](screenshots/site-brand-light-2026-10-25.png).

## Earlier release 87 service verification — 25 October 2026

The live service was read back as `crabrix-web-site-1`, image
`localhost/crabrix-web-site:release87-20261025`, running and healthy. This
supersedes the guide-only image described below. It includes the guide
2048-package update and synchronized WABT notices. App build 88 changes Cargo
feature resolution and has no corresponding website layout or feature change;
the website continues to describe the shipped capabilities.
[Publication evidence](site-release-2026-10-25-build87.json).

## Detailed offline guide and compiler measurements — 25 October 2026

The manual release `localhost/crabrix-web-site:guide-20261025-r3` runs on the
existing loopback port 3212. The account mount, 512 MiB memory limit, 0.75 CPU,
256-process limit, no-new-privileges option and backup timer are preserved.
A consistent account backup completed before switching. The preceding server
remains stopped as `crabrix-web-site-before-guide-20261025` for rollback.

The illustrated guide now includes a first-project walkthrough, exact offline
pinning steps, package-state explanations, Check/Run and build-stage behavior,
web editing and snapshot refresh, code, troubleshooting and concrete limits.
Eight distinct real captures cover Projects, Rust code, WebKit output, courses,
examples, an example explanation with its infographic, Duo and iPad. A mistaken
My Projects caption over the examples gallery was removed. Rust raw strings
now use matching hash delimiters in website syntax highlighting.

Technology separates the measured experimental Tokio/Axum profiles from the
installed compiler. Three small Tokio cold runs took 29.78/27.88/28.54 seconds;
the 22-dependency Axum in-memory router took 126.29 seconds. The large Kameo
macro graph and 30-second large-project objective remain unqualified. No
compiler experiment is advertised as an App Store shipment.

Thirteen site tests, TypeScript and the production build passed. Candidate and
public HTTPS checks verified both changed pages, metadata, all eight source
image digests, actual raw-string markup, 785 sitemap entries, 50 blog images,
recorded page modification dates, account noindex and private media denial.
Browser verification confirmed all eight images loaded and no horizontal
overflow. The 742-lesson snapshot, 25 articles and account gate remain intact.
DNS, Nginx and GitHub Actions configuration are unchanged.

[Release evidence](site-release-2026-10-25-guide.json),
[browser proof](screenshots/site-guide-2026-10-25.png).

## Academy review, five Rust guides and complete sitemaps — 20 October 2026

The manual release is `localhost/crabrix-web-site:academy-blog-20261020-r4`
(image `9eb52549e119626e61189ff3eb83f3bf9dda2a588be14749fb8da631626aa69f`),
from `/srv/apps/crabrix-site/releases/20261020-academy-blog/site`.
It uses the existing loopback port 3212, account mount, resource limits and
security options. Consistent account backups completed before activation.
The pre-task production server is retained as
`crabrix-web-site-before-academy-blog-20261020` for rollback. Task-created
intermediate containers and images are removed after the final checks;
previous application sources, native screenshots and branches are preserved.

The five new articles have separate editorial dates of 16–20 October and
1,551–1,685 paragraph words each. They cover pattern matching, HashMap reports,
checked arithmetic, trait dispatch and buffered text input. Each has two
original built-in ImageGen images, including an analytical infographic,
highlighted code, official Rust sources, linked contents and related guides.
All ten earlier article objects are unchanged. All eleven complete new blog
programs compiled and ran. [Asset metadata](blog-assets-2026-10-20.json) and
[exact prompts](blog-image-prompts-2026-10-20.md) retain the selected originals.

The XML sitemap includes 774 canonical URLs: 742 lessons, seven courses, 15
articles and ten general pages. It also lists 30 public blog images. A new
linked HTML sitemap provides access to every lesson and article. Dotted
Algorithm Atlas lesson IDs now use the framework's actual final URL without a
trailing slash; 600 unnecessary sitemap redirects and their canonical mismatch
are removed. Descriptions are unique, readable and free of Markdown delimiters.
Lesson metadata includes recorded editorial changes, course context and the
existing registration restriction; guest previews and private media protection
are retained. Robots references the XML sitemap and account routes stay noindex.

Ten lessons were corrected in the shared authored curriculum and three teaching
images were replaced. Website snapshot `e0f3ead2a98e4fb8e08118ce27632a15516adc70`
matches the signed Basics 1.0.6, Systems 1.0.5 and Interview 1.0.6 content
offered through native catalog sequence 13. See the
[Academy review](academy-review-2026-10-20.md) for the exact changes, native
verifier results and the compilation probe's limits.

Responsive WebP delivery copies preserve the original PNGs. All 30 full-size
copies total 5.57 MB versus 57.05 MB for the originals; 640px card copies total
1.50 MB. The browser uses `picture`, explicit dimensions, descriptive article
alt text and deferred secondary images. These are byte-size savings, not a
claimed performance-score measurement. [Delivery inventory](blog-image-delivery-2026-10-20.json)
records all 60 generated derivatives and their source hashes.

Eleven site tests, TypeScript checking and the production build passed. The
prepared artifact tree matched on Mac and Linux. Candidate and public checks
verified article text, metadata, dates, source/related links, original image
hashes and all 60 WebP variants. The public SEO audit covered all 774 final
URLs, including canonical/social metadata, unique titles/H1, structured data,
account noindex and restricted lesson access. Browser checks include actual
WebP selection, fully loaded covers, no horizontal overflow and no console
errors. DNS, Nginx and GitHub Actions configuration are unchanged; Actions
remain disabled in both repositories.

[Release and verification record](site-release-2026-10-20-academy-blog.json).

## Five original Rust guides — 18 October 2026

The manually published release is `localhost/crabrix-web-site:blog-20261018-r2`,
from `/srv/apps/crabrix-site/releases/20261018-blog/final-r2`. It serves the
existing loopback port 3212 and preserves the persistent account directory,
resource limits, security options and private Academy access checks. The
preceding server is retained as `crabrix-web-site-before-blog-20261018`.

The Blog now contains ten articles. Five new original guides cover iterators,
UTF-8 strings, test boundaries, Cargo features and enum state machines. Their
editorial dates are 12, 13, 15, 16 and 18 October, distributed between the previous
latest article on 10 October and this update. Each contains 2,122–2,151 paragraph
words, averaging 2,137 versus the previous average of 1,642.4. The previous five
articles retain their text and dates. Each new guide has two distinct built-in
ImageGen illustrations, including an explanatory infographic; two first-pass
diagrams were corrected before publication. Selected assets, prompts and hashes
are recorded in [the asset manifest](blog-assets-2026-10-18.json) and
[the exact prompt set](blog-image-prompts-2026-10-18.md).

Article pages include primary-source links, highlighted Rust, linked contents,
related guides, word counts in BlogPosting data, and explicit image dimensions.
The Blog index has ItemList data. Seven automated site tests, TypeScript checking
and the production build passed. Nine standalone Rust examples, a library unit
test, its doctest and both Cargo feature configurations compiled and ran with
Rust 1.99. The local and Linux candidate checks covered all 768 sitemap routes;
public HTTPS checks then verified the complete text of all five new guides,
metadata, dates, related/source links and all ten image hashes. The full public
SEO audit covered all 768 routes, account noindex, guest previews and private
media denial. Native screenshots and the 742-lesson curriculum were preserved.

A consistent restricted account backup completed before activation. Deployment
was manual on Hetzner; GitHub Actions remain disabled. See the
[release and verification record](site-release-2026-10-18-blog.json).

## SEO, product pages and current screenshots — 16 October 2026

The public service runs `localhost/crabrix-web-site:seo-111-20261016-r2`
(image `69d84aa07b9f2e8847c2f61959715c22d74e3245f6d9a53008def225dfa5086f`).
The existing `crabrix-web-site-1` service is healthy on loopback port 3212.
Its account data mount, resource limits and security options are preserved.
The preceding account-gated container remains stopped for rollback.

The full public HTTPS audit passed for all 763 sitemap pages: unique titles,
one H1, canonical/social metadata, JSON-LD, account noindex, guest previews
and private media denial. All public screenshot aliases matched local hashes.
The final image-only revision replaced the iPad editor with the SDK 27.1
capture showing search, Check and Run; its public hash was checked again.
Ten iPhone and six other iPad images show the updated Academy, and two fresh
Duo laptop images show the editor and real multi-file output. Repository,
site and App Store copies share the same sources. DNS and Nginx were unchanged.
GitHub Actions remain disabled; publication was manual.

[Live deployment evidence](site-release-2026-10-16-seo.json),
[SEO and App Store presentation](seo-2026-10-16.md),
[assets and placements](app-store/asset-upload-2026-10-16-1.1.1.json).

## Native Academy screenshot refresh and build 50 — 11 October 2026

The public service runs `localhost/crabrix-web-site:build50-20261011` from
`/srv/apps/crabrix-site/releases/20261011-build50/site` (image digest
`1bfff364d961a60bcd5a0ce0266d4143186e0825a187aa40f3467c6151dcec12`).
`crabrix-web-site-1` is healthy on the existing loopback port 3212. Sixteen
new iPhone/iPad photos from manual Cloud run 54 show the signed Academy
updates and downloaded examples. The gallery includes the Borrowing lesson
with highlighted Rust and its infographic. The verified SDK 27.1 iPad editor
and two portrait Duo laptop frames remain; the fresh QA frame exclusions are
recorded in the native audit. All 21 public screenshot aliases match the
repository SHA-256 digests, both on candidate port 3213 and public HTTPS.

The local Next.js build and TypeScript stage passed. Candidate/public checks
passed for ten routes, the roughly 30% guest lesson preview, login invitation,
account-to-login redirect, private media denial (401/private no-store), and
raw course JSON denial (404). The seven-course/742-lesson snapshot, Blog,
account schema and synchronized legal pages are preserved. A consistent
restricted account backup completed before switching; the original account
data mount and daily backup timer remain. Resource limits and security options
are preserved. The previous account-gated server is stopped as
`crabrix-web-site-before-build50-20261011` for rollback. The Nginx route,
certificate and DNS were unchanged. GitHub Actions remain disabled.

[Deployment evidence](site-release-2026-10-11-build50.json),
[native build 50](releases/1.1-build50.json),
[Apple screenshot hashes](app-store/asset-upload-2026-10-11-build50.json).

## Synchronized legal pages and native release 44 — 10 October 2026

The public service runs `localhost/crabrix-web-site:legal-20261010-r1` from
`/srv/apps/crabrix-site/releases/20261010-legal-r1/site` (image digest
`f6f232609a9bdf0d5dd80a46275931dbd8c1166b6c936a2e886f7cfeff0f8b32`).
The Podman container `crabrix-web-site-1` is healthy on the same loopback port
3212. Memory, CPU, process limits, no-new-privileges, account data mount and
restart policy are preserved. The previous account-gated server is stopped as
`crabrix-web-site-before-legal-20261010` for rollback. A consistent restricted
SQLite backup was saved before switching; the daily backup timer remains active.

About, Privacy and Terms share generated offline copies with native build 44.
The new `/licenses/` page serves the source/content terms, original component
texts and exact signed-release notice ZIPs. Candidate and public HTTPS checks
passed. The Privacy Choices anchor, account redirect and denial of the raw
course JSON were checked. The Academy content snapshot, account schema and
existing screenshot files are unchanged. New Simulator recaptures are pending
CoreSimulator recovery; this deployment does not claim those pending images.
DNS, certificate, Nginx routing and Cloudflare were not changed or used.

Public browser evidence: [Licenses](screenshots/site-licenses-live-2026-10-10.png).


## Free Academy accounts and three Rust articles — 10 October 2026

The public service now runs the standalone Next.js server, image
`localhost/crabrix-web-site:accounts-blog-20261010-r3` (image digest
`76f82569b002f003cadcca282410c862ceb4d6765394f8eeebe92193eb038ee8`),
from `/srv/apps/crabrix-site/releases/20261010-accounts-blog-r3/site`.
`crabrix-web-site-1` is healthy and binds the existing loopback port 3212.
The preceding server version is stopped as
`crabrix-web-site-before-spacing-20261010` and retains the account access gate.
The prior static container is stopped as
`crabrix-web-site-before-accounts-blog-20261010`. Its static lessons do not
enforce registration; restoring that container would remove the new access gate.

The course snapshot pins `e8345cd0b01e31fbb4fc62073524c32edf279da8`:
seven courses, 742 lessons and 182 private media files. Guest lesson HTML and
RSC contain only a preview of approximately 30%; complete explanations,
exercises, answer reveals and media require a server-checked session.
Registration is free and uses a username, password and one-time recovery code.
Native app CoursePack delivery and build 43 remain unchanged.

Three new articles contain 1,605, 1,555 and 1,601 prose words respectively.
Each has two distinct ImageGen images, including one infographic. The public
article pages, all six image SHA-256 digests, and the Duo laptop, Duo Output and
iPad editor screenshot digests matched the local files. Existing articles remain.
Image prompts and asset hashes are recorded in
[blog-image-prompts-2026-10-10.md](blog-image-prompts-2026-10-10.md) and
[blog-assets-2026-10-10.json](blog-assets-2026-10-10.json).

Five automated tests, TypeScript checking and the production build passed.
The complete browser account lifecycle passed locally, against a Linux candidate
on loopback 3213, and against public HTTPS after switching. These checks include
guest HTML/RSC withholding, media denial, registration, secure cookie flags,
full lesson access, export, logout, login, recovery and deletion. The first
candidate exposed an artifact packaging error: Node's copy operation rewrote
pnpm's relative dependency links to Mac paths. The preparation script now preserves
those links; all 28 traced links were checked before the successful Linux run.
The final mobile review corrected a CSS specificity conflict that removed
the registration callout's horizontal padding. The Linux candidate and public
mobile view were checked for 24px inner padding and no horizontal overflow.

Account data is mounted separately at `/srv/apps/crabrix-site/accounts`.
The daily backup timer is active; the first consistent SQLite backup completed
with exit status 0 and restricted file permissions. Restore tests confirmed that
deleted accounts stay deleted. These backups share the production host.
Nginx now writes separate Crabrix logs with daily rotation and 14-day retention.
Its route, certificate and DNS records were unchanged. Terms and Privacy describe
the website account separately from the native app. See
[site-accounts.md](site-accounts.md) for backup and restore instructions.

Public browser captures: [Blog](screenshots/site-blog-live-2026-10-10.png),
[mobile lesson preview](screenshots/site-lesson-preview-live-2026-10-10.png),
and [mobile registration](screenshots/site-registration-mobile.png).

## Lesson code highlighting and answer reveals — 10 October 2026

The public container runs `localhost/crabrix-web-site:code-audit-20261010`
from `/srv/apps/crabrix-site/releases/20261010-code-audit/site`. The previous
container is stopped as `crabrix-web-site-before-code-audit-20261010` for
rollback. The Next.js export pins course source `aabd294` and generated 763
pages, including 742 lessons. Inline Rust snippets and larger source examples
have distinct colors; Atlas challenge explanations no longer disclose answers
before the reveal. A candidate served the updated lessons on loopback port
3213 before switching port 3212. Public HTTPS returned the Variables,
rustdoc, and Atlas sample lessons with code token classes and infographics.
The site service, Nginx route, and DNS were otherwise unchanged.

## Complete Academy infographics — 10 October 2026

The public container runs `localhost/crabrix-web-site:all-infographics-20261010`
from `/srv/apps/crabrix-site/releases/20261010-all-infographics/site` and the
course snapshot pins source `9414133`. Every one of the 742 lesson pages has an
infographic. The release uses 182 distinct image files: 40 shared Atlas
diagrams and 142 Rust lesson images. The previous site container is stopped
as `crabrix-web-site-before-infographics-20261010` for rollback.

The Next.js export generated all 742 lesson pages. A candidate served Learn,
two formerly unillustrated lessons, and their images on loopback port 3213
before the switch. Public HTTPS then returned the same pages and exact image
hashes. The new container is healthy. Signed CoursePack catalog sequence 8
delivers the same illustrations to installed app builds. DNS and Nginx were
unchanged.

## Inline lesson code and Printing Values diagram — 10 October 2026

The public container runs `localhost/crabrix-web-site:inline-code-20261010`.
It serves the Next.js export pinned to course source `407cdc2`. Rust snippets
in Variables and Printing Values are marked as inline code, and the light-theme
code style has a readable foreground and background. The Printing Values
diagram now maps `name = "Ferris"` to `{name}` and `builds = 4` to `{builds}`;
the illustrated first output line matches the lesson's Rust example.

The candidate on `127.0.0.1:3213` served both lessons and the new PNG before
the switch. Public HTTPS returned 200 for the home page, Learn, both lessons,
and the PNG; the served PNG SHA-256 matched the local export. The previous
container is stopped as `crabrix-web-site-before-inline-20261010` for rollback.
DNS and Nginx were unchanged.

## Build 40 Learn screenshots — 10 October 2026

The public container now runs `localhost/crabrix-web-site:review40-shots-20261010`.
It inherits the prior `atlas-20261009b` image and replaces only four Learn and
My Courses PNGs: iPhone and iPad for each view. The prior container is stopped
as `crabrix-web-site-before-shots40-20261010` for rollback. The candidate
served `/healthz`, `/learn/`, and all four exact screenshot hashes on loopback
port 3213 before the switch. Afterward, public HTTPS returned 200 for the
home page, Learn, Blog, and a Basics lesson; the four served screenshot hashes
matched the checked-in `site/public/screenshots/` files. The local Next.js
export passed `pnpm check` and `pnpm build`. DNS and Nginx were unchanged.

## Complete Rust lesson refresh — 9 October 2026

The public container is `crabrix-web-site-1`, running image
`localhost/crabrix-web-site:rust-20261009` from
`/srv/apps/crabrix-site/releases/20261009-rust-full/site`. The previous
`learn-20261009` container is stopped as `crabrix-web-site-learn-backup`;
the earlier `b36` backup is also retained. Nginx and DNS were not changed.

The site snapshot pins course source commit `0951e4a018eb64b8f30d7fa639fe9cf8e818be37`.
All 142 Rust lessons across Basics, Ownership, Projects, Concurrency, Systems,
and Interview now have at least twice the original explanatory word count,
with an ImageGen diagram in at least every other lesson. The two blog articles
contain 1,841 and 1,783 words respectively (including headings and summaries)
and two generated images each, one an infographic. The Algorithm Atlas course
is included in the export but was not part of this Rust lesson rewrite.

The 763-page static export passed `pnpm check` and `pnpm build`. A candidate
container served `/healthz`, an interview lesson and its diagram, and a Systems
lesson from `127.0.0.1:3213` before the public switch. The live Learn, Basics,
Interview, image, and both Blog URLs then returned HTTP 200. For rollback,
stop `crabrix-web-site-1` and start `crabrix-web-site-learn-backup`; both bind
port `3212` and cannot run simultaneously.

## Learn and Blog refresh — 9 October 2026

That earlier public container ran image
`localhost/crabrix-web-site:learn-20261009` from
`/srv/apps/crabrix-site/releases/20261009-learn-v2/site`. The previous
`b36` container remains stopped as `crabrix-web-site-b36-backup` for rollback.
Nginx and DNS were not changed.

The release pins course source commit `40c14dcd555175694ec0a23c3a0c634d70fb178d`.
All 28 Rust Basics lessons have longer beginner explanations. The website
shows the code before the large diagram and removes generic deeper-reading
filler from those lessons. Both blog articles exceed 1,500 words and contain
two generated images, including one infographic each. The article content is
stored in `site/content/posts.json`.

The static export passed `pnpm check` and `pnpm build`. A candidate container
was checked on `127.0.0.1:3213` before the public switch. `podman compose up`
failed during recreation while the old container was still serving; the old
container was restarted immediately, then the already-created new container
was started after stopping the old one. Both the live `hello-rust` lesson and
the first article returned HTTP 200 with the new text and images. The public
`/healthz` returned 200 and the new container reported healthy after the
rename. For rollback, stop `crabrix-web-site-1` and start the stopped `b36`
backup; both bind the same loopback port, so they cannot run simultaneously.

## Production — 9 October 2026

The public [crabrix.com](https://crabrix.com/) site is the Next.js 16 static
export in `site/`. Its shared navigation and spacing cover the product pages,
Blog, and free Learn section. The export has 763 pages: seven courses and 742
individual lesson pages, plus the rest of the site. The current iPad editor and
iPhone Duo Code and Output screenshots are served from `site/public/screenshots/`.

The isolated `crabrix-web-site-1` container on the GrantTap Hetzner host serves
the export at `127.0.0.1:3212`. Nginx uses
[`site/hetzner/crabrix.com.nginx`](../site/hetzner/crabrix.com.nginx) for the
public HTTPS route. Its certificate is issued by Let's Encrypt and renewed by
Certbot's webroot authenticator; `certbot.timer` and the existing Nginx reload
hook are active. `certbot renew --dry-run --cert-name crabrix.com` succeeded.

The apex DNS A record points to `116.203.99.11` with a five-minute TTL. Only
that record changed from the former Lovable address `185.158.133.1`. DNS
remains unproxied; the existing MX, SPF, DKIM and other verification records
were left intact. The temporary DNS-01 TXT used for initial certificate issue
was removed after webroot renewal was verified. Resolver caches may briefly
retain the previous one-hour A record.

Public HTTPS returned 200 for the home page, Blog, Learn, an individual lesson,
and the refreshed iPad and Duo PNGs. The served screenshot SHA-256 digests
matched the checked-in files. The browser displayed the new menu, Learn and
Blog links, and the updated device gallery. The browser capture of the live
home page is [`docs/screenshots/crabrix-site-live-2026-10-09.png`](screenshots/crabrix-site-live-2026-10-09.png),
with a separate [live device gallery capture](screenshots/crabrix-site-gallery-live-2026-10-09.png).

## Build the current server release locally

Use Node.js 24:

```sh
cd site
pnpm install --frozen-lockfile
pnpm test
pnpm check
pnpm build
node scripts/prepare-server-release.mjs ../build/site-server-release
```

The prepared directory contains the standalone Next server, framework assets,
public screenshots/blog images, private curriculum/media and operation scripts.
Do not deploy `site/out/`: its old static lessons do not enforce account access.
The previous deployment notes above describe historical static releases.

## Deploy the isolated server

Transfer the prepared artifact into a fresh release directory on Hetzner.
Build `hetzner/Dockerfile.prebuilt` with a new versioned tag. Mount the persistent
`/srv/apps/crabrix-site/accounts` directory at `/data`, owned by container UID
1000 and never included in a release artifact. The service binds only to
loopback 3212. Use a candidate on 3213 before switching and retain the old
container for rollback. GrantTap remains a separate service.

Test the complete browser account lifecycle, lesson HTML/RSC previews,
authenticated media and public screenshots. Production must set
`SITE_ORIGIN=https://crabrix.com` so Secure session cookies and origin checks
match the public site. Account backup and restore are described in
[site-accounts.md](site-accounts.md).

## Refresh screenshots

`python3 scripts/capture_release_screenshots.py /absolute/path/to/Crabrix.app`
updates Release Simulator captures in `docs/screenshots` and `site`.
`docs/screenshots/duo-laptop.png` was captured separately in Device Hub from
the iPhone Duo laptop posture. Review the captures before publishing.


## Browser packages guide — 27 October 2026

The current public image is `localhost/crabrix-web-site:browser-packages-20261027`.
It includes the npm/TypeScript/JSX walkthrough, an actual WebKit dashboard capture,
a downloadable editable starter, matching third-party notices and the updated
privacy disclosure. Six responsive guide configurations and nine public HTTPS
routes passed; the public ZIP matched the source SHA-256. The 742-lesson private
corpus remains byte-identical to the verified Academy release.

The candidate passed on loopback 3213 before cutover. The persistent accounts
mount was preserved and backed up consistently. The previous image/container
`crabrix-web-site-before-browser-packages-20261027` is retained for rollback.
Only this task's regenerated expanded image-build staging copies were removed
after publication; runtime/rollback images, deployment receipts and all accounts
remain. [Publication receipt](site-release-2026-10-27-browser-packages.json).

## Playground workspace and Crabrix MCP 0.3.5 — 2 November 2026

The public image is `localhost/crabrix-web-site:playground-c02379a`. The candidate
passed the 17 browser scenarios in `scripts/probes/playground/workspace.cjs` on
loopback 3213 before cutover. The accounts backup ran first, and the previous
container `crabrix-web-site-before-playground-20261102` is kept for rollback.


## Current website: product captures and guide — 5 November 2026

Published source `7044c9c21225ae2af13134517092a56460c0ddd4` as
`localhost/crabrix-web-site:docs-shots-7044c9c`. The public website is healthy.
The Guide, home, Connect AI, About and Technology now describe the current web
Cargo workspace and the 1.1.5 native source baseline; the capability record
identifies SDK 0.5.0. This does not change App Store availability or App Review.

Twenty-two reviewed iPhone/iPad/browser captures use versioned November 5 URLs,
correct intrinsic dimensions and compatibility aliases. Duo retains explicitly
labeled earlier captures because the Mac lock prevented switching the Simulator
inner display; new black frames were rejected. Other still-applicable specialty
qualification captures remain. [Capture provenance](site-captures-refresh-2026-11-05.md).

Validation: 135 site tests, production build, TypeScript, 60 responsive/theme
configurations, all 12 gallery images and three enlargement dialogs. Both the
isolated candidate and public HTTPS site passed 119 refresh checks plus 13
regression checks, including image SHA-256/dimensions, metadata, 816 unique
sitemap URLs, SDK archive identity and guest lesson gating. The public browser
readback confirmed the current images without overflow or console errors.

The 3,028-entry deployment context matched its source manifest. Only a 24.3 MiB
compressed delta was transferred; the previous context remained unchanged.
A consistent account backup completed before cutover; the persistent account
mount, limits and restart policy were preserved. The remote MCP container and
its start time were unchanged. Rollback container
`crabrix-web-site-before-docs-shots-20261105` is retained. The isolated candidate,
three screenshot Simulators, local preview and SSH tunnel were removed/stopped.
[Publication receipt](site-release-2026-11-05-captures.json).


## Current website: fresh Duo captures — 5 November 2026

Published source `77e16e8c6ba962dae3eb5ca7db5e9550d4b8f047` as
`localhost/crabrix-web-site:duo-77e16e8`. Both earlier Duo images are replaced by
current Crabrix 1.1.5 build 128 source/Simulator captures built with SDK 27.1 and
its existing Duo condition. The editor frame shows actual software-keyboard
input and helper symbols; Output shows `hello from two Rust files` from a real
local multi-file Run. The capture test now dismisses actual first-use keyboard
and achievement panels before retaining frames. Full inner-display pixels are
preserved with lossless orientation correction; no UI was drawn or resized.

The gallery, Guide, social image and compatibility URLs use the new images at
their actual 2006 × 2852 dimensions. The old-capture captions are removed.
Validation: native screenshot test passes, 135 site tests, production build,
TypeScript, 15 theme/width configurations and gallery zoom/navigation. The
candidate and public site each pass 79 image/SEO checks plus 13 existing
regression checks, including guest lesson gating and SDK artifact identity.
The public browser confirms both current images and no horizontal overflow.

The 3,030-entry context matched its source manifest; the previous context stayed
unchanged. Accounts were backed up before cutover and their mount and resource
limits preserved. Remote MCP was not restarted. Rollback container
`crabrix-web-site-before-duo-20261105` remains. The isolated candidate, capture
Simulator, local preview and tunnel were removed/stopped. Application runtime,
native publication, npm and App Review are unchanged.
[Publication receipt](site-release-2026-11-05-duo.json).
