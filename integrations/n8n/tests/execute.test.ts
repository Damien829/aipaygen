import { describe, expect, it, vi } from 'vitest';
import type { IExecuteFunctions } from 'n8n-workflow';
import { AiPayGen } from '../nodes/AiPayGen/AiPayGen.node';

interface Call {
	credential: string;
	options: Record<string, unknown>;
}

function makeContext(
	params: Record<string, unknown>[],
	opts: { response?: unknown; fail?: boolean; continueOnFail?: boolean } = {},
) {
	const calls: Call[] = [];
	const httpRequestWithAuthentication = vi.fn(
		async (credential: string, options: Record<string, unknown>) => {
			calls.push({ credential, options });
			if (opts.fail) throw new Error('402 Payment Required');
			return opts.response ?? { ok: true };
		},
	);
	const ctx = {
		getInputData: () => params.map(() => ({ json: {} })),
		getNodeParameter: (name: string, i: number, fallback?: unknown) =>
			name in params[i] ? params[i][name] : fallback,
		getNode: () => ({
			name: 'AIPayGen',
			type: 'aiPayGen',
			typeVersion: 1,
			position: [0, 0],
			parameters: {},
		}),
		continueOnFail: () => opts.continueOnFail ?? false,
		helpers: { httpRequestWithAuthentication },
	};
	return { ctx: ctx as unknown as IExecuteFunctions, calls };
}

const run = (ctx: IExecuteFunctions) => new AiPayGen().execute.call(ctx);

describe('AIPayGen execute', () => {
	it('text_utils sha256 -> GET /v1/text_utils with query', async () => {
		const { ctx, calls } = makeContext([{ operation: 'text_utils', op: 'sha256', text: 'hello' }], {
			response: { hash: '2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824' },
		});
		const out = await run(ctx);
		expect(calls[0].credential).toBe('aiPayGenApi');
		expect(calls[0].options).toMatchObject({
			method: 'GET',
			url: 'https://aipaygen.com/v1/text_utils',
			qs: { op: 'sha256', text: 'hello' },
			json: true,
		});
		expect(calls[0].options.body).toBeUndefined();
		expect(out[0][0].json).toEqual({
			hash: '2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824',
		});
		expect(out[0][0].pairedItem).toEqual({ item: 0 });
	});

	it('dns_lookup sends optional types comma-joined on GET', async () => {
		const { ctx, calls } = makeContext([
			{ operation: 'dns_lookup', domain: 'stripe.com', dns_lookupOptions: { types: 'A, MX ,TXT' } },
		]);
		await run(ctx);
		expect(calls[0].options.qs).toEqual({ domain: 'stripe.com', types: 'A,MX,TXT' });
	});

	it('page_to_markdown includes max_chars only when set', async () => {
		const a = makeContext([{ operation: 'page_to_markdown', url: 'https://example.com' }]);
		await run(a.ctx);
		expect(a.calls[0].options.qs).toEqual({ url: 'https://example.com' });
		const b = makeContext([
			{
				operation: 'page_to_markdown',
				url: 'https://example.com',
				page_to_markdownOptions: { max_chars: 5000 },
			},
		]);
		await run(b.ctx);
		expect(b.calls[0].options.qs).toEqual({ url: 'https://example.com', max_chars: 5000 });
	});

	it('extract_data -> POST with JSON body and array fields', async () => {
		const { ctx, calls } = makeContext([
			{
				operation: 'extract_data',
				fields: 'company, price: in USD',
				extract_dataOptions: { text: 'Acme' },
			},
		]);
		await run(ctx);
		expect(calls[0].options).toMatchObject({
			method: 'POST',
			url: 'https://aipaygen.com/v1/extract_data',
			body: { fields: ['company', 'price: in USD'], text: 'Acme' },
		});
		expect(calls[0].options.qs).toBeUndefined();
	});

	it('Call Tool GET puts JSON parameters in the query string', async () => {
		const { ctx, calls } = makeContext([
			{
				operation: 'callTool',
				toolName: 'text_utils',
				httpMethod: 'GET',
				parameters: '{"op":"sha256","text":"hello","n":2}',
			},
		]);
		await run(ctx);
		expect(calls[0].options).toMatchObject({
			method: 'GET',
			url: 'https://aipaygen.com/v1/text_utils',
			qs: { op: 'sha256', text: 'hello', n: 2 },
		});
	});

	it('Call Tool POST sends the parameters as the body', async () => {
		const { ctx, calls } = makeContext([
			{
				operation: 'callTool',
				toolName: 'summarize',
				httpMethod: 'POST',
				parameters: { url: 'https://example.com' },
			},
		]);
		await run(ctx);
		expect(calls[0].options).toMatchObject({
			method: 'POST',
			url: 'https://aipaygen.com/v1/summarize',
			body: { url: 'https://example.com' },
		});
	});

	it('rejects bad tool names and bad JSON', async () => {
		await expect(
			run(makeContext([{ operation: 'callTool', toolName: '../keys', parameters: '{}' }]).ctx),
		).rejects.toThrow(/Tool Name/);
		await expect(
			run(makeContext([{ operation: 'callTool', toolName: 'x', parameters: '{nope' }]).ctx),
		).rejects.toThrow(/valid JSON/);
	});

	it('wraps non-object answers and processes every item', async () => {
		const { ctx, calls } = makeContext(
			[
				{ operation: 'domain_whois', domain: 'a.com' },
				{ operation: 'domain_whois', domain: 'b.com' },
			],
			{ response: 'plain' },
		);
		const out = await run(ctx);
		expect(calls).toHaveLength(2);
		expect(out[0].map((i) => i.json)).toEqual([{ result: 'plain' }, { result: 'plain' }]);
	});

	it('throws on API errors, or returns the error with continueOnFail', async () => {
		await expect(
			run(makeContext([{ operation: 'dns_lookup', domain: 'x.com' }], { fail: true }).ctx),
		).rejects.toThrow();
		const { ctx } = makeContext([{ operation: 'dns_lookup', domain: 'x.com' }], {
			fail: true,
			continueOnFail: true,
		});
		const out = await run(ctx);
		expect(out[0][0].json).toEqual({ error: '402 Payment Required' });
	});

	it('never puts an API key in the request', async () => {
		const { ctx, calls } = makeContext([{ operation: 'domain_whois', domain: 'a.com' }]);
		await run(ctx);
		expect(JSON.stringify(calls[0].options)).not.toMatch(/apg_|authorization|bearer/i);
	});
});
