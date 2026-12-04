"""CrewAI + AIPayGen starter: load the MCP starter tools and make one real call (sanctions_check).

No model key needed: the tool is called directly. To give the tools to an agent, pass `tools` to crewai.Agent.
"""
import os

from crewai_tools import MCPServerAdapter

URL = os.environ.get("AIPAYGEN_MCP_URL", "https://mcp.aipaygen.com/mcp/starter")
KEY = os.environ["AIPAYGEN_API_KEY"]  # free: curl -X POST https://aipaygen.com/v1/keys

params = {"url": URL, "transport": "streamable-http", "headers": {"Authorization": f"Bearer {KEY}"}}
with MCPServerAdapter(params) as tools:
    print("tools:", ", ".join(sorted(t.name for t in tools)))
    # OFAC screening of two wallet addresses. The first 50 calls of this tool are free on a new key.
    print(tools["sanctions_check"].run(addresses=["0x098B716B8Aaf21512996dC57EB0615e2383E2f96", "0xebA22e8CD05Cb72A2F913099D6cCA666DD6D35B0"]))
