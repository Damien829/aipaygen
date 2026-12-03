# Installing the AIPayGen MCP server (for AI coding agents)

AIPayGen is a remote MCP server with about 108 pay-per-call tools: web search, page to markdown, image generation, domain reports, crypto checks and more. There's nothing to clone or build.

## 1. Get a key (optional, free)

The tool list and a few calls a day on `page_to_markdown` and `web_search` work with no key. For everything else, create a free key with $0.25 of trial credit (no card):

```bash
curl -X POST https://aipaygen.com/v1/keys
```

The response contains `api_key` (starts with `apg_`). Ask the user to keep it; it's shown only once.

## 2. Add the server

Preferred: the stdio bridge from npm (works in every MCP client, Node 18+):

```json
{
  "mcpServers": {
    "aipaygen": {
      "command": "npx",
      "args": ["-y", "aipaygen-mcp"],
      "env": { "AIPAYGEN_API_KEY": "apg_...", "AIPAYGEN_TOOLSET": "starter" }
    }
  }
}
```

If the client supports remote Streamable HTTP servers, connect directly instead:

```json
{
  "mcpServers": {
    "aipaygen": {
      "type": "streamableHttp",
      "url": "https://mcp.aipaygen.com/mcp/starter",
      "headers": { "Authorization": "Bearer apg_..." }
    }
  }
}
```

Without a key, drop the `env` / `headers` entry. Paid tools then answer with an x402 price, which an x402 wallet can pay in USDC on Base.

Optional: limit the tools to one area with `"args": ["-y", "aipaygen-mcp", "--toolset", "web"]`. The areas are `web`, `company`, `crypto`, `media`, `agent`, `data`, `dev` and `site`.

## 3. Check it works

Call the free `find_tool` tool with a need, for example "look up a domain's DNS records". Or call `dns_lookup` with `{"domain": "example.com"}`, which costs $0.001.

## Notes

- Failed calls are never charged.
- Balance: the free `account_balance` tool. Top up by card or USDC at https://aipaygen.com/billing.
- Docs: https://aipaygen.com/llms.txt
