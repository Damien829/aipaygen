# MCP clients (Claude Desktop, Claude Code, Cursor)

Remote server: `https://mcp.aipaygen.com/mcp` (Streamable HTTP, `Authorization: Bearer apg_...`).

1. Get a free trial key (shown once): `curl -s -X POST https://aipaygen.com/v1/keys`
2. `cp .env.example .env`, set `AIPAYGEN_API_KEY`, then `export AIPAYGEN_API_KEY=apg_...` in your shell.
3. Claude Code: `sh claude-code.sh` (or drop `claude-code.mcp.json` in your project as `.mcp.json`).
4. Cursor: copy `cursor.mcp.json` to `.cursor/mcp.json` (project) or `~/.cursor/mcp.json` (global).
5. Claude Desktop: merge `claude_desktop_config.json` into your config (Settings > Developer > Edit Config); paste your key in `env`. It uses `mcp-remote` since Desktop reads stdio servers from this file.
6. Check the endpoint first: `sh check.sh` prints the initialize reply and the tool names `web_search`, `page_to_markdown`, `generate_image`, `stock_quote`.
7. Try: "Use aipaygen to get a stock quote for AAPL" (`stock_quote`, $0.001) or "search the web for x402" (`web_search`, $0.005).
Without a key, paid tools answer with an x402 quote instead of data.
