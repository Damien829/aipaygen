#!/usr/bin/env sh
# Pay per call with prepaid credit on an API key. Needs AIPAYGEN_API_KEY.
set -e
API=https://aipaygen.com

echo "balance:"
curl -s "$API/v1/balance" -H "Authorization: Bearer $AIPAYGEN_API_KEY"

echo; echo "dns_lookup (\$0.001):"
curl -s "$API/v1/dns_lookup?domain=stripe.com" -H "Authorization: Bearer $AIPAYGEN_API_KEY"

echo; echo "page_to_markdown (\$0.002):"
curl -s "$API/v1/page_to_markdown?url=https://example.com" -H "Authorization: Bearer $AIPAYGEN_API_KEY"
echo
