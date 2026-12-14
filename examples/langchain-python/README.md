# LangChain / LangGraph (Python)

Loads AIPayGen tools through `langchain-mcp-adapters` and runs a LangGraph agent with `dns_lookup` ($0.001) and `page_to_markdown` ($0.002).

1. `python -m venv .venv && . .venv/bin/activate` (Windows: `.venv\Scripts\activate`)
2. `pip install -r requirements.txt`
3. Free trial key: `curl -s -X POST https://aipaygen.com/v1/keys`
4. `cp .env.example .env`, fill in `OPENAI_API_KEY` and `AIPAYGEN_API_KEY` (or set `MODEL`)
5. `set -a; . ./.env; set +a` (PowerShell: set the variables with `$env:NAME="value"`)
6. `python main.py`

Expected: a sentence saying stripe.com's DNS is hosted by Amazon Route 53, naming `dns_lookup`. Cost about $0.001 plus your model tokens.
