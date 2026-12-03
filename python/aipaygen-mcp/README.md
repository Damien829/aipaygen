# aipaygen-mcp

[AIPayGen](https://aipaygen.com) tools for any MCP client that speaks stdio: Claude Desktop, Cursor,
Claude Code, VS Code, Windsurf and others. It relays to the hosted server at
`https://mcp.aipaygen.com/mcp` and has no dependencies.

**Remote server, 111 tools.** Most cost $0.001 to $0.01 per call. Pay per call with x402 (USDC on Base) or from
prepaid credit (top up by card or USDC). Set `AIPAYGEN_API_KEY` to your key. A free key comes with $0.25 of trial
credit (about 50 to 250 calls on the cheaper tools, no card): `curl -X POST https://aipaygen.com/v1/keys`. A few
keyless free calls a day work on `page_to_markdown` and `web_search`.

Tools cover web and company intelligence (`domain_report` is one-call site due diligence), AI text and media
(`generate_image` is $0.005), crypto data and safety (`token_report`, `token_security`, `sanctions_check`) and
reference data. `paid_fetch` buys pages from x402 sites with your credit, no wallet needed, and
`check_before_paying` is free. `find_tool` and `search_marketplace` search the marketplace for free. `ai_terms` reads
a site's AI Terms.

## Install

Node 18+:

```json
{
  "mcpServers": {
    "aipaygen": { "command": "npx", "args": ["-y", "aipaygen-mcp"] }
  }
}
```

Python 3.8+ (same tools):

```json
{
  "mcpServers": {
    "aipaygen": { "command": "uvx", "args": ["aipaygen-mcp"] }
  }
}
```

Claude Code: `claude mcp add aipaygen -- npx -y aipaygen-mcp`

Prefer a remote server? Point your client at `https://mcp.aipaygen.com/mcp` directly (streamable HTTP).

## Pay as you go

- **No key:** 3 calls a day are free on tools up to $0.005. Paid tools answer with an
  [x402](https://aipaygen.com/x402) price your agent can pay in USDC on Base, wallet to wallet.
- **Prepaid key:** add `"env": { "AIPAYGEN_API_KEY": "apg_..." }`. One free key per person, with $0.25 of
  trial credit for tools (not for paying sites), from the `create_api_key` tool or at [aipaygen.com/tools](https://aipaygen.com/tools); top up at
  [aipaygen.com/billing](https://aipaygen.com/billing). Prepaid credit is held by us until you spend it.

Failed calls are never charged, with one exception: `paid_fetch` (buying a page from another site)
can't refund the site's price once the site was sent the payment. Prices for every tool:
[aipaygen.com/tools](https://aipaygen.com/tools).

## Fewer tools, better choices

Agents pick tools more reliably from a short list. Load just one set with `--toolset`
(or `AIPAYGEN_TOOLSET`):

| Set | For |
|---|---|
| `starter` | the best first dozen: web search and pages, domain and company checks, crypto price and token safety, sanctions, images, your account, plus `discover_tools` to search and call the rest |
| `web` | search, page to markdown, crawl, summaries, papers, news |
| `company` | company profiles, domains, DNS, WHOIS, SSL, tech stack, email checks |
| `crypto` | prices, wallets, tokens, DeFi, gas, sanctions checks |
| `media` | images, speech, transcription, documents, plus AI text tools (ask an LLM, classify, embed) |
| `agent` | memory, watches, schedules, notifications, asking a human, your account |
| `data` | weather, geocoding, currencies, economics, stocks, books, drugs, clinical trials, regulations |
| `dev` | text utilities, JWT decode, data conversion, packages and vulnerabilities, IPs, redirects |
| `site` | AI crawler and AI visibility checks, verify a bot, AI Terms |

```json
{ "mcpServers": { "aipaygen-web": { "command": "npx", "args": ["-y", "aipaygen-mcp", "--toolset", "web"] } } }
```

Every set also includes the free `search_marketplace`, `find_tool`, `create_api_key` and `account_balance`.

## Options

| Variable / flag | |
|---|---|
| `AIPAYGEN_API_KEY` | optional prepaid key (`apg_...`) |
| `AIPAYGEN_TOOLSET`, `--toolset` | `web`, `company`, `crypto`, `media`, `agent`, `data`, `dev` or `site` |
| `AIPAYGEN_MCP_URL` | override the server URL |
| `--version`, `--help` | |

Docs: [aipaygen.com/docs](https://aipaygen.com/docs) · Source: [github.com/Damien829/aipaygen](https://github.com/Damien829/aipaygen/tree/rebuild/python/aipaygen-mcp) · MIT licence

<!-- mcp-name: io.github.Damien829/aipaygen -->
