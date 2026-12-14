# Cloudflare Agents (TypeScript, `withX402Client`)

An `Agent` that calls `dns_lookup` ($0.001) on `https://mcp.aipaygen.com/mcp`. With `WALLET_PRIVATE_KEY` set, `withX402Client` pays each 402 quote in USDC on Base (capped at 0.01 USDC per call); otherwise it uses your API key credit.

1. `npm install`
2. `cp .dev.vars.example .dev.vars` (gitignored): set `AIPAYGEN_API_KEY` (free: `curl -s -X POST https://aipaygen.com/v1/keys`) and/or `WALLET_PRIVATE_KEY`
3. `npm run check` type-checks (this example is verified to compile, not run with a funded wallet)
4. `npm run dev`, then `curl "http://localhost:8787/agents/paying-agent/demo?domain=stripe.com"`
5. Deploy: `npx wrangler deploy`, then `npx wrangler secret put AIPAYGEN_API_KEY`

Expected: JSON `{"content":[{"type":"text","text":"...Amazon Route 53..."}]}`. Without a key or wallet the reply is `isError: true` with an x402 quote.
