# Vercel AI SDK (TypeScript, via MCP)

Uses `@ai-sdk/mcp` to load AIPayGen tools from `https://mcp.aipaygen.com/mcp`, then `generateText` calls `dns_lookup` ($0.001) and `page_to_markdown` ($0.002).

1. `npm install`
2. Free trial key: `curl -s -X POST https://aipaygen.com/v1/keys`
3. `cp .env.example .env` and fill in `ANTHROPIC_API_KEY` and `AIPAYGEN_API_KEY` (any AI SDK provider works: swap the `anthropic(...)` line)
4. `node --env-file=.env --import tsx index.ts` (same as `npm start`)
5. `npm run check` type-checks it.

Expected: two sentences (stripe.com's DNS is hosted by Amazon Route 53; example.com is a documentation placeholder page), then `tool calls: [ 'dns_lookup', 'page_to_markdown' ]`. Cost about $0.003 plus model tokens.
