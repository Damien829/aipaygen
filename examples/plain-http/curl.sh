#!/usr/bin/env sh
# Pay per call with prepaid credit on an API key. Needs AIPAYGEN_API_KEY.
set -e
API=https://aipaygen.com

echo "balance:"
curl -s "$API/v1/balance" -H "Authorization: Bearer $AIPAYGEN_API_KEY"

echo; echo "stock_quote (\$0.001):"
curl -s "$API/v1/stock_quote?symbols=AAPL,MSFT" -H "Authorization: Bearer $AIPAYGEN_API_KEY"

echo; echo "web_search (\$0.005), POST JSON:"
curl -s "$API/v1/web_search" -H "Authorization: Bearer $AIPAYGEN_API_KEY" \
  -H "content-type: application/json" -d '{"query":"x402 payment protocol","limit":3}'
echo
