import { anthropic } from "@ai-sdk/anthropic";
import { createMCPClient } from "@ai-sdk/mcp";
import { generateText, stepCountIs } from "ai";

const key = process.env.AIPAYGEN_API_KEY;
if (!key) throw new Error("Set AIPAYGEN_API_KEY");

const mcp = await createMCPClient({
  transport: {
    type: "http",
    url: "https://mcp.aipaygen.com/mcp",
    headers: { Authorization: `Bearer ${key}` },
  },
});

try {
  // 105 tools is a lot of context: keep the two this agent needs.
  const all = await mcp.tools();
  const tools = { dns_lookup: all.dns_lookup, page_to_markdown: all.page_to_markdown };

  const { text, steps } = await generateText({
    model: anthropic(process.env.MODEL ?? "claude-sonnet-4-5"),
    tools,
    stopWhen: stepCountIs(5),
    prompt:
      "Use dns_lookup to find who hosts the DNS for stripe.com, read https://example.com with page_to_markdown, " +
      "and describe both in two sentences. Name the tools you used.",
  });
  console.log(text);
  console.log("tool calls:", steps.flatMap((s) => s.toolCalls.map((c) => c.toolName)));
} finally {
  await mcp.close();
}
