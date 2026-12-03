import Link from "next/link";
import { pageMetadata, breadcrumbs } from "@/lib/seo";
import { StructuredData } from "@/components/structured-data";
import { SyntaxCode } from "@/components/SyntaxCode";
import { sdkRelease as download } from "@/lib/sdk-release";
import { screenshotAsset } from "@/lib/screenshots";
import "./mcp.css";

export const metadata = pageMetadata({ title: "Connect AI to Crabrix: encrypted MCP for Claude, Codex, Cursor and Grok", description: "Give Claude, Codex, Cursor or Grok its own link to an end-to-end encrypted, temporary Rust Playground. Crabrix MCP, remote MCP with nothing to install, and SDKs for JavaScript, Rust and Go. Code runs on your device.", path: "/ai/", modifiedDate: "2026-11-24" });

function ProductCapture({ name, caption, alt, width, height }: { name: string; caption: string; alt: string; width: number; height: number }) {
  const image = screenshotAsset(name, width, height);
  return <figure><a href={image.src} target="_blank" rel="noreferrer"><img src={image.src} width={image.width} height={image.height} alt={alt} loading="lazy" /></a><figcaption>{caption}</figcaption></figure>;
}

export default function ConnectAIPage() {
  return <div className="site-shell mcp-page">
    <StructuredData data={breadcrumbs([{ name: "Home", path: "/" }, { name: "Connect AI", path: "/ai/" }])} />
    <StructuredData data={{"@context":"https://schema.org","@type":"SoftwareSourceCode",name:"Crabrix SDK",codeRepository:download.repository,programmingLanguage:["TypeScript","Rust","Go"],runtimePlatform:"Node.js 22+",license:"https://opensource.org/license/mit",url:"https://crabrix.com/ai/",description:"Standalone SDK and MCP server for temporary encrypted Rust Playgrounds and explicitly permitted client-local execution."}} />
    <section className="mcp-hero">
      <div><p className="eyebrow">Your AI. Your editor. One shared Playground.</p>
        <h1>Ask your agent.<br /><span className="mcp-gradient">See it in Crabrix.</span></h1>
        <p className="lede">Give your agent its own link to an end-to-end encrypted Rust workspace. It edits next to you in the browser or the Crabrix app, and code runs on your device only when you allow it. Works with Claude, Codex, Cursor, Grok and other MCP clients.</p>
        <div className="cta-row">{download.archive
          ? <a className="btn" href={download.archive.url} download>Download SDK + MCP ↓</a>
          : <a className="btn" href={download.npmUrl} target="_blank" rel="noreferrer">SDK + MCP on npm ↗</a>}<a className="btn ghost" href="#setup">Set up MCP →</a></div>
        <p className="mcp-download-note">v{download.version}{download.archive ? ` · ${download.archive.sizeLabel}` : ""} · Node.js 22+ · MIT SDK code · no account</p>
      </div>
      <div className="mcp-preview" aria-label="Illustration of an agent editing a shared Rust project">
        <div className="mcp-example-label">Example workflow</div>
        <div className="mcp-task"><span className="mcp-spark" aria-hidden="true">✦</span><div><strong>You ask your agent</strong><p>“Add a Fibonacci function and show me how it works.”</p></div></div>
        <div className="mcp-connection" aria-hidden="true"><span>computer</span><i /><span>encrypted room</span><i /><span>browser or app</span></div>
        <div className="mcp-code-window"><div className="mcp-code-title"><span>main.rs</span><span className="mcp-peer-dot">Agent · Crabrix</span></div>
          <SyntaxCode code={'fn fibonacci(n: u32) -> u64 {\n    let (mut a, mut b) = (0, 1);\n    for _ in 0..n {\n        (a, b) = (b, a + b);\n    }\n    a\n}\n\nfn main() {\n    println!("{}", fibonacci(10));\n}'} />
          <div className="mcp-device-action"><span>Shared source. Ready in your editor.</span><span>▶ Run locally</span></div>
        </div>
      </div>
    </section>
    <div className="mcp-facts"><div><strong>One room</strong><span>agents, browser and optional app</span></div><div><strong>1 hour</strong><span>default lifetime · up to 24 hours</span></div><div><strong>Local Run</strong><span>your device executes the code</span></div></div>
    <section id="encryption" className="mcp-section"><div className="eyebrow">Encrypted end to end</div><h2>The key stays in your link.</h2>
      <div className="mcp-feature-grid mcp-grid-2">
        <article className="mcp-feature"><span aria-hidden="true">🔒</span><h3>Encrypted on your device</h3><p>The browser, the Crabrix app and Crabrix MCP encrypt every room with AES-256-GCM before anything is sent. The relay only forwards ciphertext and keeps it in memory until the room ends. No account, no project storage.</p></article>
        <article className="mcp-feature"><span aria-hidden="true">#</span><h3>The key never travels</h3><p>It sits after <code>#</code> in the link, the part browsers and HTTP clients never send. The relay cannot read your code. The one exception is a remote MCP connection you choose for an agent on the website, and you are asked first.</p></article>
        <article className="mcp-feature"><span aria-hidden="true">⇄</span><h3>Links for people, links for agents</h3><p><strong>Share</strong> gives people a link to the live editor. <strong>Connect AI</strong> gives an agent its own link with the same access, edit or view only, and the same expiry. An agent link cannot create other links.</p></article>
        <article className="mcp-feature"><span aria-hidden="true">▶</span><h3>Code runs where you allow it</h3><p>The relay never compiles or runs code. An agent can start Run or Debug only on a browser or device where a person approved it, for up to ten minutes. Supported shared jobs can report a bounded output preview; receiving it never starts another client’s compiler.</p></article>
      </div>
    </section>
    <section className="mcp-section"><div className="eyebrow">A participant in your editor</div><h2>A useful pair of hands, right where you work.</h2>
      <div className="mcp-feature-grid">
        <article className="mcp-feature"><span aria-hidden="true">⌘</span><h3>Make the change</h3><p>Claude reads a file, edits the current revision and sends the change to everyone in the room. The web and native editors show the actual shared source.</p></article>
        <article className="mcp-feature"><span aria-hidden="true">↗</span><h3>Point to the code</h3><p>A named selection shows which part Claude is explaining. Human selections also reach the MCP client, including Unicode text.</p></article>
        <article className="mcp-feature"><span aria-hidden="true">◇</span><h3>Keep your place</h3><p>If another participant changes the project first, the proposed edit is rejected. Claude reads the new revision before trying again.</p></article>
      </div>
    </section>
    <section className="mcp-section"><div className="eyebrow">The actual shared editor</div><h2>Code arrives. Your tools stay local.</h2><p className="section-lede">Fresh captures from the current web Playground and Crabrix 1.1.5 source build: a demo Crabrix SDK agent shares code and selections, while the native debugger inspects values locally. These are real editor captures; the SDK participant is a scripted demonstration, not a model-generated result.</p>
      <div className="mcp-captures">
        <ProductCapture name="mcp-iphone-selection" width={1206} height={2622} alt="Crabrix 1.1.5 Simulator editor displaying a named selection from a Crabrix SDK participant" caption="5 November · iPhone Simulator: shared Rust source and a selection from the demo SDK agent. Open to zoom." />
        <ProductCapture name="mcp-ipad-local-debug" width={2064} height={2752} alt="Crabrix 1.1.5 iPad Simulator debugger inspecting real String, Vec and local structure values" caption="5 November · iPad Simulator: real String, Vec and structure values in the local debugger. This frame is a local Debug fixture. Open to zoom." />
      </div>
      <div className="mcp-browser-capture"><ProductCapture name="playground-shared-browser" width={1440} height={1000} alt="Current web Playground showing a named source selection from the Crabrix SDK" caption="5 November · browser: the same SDK selection reaches the live editor. Editing source does not run it. The temporary demo room was ended after capture." /></div>
    </section>
    <section id="new" className="mcp-section"><div className="eyebrow">Since 0.6.0</div><h2>Your agent can teach you Rust.</h2>
      <div className="mcp-feature-grid">
        <article className="mcp-feature"><span aria-hidden="true">✎</span><h3>Crabrix Academy over MCP</h3><p>Read-only <code>crabrix_academy_*</code> tools find real lessons, exercises, hints, Examples and learning paths. Your agent teaches; you write the code.</p></article>
        <article className="mcp-feature"><span aria-hidden="true">☁</span><h3>Remote or local</h3><p>Add <code>https://crabrix.com/mcp/academy</code> as a remote MCP server with no sign-in, or run <code>npx -y crabrix@{download.version} academy</code>. Room tools and agent links work exactly as before.</p></article>
        <article className="mcp-feature"><span aria-hidden="true">✓</span><h3>Honest progress</h3><p>An agent&rsquo;s review is &ldquo;AI reviewed&rdquo;, never a pass. Only Crabrix checks record progress, and a learning state you bring only ever adds lessons.</p></article>
      </div>
      <p><Link href="/learn/with-ai/">Learn Rust with your AI agent →</Link></p>
    </section>
    <section id="agent-links" className="mcp-section"><div className="eyebrow">Since 0.5.0</div><h2>Every agent gets its own link.</h2>
      <div className="mcp-feature-grid">
        <article className="mcp-feature"><span aria-hidden="true">⇄</span><h3>Agent links</h3><p>Connect AI gives agents a separate link from the one you share with people, with the same access and expiry. <code>crabrix_handoff</code> returns both.</p></article>
        <article className="mcp-feature"><span aria-hidden="true">✦</span><h3>Setup for your agent</h3><p>Pick Claude, Codex, Cursor or Grok in Connect AI and follow its steps, with the real link already in every command. Cursor installs with one click.</p></article>
        <article className="mcp-feature"><span aria-hidden="true">☁</span><h3>Nothing to install</h3><p>An agent in the browser, such as Claude or Grok, can add the agent link as a remote MCP server. Crabrix tells you what that means before it shows the link.</p></article>
        <article className="mcp-feature"><span aria-hidden="true">#</span><h3>Local agent links from the app</h3><p>The Crabrix app gives links with the key after <code>#</code>. They work only with Crabrix MCP on the agent&rsquo;s computer, so no server can read the room.</p></article>
        <article className="mcp-feature"><span aria-hidden="true">⌂</span><h3>Run the remote MCP yourself</h3><p><code>crabrix serve-http</code> serves agent links behind your own TLS proxy, as crabrix.com does.</p></article>
        <article className="mcp-feature"><span aria-hidden="true">✓</span><h3>crabrix doctor</h3><p>Checks the version, Node, DNS, TLS, proxy settings and the relay without opening a room. Add <code>--json</code> for scripts.</p></article>
      </div>
    </section>
    <section id="setup" className="mcp-section"><div className="eyebrow">Connect your agent</div><h2>Two ways in. Choose one for each agent.</h2>
      <ol className="mcp-steps">
        <li><div className="mcp-step-heading"><span>01</span><h3>Install Crabrix MCP on your computer</h3></div><p>Recommended. The bridge decrypts the room on your computer and joins it as a named participant, so the key never reaches a server. Install it once; it needs <strong>Node.js 22 or newer</strong> and no account.</p>
          <h4>Claude Code</h4><p>The plugin registers the MCP server and adds a handoff skill. Do not add a second server by hand.</p><SyntaxCode language="shell" code={`/plugin marketplace add sergii-ziborov/crabrix-sdk\n/plugin install crabrix@crabrix`} />
          <h4>Codex</h4><SyntaxCode language="shell" code={`codex mcp add crabrix -- npx -y crabrix@${download.version}`} />
          <h4>Cursor and other clients that run local MCP servers</h4><p>Add this entry to <code>~/.cursor/mcp.json</code> or your client&rsquo;s MCP configuration, then restart it.</p><SyntaxCode language="json" code={`{\n  "mcpServers": {\n    "crabrix": {\n      "command": "npx",\n      "args": ["-y", "crabrix@${download.version}"]\n    }\n  }\n}`} />
          <h4>Still using crabrix-playground-mcp?</h4><p>It is the older name of this bridge. Remove that server and add one of the above, so the two do not join a room as separate participants. Existing room links keep working.</p>
          <p className="mcp-small">Check your setup with <code>npx -y crabrix@{download.version} doctor</code>. Machine-readable setup: <a href="/ai/bootstrap.json">bootstrap.json</a>.</p></li>
        <li><div className="mcp-step-heading"><span>02</span><h3>Or connect without installing</h3></div><p>For agents in the browser, such as Claude and Grok, or when you cannot install anything. In the <Link href="/playground/">web Playground</Link>, choose <strong>Connect AI</strong>, pick your agent and follow its steps; the agent link is filled into every command.</p>
          <ul className="mcp-client-list">
            <li><strong>Claude</strong> (claude.ai, desktop, mobile): Customize → Connectors → <strong>+</strong> → Add custom connector, then paste the agent link.</li>
            <li><strong>Claude Code</strong>: <code>claude mcp add --transport http crabrix-room &lt;agent link&gt;</code></li>
            <li><strong>Codex</strong>: <code>codex mcp add crabrix-room --url &lt;agent link&gt;</code></li>
            <li><strong>Cursor</strong>: <strong>Add to Cursor</strong> in Connect AI, or the link as a server <code>url</code> in <code>~/.cursor/mcp.json</code>.</li>
            <li><strong>Grok</strong> (grok.com): Connectors → New connector → Custom, then paste the agent link. Custom connectors may need a paid plan.</li>
            <li><strong>Any other client</strong>: add the link as a remote MCP server (Streamable HTTP, no sign-in).</li>
          </ul>
          <p>Crabrix asks before it shows this link. While an agent is connected this way, Crabrix&rsquo;s server decrypts that room in memory to serve it. It logs nothing, stores nothing and runs no code, and the session ends when the agent disconnects, after 30 idle minutes or with the room. The project is not made public. This option exists only on the website; agent links from the Crabrix app work only with Crabrix MCP.</p></li>
        <li><div className="mcp-step-heading"><span>03</span><h3>Get a link for your agent</h3></div><p>In the web Playground choose <strong>Connect AI</strong>, or in the Crabrix app open Share → <strong>Connect AI agent</strong>, and copy the agent link. Share links are for people; agent links are for agents. You can also ask an agent with Crabrix MCP to create a Playground and give you its link to open.</p><p>Give an agent link only to an agent you want to read this room, and with edit access, change it. It stops working when the room ends.</p></li>
        <li><div className="mcp-step-heading"><span>04</span><h3>Give your agent a task. Watch it work.</h3></div><blockquote>Connect to this Crabrix Playground: [paste your agent link]. Read the current source, add a Fibonacci function, and highlight the part you changed. Preserve everyone else’s work.</blockquote><p>The agent appears as <strong>Agent · Crabrix</strong>. Watch its code and selection in the browser or the app. Use Run or Debug yourself, or ask the agent to discover local clients. On the selected client, compare its device and controller keys, choose operations and press <strong>Allow selected operations</strong>. Save a local copy before the room expires.</p></li>
      </ol>
    </section>
    <section id="sdk" className="mcp-section"><div className="eyebrow">A library, not only an MCP command</div><h2>Use Crabrix in your own agent.</h2><p className="section-lede">No phone app is required. All three APIs use the same local protocol core and require Node.js 22+. Rust and Go embed the bridge; they do not need a global npm install. Code is MIT; brand artwork and app screenshots retain separate terms.</p>
      <div className="mcp-feature-grid">
        <article className="mcp-feature"><span aria-hidden="true">JS</span><h3>JavaScript / TypeScript</h3><p>Import the library directly. ESM, CommonJS and self-contained TypeScript declarations are included.</p><SyntaxCode language="shell" code={`npm install crabrix@${download.version}`} /><p><a href="https://www.npmjs.com/package/crabrix" target="_blank" rel="noreferrer">npm package ↗</a></p></article>
        <article className="mcp-feature"><span aria-hidden="true">🦀</span><h3>Rust SDK</h3><p>Typed source, revision, handoff and runtime calls through bounded local stdio. The crate is published on crates.io; Node.js 22+ runs its embedded protocol core.</p><SyntaxCode language="shell" code={`cargo add ${download.rust.crate}@${download.rust.version}`} /><p><a href="https://crates.io/crates/crabrix" target="_blank" rel="noreferrer">crates.io package ↗</a> · <a href="https://docs.rs/crabrix/latest/crabrix/" target="_blank" rel="noreferrer">Rust API docs ↗</a></p></article>
        <article className="mcp-feature"><span aria-hidden="true">Go</span><h3>Go SDK</h3><p>Connect a Go application or agent to Crabrix Rust Playgrounds. Context-aware calls, bounded transport and explicit cleanup use the same source and execution permission rules.</p><SyntaxCode language="shell" code={`go get ${download.go.module}@${download.go.version}`} /><p><a href="https://github.com/sergii-ziborov/crabrix-sdk/tree/main/go/crabrix" target="_blank" rel="noreferrer">Go source and instructions ↗</a></p></article>
      </div>
      <SyntaxCode language="typescript" code={'import { Crabrix } from "crabrix";\n\nconst agent = new Crabrix({ name: "Review agent" });\ntry {\n  await agent.create({ name: "Rust exercise", lifetimeMinutes: 60 });\n  const file = await agent.read("main.rs");\n  await agent.apply({\n    expectedRevision: file.revision,\n    changes: [{ path: file.path, text: file.text + "// reviewed\\n" }],\n  });\n  const handoff = await agent.share("edit");\n  // Deliver handoff.link only to an intended recipient.\n  // Show handoff.expiresAt alongside your share action.\n} finally {\n  agent.close();\n}'} />
      <p className="section-lede"><a href={download.repository} target="_blank" rel="noreferrer">Public GitHub repository ↗</a> · <Link href="/blog/crabrix-sdk-javascript-rust-go-agent-handoff/">SDK integration walkthrough</Link> · <Link href="/blog/rust-coding-interviews-shared-playground-agents/">Run a shared Rust interview</Link> · <Link href="/blog/crabrix-mcp-two-agents-local-rust-workflows/">Two agents: development, review and learning</Link></p>
    </section>
    <section className="mcp-section mcp-split"><div><div className="eyebrow">Small, temporary, shared</div><h2>Your room stays yours.</h2><p>The relay holds AES-256-GCM ciphertext in memory. Crabrix MCP decrypts on your computer with the key after <code>#</code> in your link. Only an agent you connect through remote MCP on the website is served by Crabrix&rsquo;s server, which then decrypts that room in memory while the agent is connected. Your agent and its model provider receive the source the agent reads; their own data policies apply.</p><p>Up to four participants, 16 text files, 64 KiB per file and 128 KiB in total. No images, package archives or credentials are transferred. Rooms expire after the chosen lifetime; a server restart can end one earlier. There is no account storage.</p><p><code>crabrix_disconnect</code> removes the bridge’s participant and releases its in-memory document. It does not close the other editors. The room creator can end the room from Share.</p></div>
      <div className="mcp-scope"><h3>Included in this bridge</h3><ul><li>Connect to an authorized room</li><li>Create a Playground and get its private link</li><li>Read current source, expiry and participants</li><li>Read a full source snapshot and explicitly hand off an edit/view link</li><li>Apply changes with a revision check</li><li>Show and receive editor selections</li><li>End a room created by this bridge</li><li>Request local Check, Build, Run and Debug on one explicitly permitted client</li><li>Read real diagnostics, output and paused locals; Step, Continue and Stop the owned job</li></ul><p>Ask Claude to end a bridge-created room before disconnecting if you want to close it early. An ordinary edit link does not grant ownership.</p><p>Execution stays on the selected device/browser. MCP permission starts off, lasts at most ten minutes and can be revoked. Shared execution accepts manifest-free standard-library Rust and local modules; it never attaches private project inputs or downloads packages. There is no shell, filesystem, Git push or backend execution.</p></div>
    </section>
    <section className="mcp-section"><div className="eyebrow">Explicit permission. Local execution.</div><h2>One participant runs. Everyone can see the result.</h2><div className="mcp-feature-grid">
      <article className="mcp-feature"><span aria-hidden="true">⌁</span><h3>Choose the client</h3><p>Use the current web Playground or Crabrix 1.1.3 build 120 or newer. Older apps still edit source together. Names are labels: compare the full controller/device keys in Share before allowing execution. In the browser, use Check once to prepare the verified compiler yourself.</p></article>
      <article className="mcp-feature"><span aria-hidden="true">◇</span><h3>Inspect actual work</h3><p>Build never runs main. Run and Debug return an owned job; your assistant reads its real status and paged output. Debug supports String, Vec and concrete local structures, stepping and breakpoints. Jobs stop after two minutes including pauses. Source changes stop stale work; backgrounding, disconnect or expiry revoke permission.</p></article>
      <article className="mcp-feature"><span aria-hidden="true">↗</span><h3>Output travels. Execution stays.</h3><p>A supported shared-profile Run can add a reported output preview to another participant’s Output panel. Your compiler and debugger stay idle, and the report cannot award lesson progress or verify your project. Previews are bounded and may truncate; full owned output stays on the executing client. Manual browser Cargo results stay local, outside this manifest-free MCP profile. The native app keeps its separate offline Cargo and Rust + Web features.</p></article>
    </div><p className="section-lede">The relay carries encrypted messages only. Code, comments and program output remain untrusted project data. No arbitrary watch expressions, implicit toolchain/package downloads, private files, stdin or host environment enter the MCP execution profile.</p></section>
    <section className="mcp-section mcp-download-panel"><div><div className="eyebrow">Crabrix SDK + MCP · v{download.version}</div><h2>Bring your AI into the room.</h2><p>A JavaScript/TypeScript library and MCP executable, with Rust and Go bindings in the public repository. No model subscription or API key is included.</p></div><div className="cta-row">{download.archive
        ? <a className="btn" href={download.archive.url} download>Download bridge ↓</a>
        : <a className="btn" href={download.npmUrl} target="_blank" rel="noreferrer">crabrix@{download.version} on npm ↗</a>}<Link className="btn ghost" href="/playground/">Open Playground →</Link></div>
      {download.archive
        ? <details><summary>Verify your download</summary><p>SHA-256</p><code className="mcp-digest">{download.archive.sha256}</code><p><a href={download.archive.noticesURL}>Third-party notices</a> · <a href={download.archive.licenseURL}>MIT code license</a> · <a href={download.archive.assetsLicenseURL}>Brand and screenshot terms</a></p></details>
        : <p className="mcp-small">Third-party notices, the MIT code license and the brand and screenshot terms are in the package and the <a href={download.repository} target="_blank" rel="noreferrer">public repository</a>.</p>}
    </section>
  </div>;
}
