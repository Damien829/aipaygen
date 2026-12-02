import { Agent, routeAgentRequest } from "agents";
import { withX402Client } from "agents/x402";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StreamableHTTPClientTransport } from "@modelcontextprotocol/sdk/client/streamableHttp.js";
import { privateKeyToAccount } from "viem/accounts";

interface Env {
  PayingAgent: DurableObjectNamespace<PayingAgent>;
  AIPAYGEN_API_KEY?: string; // optional: prepaid credit
  WALLET_PRIVATE_KEY?: string; // optional: pay per call in USDC on Base (x402)
}

// GET /agents/paying-agent/demo?symbols=AAPL,MSFT
export class PayingAgent extends Agent<Env> {
  async onRequest(request: Request): Promise<Response> {
    const symbols = (new URL(request.url).searchParams.get("symbols") ?? "AAPL").split(",");

    const headers: Record<string, string> = {};
    if (this.env.AIPAYGEN_API_KEY) headers.Authorization = `Bearer ${this.env.AIPAYGEN_API_KEY}`;

    const mcp = new Client({ name: "aipaygen-example", version: "1.0.0" });
    await mcp.connect(
      new StreamableHTTPClientTransport(new URL("https://mcp.aipaygen.com/mcp"), {
        requestInit: { headers },
      }),
    );

    if (!this.env.WALLET_PRIVATE_KEY) {
      const result = await mcp.callTool({ name: "stock_quote", arguments: { symbols } });
      return Response.json(result);
    }

    // On a 402 quote, sign a USDC authorization on Base and retry. Cap: 0.01 USDC per call.
    const x402 = withX402Client(mcp, {
      account: privateKeyToAccount(this.env.WALLET_PRIVATE_KEY as `0x${string}`),
      network: "eip155:8453",
      maxPaymentValue: 10_000n, // atomic USDC (6 decimals)
    });
    const result = await x402.callTool(
      async (quotes) => {
        console.log("paying", quotes.map((q) => `${q.amount} atomic USDC to ${q.payTo}`));
        return true; // approve; return false to decline
      },
      { name: "stock_quote", arguments: { symbols } },
    );
    return Response.json(result);
  }
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    return (await routeAgentRequest(request, env)) ?? new Response("Not found", { status: 404 });
  },
} satisfies ExportedHandler<Env>;
