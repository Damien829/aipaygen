# AIPayGen starter: the OpenAI Agents SDK (Python)

One real call from the OpenAI Agents SDK (Python) to AIPayGen's MCP starter server (`https://mcp.aipaygen.com/mcp/starter`): it lists the tools, then calls `page_to_markdown`. No model key is needed.

```bash
# 1. A free key (it comes with a few free calls of the cheap tools; no card, no email):
curl -X POST https://aipaygen.com/v1/keys
export AIPAYGEN_API_KEY=apg_...   # the api_key from the answer

# 2. Run it:
python -m venv .venv && . .venv/bin/activate && pip install -r requirements.txt
python main.py
```

The first 50 calls of `token_security`, `page_to_markdown`, `sanctions_check`, `dns_lookup` and `crypto_price` on a new key are free. Other tools are paid per call from the key's credit; prices are in the tool list at https://aipaygen.com/docs.

To let a model choose tools itself instead, give it the tools this example loads. A full agent loop is in the sibling folder without `starter-` in its name, where one exists.
