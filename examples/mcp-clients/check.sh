#!/usr/bin/env sh
# Talks to the remote server the way an MCP client does: initialize, then list tools.
# Needs AIPAYGEN_API_KEY (the tool list itself is free).
URL=https://mcp.aipaygen.com/mcp
H1="content-type: application/json"; H2="accept: application/json, text/event-stream"
curl -s "$URL" -H "$H1" -H "$H2" -H "Authorization: Bearer $AIPAYGEN_API_KEY" \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"check","version":"1"}}}' | head -c 300; echo
curl -s "$URL" -H "$H1" -H "$H2" -H "Authorization: Bearer $AIPAYGEN_API_KEY" \
  -d '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' | grep -o '"name":"[a-z_0-9]*"' | grep -E 'dns_lookup|page_to_markdown|company_profile|generate_image'
