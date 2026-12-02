// Entry point of the AIPayGen MCPB bundle. Starts the bundled aipaygen-mcp stdio bridge
// (a copy of npm/aipaygen-mcp/bin/aipaygen-mcp.js, added at build time by build.mjs).
// The API key is optional: an empty or unsubstituted value means keyless free calls.
const key = (process.env.AIPAYGEN_API_KEY || "").trim();
if (!key || key.startsWith("${")) delete process.env.AIPAYGEN_API_KEY;
await import("./aipaygen-mcp.mjs");
