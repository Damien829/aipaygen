# AIPayGen in Goose

AIPayGen is a remote streamable HTTP MCP server. Goose connects to it with no key: the tool list and 3 calls a day
per address (on tools up to $0.005) are free, and paid tools answer with an x402 price.

Starter profile: `https://mcp.aipaygen.com/mcp/starter`. Full tool list (100+): `https://mcp.aipaygen.com/mcp`.

## One-click deeplink

```
goose://extension?url=https%3A%2F%2Fmcp.aipaygen.com%2Fmcp%2Fstarter&type=streamable_http&timeout=300&id=aipaygen&name=AIPayGen&description=Pay-per-call%20tools%3A%20web%20and%20company%20intel%2C%20AI%20media%2C%20crypto
```

## config.yaml

Add to `extensions:` in your goose `config.yaml`:

```yaml
extensions:
  aipaygen:
    name: AIPayGen
    type: streamable_http
    uri: https://mcp.aipaygen.com/mcp/starter
    enabled: true
    timeout: 300
```

## Command line (one session)

```
goose session --with-streamable-http-extension "https://mcp.aipaygen.com/mcp/starter"
```

## With a key

Get a free trial key with `curl -s -X POST https://aipaygen.com/v1/keys`. The goose config reference shows a
`headers` map for `streamable_http` entries, so a key would go there as `Authorization: Bearer apg_...`. The docs do
not explain how `headers` is used, and we have not tested it in Goose. Do not commit a key.
