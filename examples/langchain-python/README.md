# LangChain / LangGraph (Python)

Loads AIPayGen tools through `langchain-mcp-adapters` and runs a LangGraph agent with `web_search` ($0.005) and `dns_lookup` ($0.001).

1. `python -m venv .venv && . .venv/bin/activate` (Windows: `.venv\Scripts\activate`)
2. `pip install -r requirements.txt`
3. Free trial key: `curl -s -X POST https://aipaygen.com/v1/keys`
4. `cp .env.example .env`, fill in `OPENAI_API_KEY` and `AIPAYGEN_API_KEY` (or set `MODEL`)
5. `set -a; . ./.env; set +a` (PowerShell: set the variables with `$env:NAME="value"`)
6. `python main.py`

Expected: one sentence about the x402 payment protocol, naming `web_search`. Cost about $0.005 plus your model tokens.
