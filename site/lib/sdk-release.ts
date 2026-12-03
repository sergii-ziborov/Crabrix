import release from "./mcp-download.json" with { type: "json" };

/**
 * The Crabrix SDK + MCP release the site tells people to install: `npx crabrix@…`, `npm install`,
 * `cargo add`, `go get`, bootstrap.json, /ai/, /guide/, /learn/with-ai/, Connect AI and
 * public/llms.txt. The version is written once, in lib/mcp-download.json; a test checks llms.txt.
 *
 * "archive" is the same npm tarball mirrored in public/downloads/ with its notices. Stage it
 * as crabrix-<version>.tgz (+ -NOTICES.txt, -LICENSE.txt, -ASSETS-LICENSE.txt) and record
 * its bytes, sizeLabel and sha256; until then it is null and /ai/ links to npm instead.
 * scripts/prepare-server-release.mjs verifies a recorded archive before packaging.
 */
export type SdkArchive = {
  bytes: number; sizeLabel: string; sha256: string;
  url: string; noticesURL: string; licenseURL: string; assetsLicenseURL: string;
};

export const SDK_VERSION: string = release.version;

const recorded = release.archive as { bytes: number; sizeLabel: string; sha256: string } | null;
const file = `/downloads/${release.packageName}-${SDK_VERSION}`;

export const sdkRelease = {
  version: SDK_VERSION,
  packageName: release.packageName,
  repository: release.repository,
  npmUrl: `https://www.npmjs.com/package/${release.packageName}/v/${SDK_VERSION}`,
  rust: { crate: release.rust.crate, version: SDK_VERSION },
  go: { module: release.go.module, version: `v${SDK_VERSION}` },
  archive: recorded ? {
    ...recorded, url: `${file}.tgz`, noticesURL: `${file}-NOTICES.txt`,
    licenseURL: `${file}-LICENSE.txt`, assetsLicenseURL: `${file}-ASSETS-LICENSE.txt`,
  } satisfies SdkArchive : null,
};
