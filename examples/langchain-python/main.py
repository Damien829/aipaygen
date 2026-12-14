import asyncio
import os

from langchain.agents import create_agent
from langchain_mcp_adapters.client import MultiServerMCPClient

KEY = os.environ["AIPAYGEN_API_KEY"]
MODEL = os.environ.get("MODEL", "openai:gpt-4.1-mini")  # any "provider:model" langchain knows


async def main() -> None:
    client = MultiServerMCPClient(
        {
            "aipaygen": {
                "transport": "streamable_http",
                "url": "https://mcp.aipaygen.com/mcp",
                "headers": {"Authorization": f"Bearer {KEY}"},
            }
        }
    )
    all_tools = await client.get_tools()
    # 111 tools is a lot of context: keep the two this agent needs.
    tools = [t for t in all_tools if t.name in {"web_search", "dns_lookup"}]
    agent = create_agent(MODEL, tools)  # a LangGraph graph under the hood
    result = await agent.ainvoke(
        {"messages": [{"role": "user", "content": "Search the web for the x402 payment protocol and give me one sentence about it. Name the tool you used."}]}
    )
    print(result["messages"][-1].content)


asyncio.run(main())
