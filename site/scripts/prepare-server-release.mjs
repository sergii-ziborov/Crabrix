import { cpSync, mkdirSync, rmSync, readFileSync } from 'node:fs';
import { resolve, join } from 'node:path';
const toolchain = JSON.parse(readFileSync('lib/playground-toolchain.json', 'utf8'));
for (const asset of [toolchain.compiler, toolchain.sysroot]) {
  const bytes = readFileSync('public' + asset.url);
  const { createHash } = await import('node:crypto');
  if (bytes.length !== asset.bytes || createHash('sha256').update(bytes).digest('hex') !== asset.sha256) throw new Error('Stage the pinned Playground assets with scripts/prepare_browser_playground.py before packaging a release.');
}
// A recorded SDK archive must be the staged file; without one, /ai/ links to npm instead.
const sdk = JSON.parse(readFileSync('lib/mcp-download.json', 'utf8'));
if (sdk.archive) {
  const { createHash } = await import('node:crypto');
  const file = `public/downloads/${sdk.packageName}-${sdk.version}`;
  const bytes = readFileSync(`${file}.tgz`);
  if (bytes.length !== sdk.archive.bytes || createHash('sha256').update(bytes).digest('hex') !== sdk.archive.sha256) throw new Error(`Stage ${file}.tgz matching lib/mcp-download.json before packaging a release.`);
  for (const suffix of ['-NOTICES.txt', '-LICENSE.txt', '-ASSETS-LICENSE.txt']) readFileSync(file + suffix);
} else {
  console.warn(`No crabrix-${sdk.version}.tgz is recorded in lib/mcp-download.json; /ai/ links to npm for the SDK.`);
}
const destination = resolve(process.argv[2] || '../build/site-server-release');
rmSync(destination, { recursive: true, force: true });
mkdirSync(destination, { recursive: true });
// pnpm links inside the traced tree must remain relative when shipped to Linux.
// Node's default cp behaviour rewrites them to paths on the build computer.
cpSync('.next/standalone', join(destination, 'standalone'), { recursive: true, verbatimSymlinks: true });
cpSync('.next/static', join(destination, 'static'), { recursive: true });
cpSync('public', join(destination, 'public'), { recursive: true });
cpSync('hetzner', join(destination, 'hetzner'), { recursive: true });
cpSync('compose.prebuilt.yaml', join(destination, 'compose.prebuilt.yaml'));
mkdirSync(join(destination, 'scripts'));
cpSync('scripts/backup-accounts.mjs', join(destination, 'scripts/backup-accounts.mjs'));
console.log('Prepared standalone server release:', destination);
