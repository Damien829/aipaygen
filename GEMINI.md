# AIPayGen

AIPayGen is a remote MCP server of pay-per-call tools for agents: web and company intel, AI media, crypto and more.
This extension connects to the starter profile at `https://mcp.aipaygen.com/mcp/starter`, a shorter tool list.
The full list (100+ tools) is at `https://mcp.aipaygen.com/mcp`.

## Cost

- Most calls cost $0.001 to $0.01. Paid tools answer with an x402 price when no key is set.
- With no key, the first 3 calls a day per address are free on tools up to $0.005.
- A free trial key: `curl -s -X POST https://aipaygen.com/v1/keys`. Send it as `Authorization: Bearer apg_...`.
- Check the price of a tool before calling it, and tell the user when a call will cost money.

## Using a key

Add the key as a header in your own `~/.gemini/settings.json` (a key must not be committed to this repo):

```json
{
  "mcpServers": {
    "aipaygen": {
      "httpUrl": "https://mcp.aipaygen.com/mcp",
      "headers": { "Authorization": "Bearer apg_..." }
    }
  }
}
```

A server in `settings.json` with the same name takes priority over the extension's.

More: https://aipaygen.com and https://github.com/Damien829/aipaygen
