# Plain HTTP: curl with an API key, and x402 from Node

1. `curl -s -X POST https://aipaygen.com/v1/keys` (free trial key, shown once), `cp .env.example .env`, set `AIPAYGEN_API_KEY`.
2. `export AIPAYGEN_API_KEY=apg_...` then `sh curl.sh`: balance, `dns_lookup` ($0.001), `page_to_markdown` ($0.002).
   Expected: JSON with stripe.com's DNS records (`dns_provider`: "Amazon Route 53"), then example.com as markdown; the balance drops about $0.003 (less during the welcome allowance).
3. x402 (no API key): `npm install`, then `npm run pay`. Without `AGENT_KEY` it prints the quote: `402 quote: 0.01 USDC on eip155:8453 to 0x...`.
4. To actually pay, set `AGENT_KEY=0x...` (wallet with a little USDC on Base, no ETH needed) and run `node --env-file=.env pay.mjs`.
   Expected: `200 {"tool":"company_profile","data":{"domain":"figma.com",...` and a `payment-response` receipt.
Failed calls are not charged.
