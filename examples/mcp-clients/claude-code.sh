#!/usr/bin/env sh
# Claude Code: add the remote server. Needs AIPAYGEN_API_KEY in your shell.
claude mcp add --transport http aipaygen https://mcp.aipaygen.com/mcp \
  --header "Authorization: Bearer $AIPAYGEN_API_KEY"
