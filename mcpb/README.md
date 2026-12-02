# AIPayGen for Claude Desktop (MCPB bundle)

One-click install of the AIPayGen tools in Claude Desktop. Download
[aipaygen.mcpb](https://github.com/Damien829/aipaygen/releases/latest/download/aipaygen.mcpb), open it, and click Install.
The API key field is optional: without a key a few calls a day are free; get a free key with $0.25 of trial credit at
[aipaygen.com](https://aipaygen.com). The key is stored by Claude Desktop as a sensitive setting.

The bundle holds no dependencies. `server/index.mjs` starts a copy of the `aipaygen-mcp` stdio bridge
(`npm/aipaygen-mcp/bin/aipaygen-mcp.js`), which relays to `https://mcp.aipaygen.com/mcp` using Claude Desktop's built-in Node.

## Build

```
node mcpb/build.mjs [output.mcpb]     # default mcpb/dist/aipaygen.mcpb; needs network to fetch the pinned packer
```

The build fails if `manifest.json` `version` differs from `npm/aipaygen-mcp/package.json`: bump both together.
The `mcpb-release` workflow builds and attaches `aipaygen.mcpb` to each published GitHub release.
