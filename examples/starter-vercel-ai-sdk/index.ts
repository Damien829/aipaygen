// Vercel AI SDK + AIPayGen starter: load the MCP starter tools and make one real call (token_security).
// No model key needed: the tool is executed directly. To let a model pick tools, pass `tools` to generateText (see ../vercel-ai-sdk).
import { createMCPClient } from "@ai-sdk/mcp";

const key = process.env.AIPAYGEN_API_KEY; // free: curl -X POST https://aipaygen.com/v1/keys
if (!key) throw new Error("Set AIPAYGEN_API_KEY");

const mcp = await createMCPClient({
  transport: {
    type: "http",
    url: process.env.AIPAYGEN_MCP_URL ?? "https://mcp.aipaygen.com/mcp/starter",
    headers: { Authorization: `Bearer ${key}` },
  },
});

try {
  const tools = await mcp.tools();
  console.log("tools:", Object.keys(tools).sort().join(", "));
  // USDC on Base. The first 50 calls of this tool are free on a new key.
  const result = await tools.token_security.execute!(
    { chain: "base", address: "0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913" },
    { toolCallId: "starter", messages: [] },
  );
  console.log(JSON.stringify((result as { structuredContent?: unknown }).structuredContent ?? result, null, 2));
} finally {
  await mcp.close();
}
