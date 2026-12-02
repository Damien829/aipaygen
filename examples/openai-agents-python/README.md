# OpenAI Agents SDK (Python)

Connects an agent to `https://mcp.aipaygen.com/mcp` and lets it call `stock_quote` ($0.001) or `web_search` ($0.005).

1. `python -m venv .venv && . .venv/bin/activate` (Windows: `.venv\Scripts\activate`)
2. `pip install -r requirements.txt`
3. Free trial key: `curl -s -X POST https://aipaygen.com/v1/keys`
4. `cp .env.example .env`, fill in `OPENAI_API_KEY` and `AIPAYGEN_API_KEY`
5. `set -a; . ./.env; set +a` (PowerShell: set the two variables with `$env:NAME="value"`)
6. `python main.py`

Expected: two sentences giving Apple's latest price and naming `stock_quote`. Cost about $0.001 plus your model tokens.
