#!/usr/bin/env node
// Builds aipaygen.mcpb: stages manifest + server entry + a copy of the aipaygen-mcp bridge, then packs it.
// Usage: node mcpb/build.mjs [output.mcpb]   (default: mcpb/dist/aipaygen.mcpb)
// Needs network once, to fetch the pinned @anthropic-ai/mcpb packer through npx.
import { cpSync, mkdirSync, mkdtempSync, readFileSync, rmSync, statSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { spawnSync } from "node:child_process";

const MCPB_CLI = "@anthropic-ai/mcpb@2.1.2";
const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, "..");
const out = resolve(process.argv[2] || join(here, "dist", "aipaygen.mcpb"));
const readJson = (p) => JSON.parse(readFileSync(p, "utf8"));

const manifest = readJson(join(here, "manifest.json"));
const npmVersion = readJson(join(root, "npm", "aipaygen-mcp", "package.json")).version;
if (manifest.version !== npmVersion) {
  console.error(`mcpb/manifest.json version ${manifest.version} != npm/aipaygen-mcp/package.json version ${npmVersion}. Update the manifest.`);
  process.exit(1);
}

const stage = mkdtempSync(join(tmpdir(), "aipaygen-mcpb-"));
try {
  mkdirSync(join(stage, "server"));
  cpSync(join(here, "manifest.json"), join(stage, "manifest.json"));
  cpSync(join(here, "server", "index.mjs"), join(stage, "server", "index.mjs"));
  cpSync(join(root, "npm", "aipaygen-mcp", "bin", "aipaygen-mcp.js"), join(stage, "server", "aipaygen-mcp.mjs"));
  cpSync(join(root, "npm", "aipaygen-mcp", "LICENSE"), join(stage, "LICENSE"));
  cpSync(join(here, "icon.png"), join(stage, "icon.png"));
  mkdirSync(dirname(out), { recursive: true });
  const run = (args) => spawnSync("npx", ["-y", MCPB_CLI, ...args], { stdio: "inherit", shell: process.platform === "win32" });
  for (const args of [["validate", join(stage, "manifest.json")], ["pack", stage, out]]) {
    const r = run(args);
    if (r.status !== 0) process.exit(r.status || 1);
  }
  console.log(`built ${out} (${statSync(out).size} bytes, version ${npmVersion})`);
} finally {
  rmSync(stage, { recursive: true, force: true });
}
