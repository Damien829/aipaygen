# AIPayGen

[![AIPayGen on MCPRush](https://mcprush.com/badge/aipaygen-65-ai-tools-as-an-mcp/score.svg)](https://mcprush.com/to/aipaygen-65-ai-tools-as-an-mcp?ref=badge)
[![Damien829/aipaygen MCP server](https://glama.ai/mcp/servers/Damien829/aipaygen/badges/score.svg)](https://glama.ai/mcp/servers/Damien829/aipaygen)

## One-click install

[![Add to Cursor](https://cursor.com/deeplink/mcp-install-dark.svg)](https://cursor.com/en/install-mcp?name=aipaygen&config=eyJ1cmwiOiAiaHR0cHM6Ly9tY3AuYWlwYXlnZW4uY29tL21jcC9zdGFydGVyIn0%3D)
[![Install in VS Code](https://img.shields.io/badge/VS_Code-Install_AIPayGen-0098FF?logo=visualstudiocode&logoColor=white)](https://vscode.dev/redirect/mcp/install?name=aipaygen&config=%7B%22type%22%3A%20%22http%22%2C%20%22url%22%3A%20%22https%3A//mcp.aipaygen.com/mcp/starter%22%7D)
[![Install in VS Code Insiders](https://img.shields.io/badge/VS_Code_Insiders-Install_AIPayGen-24bfa5?logo=visualstudiocode&logoColor=white)](https://insiders.vscode.dev/redirect/mcp/install?name=aipaygen&config=%7B%22type%22%3A%20%22http%22%2C%20%22url%22%3A%20%22https%3A//mcp.aipaygen.com/mcp/starter%22%7D&quality=insiders)
[![Add to Claude Desktop](https://img.shields.io/badge/Claude_Desktop-Add_AIPayGen-D97757?logo=anthropic&logoColor=white)](https://github.com/Damien829/aipaygen/releases/download/mcpb-v1.0.0/aipaygen.mcpb)
[![Add to LM Studio](https://files.lmstudio.ai/deeplink/mcp-install-light.svg)](https://lmstudio.ai/install-mcp?name=aipaygen&config=eyJ1cmwiOiAiaHR0cHM6Ly9tY3AuYWlwYXlnZW4uY29tL21jcC9zdGFydGVyIn0%3D)

| Client | One step |
|---|---|
| Claude Code | `claude mcp add --transport http aipaygen https://mcp.aipaygen.com/mcp/starter` |
| Claude Desktop | Download [aipaygen.mcpb](https://github.com/Damien829/aipaygen/releases/download/mcpb-v1.0.0/aipaygen.mcpb) and open it |
| Claude.ai | Settings → Connectors → Add custom connector → `https://mcp.aipaygen.com/mcp/starter` |
| ChatGPT (developer mode) | Settings → Connectors → Create → `https://mcp.aipaygen.com/mcp/starter` |
| Any stdio client | `npx -y aipaygen-mcp --toolset starter` |
| Claude Code plugin | `/plugin marketplace add Damien829/aipaygen` then `/plugin install aipaygen@aipaygen` |
| Gemini CLI | `gemini extensions install https://github.com/Damien829/aipaygen` |
| Goose | See [docs/goose-extension.md](docs/goose-extension.md) |
| Coding agents (Cline and others) | Point the agent at [`llms-install.md`](llms-install.md) |

These install the **starter** profile: about a dozen of the most-used tools plus `discover_tools`, which searches and calls the rest, so your agent keeps its tool choice small (agents pick worse past about 15 tools). For every tool use `https://mcp.aipaygen.com/mcp`; focused sets are listed in [the docs](https://aipaygen.com/docs).

These connect with no key: the tool list and a few calls a day are free, and paid tools answer with an x402 price. To
use your $0.25 trial credit, add your key as the `Authorization: Bearer apg_...` header, or set `AIPAYGEN_API_KEY` for `npx`.

AIPayGen is a remote MCP server at `https://mcp.aipaygen.com/mcp` that lists 104 tools for agents. Most cost
$0.001 to $0.01 per call. You pay per call with [x402](https://aipaygen.com/x402) (USDC on Base) or from prepaid
credit that you top up by card or USDC.

- **Free to try.** A free key comes with $0.25 of trial credit (about 50 to 250 calls on the cheaper tools, no card).
  Without a key you get a few free calls a day on `page_to_markdown` and `dns_lookup`.
- **Web and company intelligence.** `domain_report` does one-call due diligence on a site. Other tools cover DNS,
  WHOIS, SSL, tech stack and email security.
- **AI text and media.** For example `generate_image` ($0.005).
- **Crypto data and safety.** `token_report`, `token_security` and `sanctions_check`, plus reference data.
- **Pages that charge AI agents.** `paid_fetch` buys pages from x402 sites with your credit, so your agent needs no
  wallet. The free `check_before_paying` tool shows the price first. Details:
  [aipaygen.com/docs#paid-fetch](https://aipaygen.com/docs#paid-fetch).
- **Find a service.** The free `find_tool` and `search_marketplace` tools search a marketplace of APIs, MCP servers
  and skills. The [x402 directory](https://aipaygen.com/x402/services) is also a free JSON API
  ([aipaygen.com/x402/api](https://aipaygen.com/x402/api)).
- **For site owners.** [AI Terms](https://aipaygen.com/ai-terms) and pay-per-crawl. The free `ai_terms` tool reads a
  site's AI Terms (`/.well-known/ai-terms`) and says whether a use is allowed, priced or refused.

```json
{ "mcpServers": { "aipaygen": { "command": "npx", "args": ["-y", "aipaygen-mcp"], "env": { "AIPAYGEN_API_KEY": "apg_..." } } } }
```

That works in Claude Desktop, Cursor, VS Code, Windsurf and other stdio clients. Get your free key with
`curl -X POST https://aipaygen.com/v1/keys`; paid_fetch pays sites only from credit you add to it
([aipaygen.com/billing#topup](https://aipaygen.com/billing#topup)). Claude Code connects directly:
`claude mcp add --transport http aipaygen https://aipaygen.com/mcp --header "Authorization: Bearer apg_..."`

This repository holds the open-source MCP packages. The hosted service itself is not open source.

| Package | Install | Source |
|---|---|---|
| `aipaygen-mcp` on npm | `npx -y aipaygen-mcp` | [npm/aipaygen-mcp](npm/aipaygen-mcp) |
| `aipaygen-mcp` on PyPI | `uvx aipaygen-mcp` | [python/aipaygen-mcp](python/aipaygen-mcp) |
| `aipaygent-mcp` on PyPI (old name, forwards to the above) | | [python/aipaygent-mcp-moved](python/aipaygent-mcp-moved) |

Both packages relay a stdio MCP client (Claude Desktop, Cursor, Claude Code, VS Code, Windsurf and others) to
the hosted server at `https://aipaygen.com/mcp`. You can also point a client at that URL directly.

```json
{ "mcpServers": { "aipaygen": { "command": "npx", "args": ["-y", "aipaygen-mcp"] } } }
```

Tools, prices and docs: [aipaygen.com/tools](https://aipaygen.com/tools) and [aipaygen.com/docs](https://aipaygen.com/docs).

## Integrations

Copy-paste examples, each with a short README. All call real tools on production (`dns_lookup` $0.001, `page_to_markdown` $0.002, `company_profile` $0.01).

| Framework | Example |
|---|---|
| Claude Desktop, Claude Code, Cursor (remote MCP) | [examples/mcp-clients](examples/mcp-clients) |
| OpenAI Agents SDK (Python) | [examples/openai-agents-python](examples/openai-agents-python) |
| LangChain / LangGraph (Python) | [examples/langchain-python](examples/langchain-python) |
| Vercel AI SDK (TypeScript, MCP) | [examples/vercel-ai-sdk](examples/vercel-ai-sdk) |
| Cloudflare Agents (`withX402Client`) | [examples/cloudflare-agents](examples/cloudflare-agents) |
| curl with an API key, and x402 from Node | [examples/plain-http](examples/plain-http) |
| n8n community node (`n8n-nodes-aipaygen`) | [integrations/n8n](integrations/n8n) |

## For websites

The site integrations (WordPress, Cloudflare Workers, Nginx, Apache, Caddy, Next.js, Express, Django), the
AI Terms spec, its JSON Schema, test vectors and a Python reader are in
[Damien829/pay-per-crawl](https://github.com/Damien829/pay-per-crawl).

## Contact

Questions, bugs and security reports: hello@aipaygen.com, or open an issue here.

## License

MIT ([LICENSE](LICENSE)) for everything in this repository.

## Name and trademarks

AIPayGen™ and the AIPayGen logo are trademarks of AIPayGen. The licence covers the code, not the name: please
don't use the name or logo for another product or package, or in a way that suggests we run or endorse it.
Saying that your tool "works with AIPayGen" is fine.
