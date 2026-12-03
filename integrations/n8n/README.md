# n8n-nodes-aipaygen

An [n8n](https://n8n.io) community node for [AIPayGen](https://aipaygen.com): a pay-per-call API of 100+ tools (DNS, WHOIS, SSL certificates, website tech stack, page to Markdown, text utilities, search and more) over plain HTTP. The node calls `https://aipaygen.com/v1/<tool>` with your API key and returns the JSON answer as the item.

This package is new (0.1.0). It has not been submitted to or verified by n8n, and it is not listed in n8n's integrations directory. Install it as a community node.

## Install

In n8n: **Settings > Community Nodes > Install**, enter `n8n-nodes-aipaygen`, accept the community-node notice, and install. (Self-hosted n8n only; community nodes need `N8N_COMMUNITY_PACKAGES_ENABLED` not set to `false`.)

## Get a free key

```sh
curl -X POST https://aipaygen.com/v1/keys
```

The response contains a key that starts with `apg_`. It is shown once: copy it. Check it for free with `GET /v1/whoami` or `GET /v1/balance` (header `Authorization: Bearer apg_...`).

AIPayGen also gives 3 free calls a day with no key when you call the HTTP API directly, but this node always sends a key: the credential is required.

## Credentials

1. In n8n, open **Credentials > New** and pick **AIPayGen API**.
2. Paste the key into **API Key** and save. n8n runs a free `GET /v1/whoami` to test it.

The key is sent only as an `Authorization: Bearer` header to `https://aipaygen.com`.

## Operations

Pick an **Operation** on the AIPayGen node. Each one shows only its own fields. Required fields are at the top; optional ones are under **Options**.

| Operation | Tool | What it does | Price per call |
|---|---|---|---|
| Text Utilities | `text_utils` | Hashes, Base64/URL encoding, slugs, UUIDs, JSON formatting, text stats | $0.001 |
| DNS Lookup | `dns_lookup` | Resolve DNS records and identify the DNS host and email provider | $0.001 |
| Domain WHOIS (RDAP) | `domain_whois` | Registrar, creation and expiry dates, domain age, nameservers, DNSSEC | $0.002 |
| SSL Certificates | `ssl_certificates` | Current certificate, issuer, days to expiry and subdomains from CT logs | $0.003 |
| Website Tech Stack | `tech_stack` | Detect the framework, CMS, hosting, analytics and more behind a website | $0.003 |
| Page to Markdown | `page_to_markdown` | Fetch a web page and return its main content as clean Markdown | $0.002 |
| Site Metadata | `site_metadata` | Title, description, social profiles, public contacts, key pages and feeds | $0.002 |
| Security Headers | `security_headers` | Grade a website's HTTP security headers A-F and list what is missing | $0.001 |
| Email Security Audit | `email_security` | Audit a domain's SPF, DMARC, DKIM, MTA-STS and BIMI with an A-F grade | $0.002 |
| Search Marketplace | `search_marketplace` | Search APIs, MCP servers, skills and agents in the AIPayGen marketplace | free |
| Find Tool | `find_tool` | Describe a job and get the best matching APIs and MCP servers with call details | free |
| AI Crawler Check | `ai_crawler_check` | Which AI crawlers a site's robots.txt allows or blocks | free |
| AI Terms Lookup | `ai_terms` | Read a site's AI Terms file: may your agent read this page, for which use? | free |
| Summarize | `summarize` | Summarize text or a web page into a TL;DR, bullets or a paragraph | $0.003 |
| Extract Structured Data | `extract_data` | Turn text or a web page into a JSON object with the fields you name | $0.004 |
| Translate | `translate` | Translate text between 100+ languages (up to 2,000 characters) | $0.003 |
| Call Tool | any | Any AIPayGen tool by name, with JSON parameters, GET or POST | the tool's price |

**Call Tool** takes a **Tool Name** (for example `stock_quote`; the list is at [aipaygen.com/tools](https://aipaygen.com/tools)), an **HTTP Method** and **Parameters (JSON)**. With GET the parameters go in the query string (arrays are joined with commas); with POST they are the JSON body.

## Example: SHA-256 of "hello"

1. Add an **AIPayGen** node and choose your credential.
2. **Operation**: Text Utilities. **Function**: `sha256`. **Text**: `hello`.
3. Run the node. The output item contains the hex digest `2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824`.

This is the same as `GET https://aipaygen.com/v1/text_utils?op=sha256&text=hello`.

## Pricing

Most calls cost $0.001 to $0.02, taken from your AIPayGen credit; the operations above are listed with their per-call prices (four of them are free). Failed calls are not charged, except `paid_fetch` (available through Call Tool), which cannot refund a payment already made to a third-party site. See [aipaygen.com/docs](https://aipaygen.com/docs) for current prices and how to add credit.

## Errors

If a call fails (a bad input, no credit, a rate limit), the node stops with the API's message. Turn on **Continue On Fail** in the node settings to get `{ "error": "..." }` for that item and keep going.

## Development

```sh
npm install
npm run build   # n8n-node build: tsc plus icon copy into dist/
npm run lint    # n8n-node lint (n8n community-node rules)
npm test        # builds, then runs vitest
```

The operations are generated from one typed table in `nodes/AiPayGen/tools.ts`: adding a tool is one entry there.

The package has no runtime dependencies and uses n8n's built-in `httpRequestWithAuthentication` helper.

## Links

- Docs: https://aipaygen.com/docs
- Tools and prices: https://aipaygen.com/tools
- Repo: https://github.com/Damien829/aipaygen (this package lives in `integrations/n8n`)
- Contact and issues: hello@aipaygen.com, or open an issue in the repo.

## License

MIT. The licence covers the code, not the AIPayGen name or logo.

## Releasing (maintainers)

Publish only from GitHub Actions, with an npm provenance statement (n8n verifies community nodes only when they are published that way):
bump `version` in `package.json` and `CHANGELOG.md`, merge, then push a tag `n8n-vX.Y.Z` that matches it. The workflow
`.github/workflows/publish-n8n.yml` lints, tests, builds and runs `npm publish --provenance`.
