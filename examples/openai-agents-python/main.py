import asyncio
import os

from agents import Agent, Runner
from agents.mcp import MCPServerStreamableHttp, create_static_tool_filter

KEY = os.environ["AIPAYGEN_API_KEY"]


async def main() -> None:
    async with MCPServerStreamableHttp(
        name="aipaygen",
        params={
            "url": "https://mcp.aipaygen.com/mcp",
            "headers": {"Authorization": f"Bearer {KEY}"},
        },
        # 105 tools is a lot of context: expose only the ones this agent needs.
        tool_filter=create_static_tool_filter(allowed_tool_names=["dns_lookup", "page_to_markdown"]),
        cache_tools_list=True,
    ) as aipaygen:
        agent = Agent(
            name="Researcher",
            instructions="Use the tools. Answer in two sentences and name the tool you used.",
            mcp_servers=[aipaygen],
        )
        result = await Runner.run(agent, "Which provider hosts the DNS for stripe.com? Name the tool you used.")
        print(result.final_output)


asyncio.run(main())
