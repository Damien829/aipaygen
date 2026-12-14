// Pay for one call with USDC on Base using the official x402 buyer library.
// No AGENT_KEY set: only fetch and print the 402 quote (free, nothing is paid).
import { wrapFetchWithPaymentFromConfig } from "@x402/fetch";
import { ExactEvmScheme } from "@x402/evm";
import { privateKeyToAccount } from "viem/accounts";

const url = "https://aipaygen.com/v1/company_profile?domain=figma.com"; // $0.01

if (!process.env.AGENT_KEY) {
  const res = await fetch(url);
  const quote = JSON.parse(Buffer.from(res.headers.get("payment-required"), "base64").toString());
  const a = quote.accepts[0];
  console.log(res.status, `quote: ${Number(a.amount) / 1e6} USDC on ${a.network} to ${a.payTo}`);
  console.log("Set AGENT_KEY (a wallet holding USDC on Base) to pay it.");
  process.exit(0);
}

const account = privateKeyToAccount(process.env.AGENT_KEY); // needs USDC on Base, no ETH
const pay = wrapFetchWithPaymentFromConfig(fetch, {
  schemes: [{ network: "eip155:8453", client: new ExactEvmScheme(account) }],
});

const res = await pay(url);
console.log(res.status, JSON.stringify(await res.json()).slice(0, 400));
console.log("receipt:", res.headers.get("payment-response")?.slice(0, 80), "...");
