"""LangChain + AIPayGen starter: load the MCP starter tools and make one real call (token_security).

No model key needed: the tool is called directly. To let an agent pick tools itself, pass `tools` to
langchain.agents.create_agent (see ../langchain-python).
"""
import asyncio
import os

from langchain_mcp_adapters.client import MultiServerMCPClient

URL = os.environ.get("AIPAYGEN_MCP_URL", "https://mcp.aipaygen.com/mcp/starter")
KEY = os.environ["AIPAYGEN_API_KEY"]  # free: curl -X POST https://aipaygen.com/v1/keys


async def main() -> None:
    client = MultiServerMCPClient(
        {"aipaygen": {"transport": "streamable_http", "url": URL, "headers": {"Authorization": f"Bearer {KEY}"}}}
    )
    tools = {t.name: t for t in await client.get_tools()}
    print("tools:", ", ".join(sorted(tools)))
    # USDC on Base. The first 50 calls of this tool are free on a new key.
    result = await tools["token_security"].ainvoke(
        {"chain": "base", "address": "0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913"}
    )
    print(result)


asyncio.run(main())
