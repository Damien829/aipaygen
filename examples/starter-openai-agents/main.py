"""OpenAI Agents SDK + AIPayGen starter: connect the MCP starter server and make one real call (page_to_markdown).

No model key needed: the tool is called directly through the MCP server object. To give it to an agent,
pass `mcp_servers=[server]` to agents.Agent (see ../openai-agents-python).
"""
import asyncio
import os

from agents.mcp import MCPServerStreamableHttp

URL = os.environ.get("AIPAYGEN_MCP_URL", "https://mcp.aipaygen.com/mcp/starter")
KEY = os.environ["AIPAYGEN_API_KEY"]  # free: curl -X POST https://aipaygen.com/v1/keys


async def main() -> None:
    async with MCPServerStreamableHttp(
        name="aipaygen",
        params={"url": URL, "headers": {"Authorization": f"Bearer {KEY}"}},
        cache_tools_list=True,
    ) as server:
        print("tools:", ", ".join(sorted(t.name for t in await server.list_tools())))
        result = await server.call_tool("page_to_markdown", {"url": "https://en.wikipedia.org/wiki/Model_Context_Protocol"})
        print(result.content[0].text[:600])


asyncio.run(main())
