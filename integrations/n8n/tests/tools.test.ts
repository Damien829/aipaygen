import { describe, expect, it } from 'vitest';
import { buildOperationOptions, buildProperties } from '../nodes/AiPayGen/properties';
import { TOOLS, formatPrice } from '../nodes/AiPayGen/tools';

describe('tool table', () => {
	it('has unique, snake_case tool names', () => {
		const names = TOOLS.map((t) => t.name);
		expect(new Set(names).size).toBe(names.length);
		for (const n of names) expect(n).toMatch(/^[a-z0-9_]+$/);
		expect(names).not.toContain('callTool');
	});

	it('has about 15 tools with valid prices and methods', () => {
		expect(TOOLS.length).toBeGreaterThanOrEqual(14);
		for (const t of TOOLS) {
			expect(Number.isInteger(t.priceMicro) && t.priceMicro >= 0).toBe(true);
			expect(['GET', 'POST']).toContain(t.method);
			expect(t.label.length).toBeGreaterThan(0);
			expect(t.description.length).toBeGreaterThan(10);
			expect(t.fields.length).toBeGreaterThan(0);
		}
	});

	it('gives every field a name, label and help text, unique per tool', () => {
		for (const t of TOOLS) {
			const names = t.fields.map((f) => f.name);
			expect(new Set(names).size).toBe(names.length);
			for (const f of t.fields) {
				expect(f.name).toMatch(/^[a-z0-9_]+$/);
				expect(f.label.length).toBeGreaterThan(0);
				expect(f.help.length).toBeGreaterThan(5);
				if (f.kind === 'options') expect(f.options?.length).toBeGreaterThan(0);
				if (f.required) expect(f.initial).toBeDefined();
			}
		}
	});

	it('formats prices', () => {
		expect(formatPrice(0)).toBe('free');
		expect(formatPrice(1000)).toBe('$0.001');
		expect(formatPrice(4000)).toBe('$0.004');
	});
});

describe('generated node properties', () => {
	it('builds one operation per tool plus Call Tool', () => {
		const ops = buildOperationOptions();
		expect(ops).toHaveLength(TOOLS.length + 1);
		expect(ops.map((o) => o.value).sort()).toEqual(
			[...TOOLS.map((t) => t.name), 'callTool'].sort(),
		);
		expect(ops.at(-1)?.value).toBe('callTool');
		for (const o of ops) expect(o.description).toBeTruthy();
	});

	it('uses a default operation that exists in the table', () => {
		const op = buildProperties().find((p) => p.name === 'operation')!;
		expect(TOOLS.map((t) => t.name)).toContain(op.default);
	});

	it('shows each tool field only for its own operation', () => {
		const props = buildProperties();
		const dns = props.find(
			(p) => p.name === 'domain' && p.displayOptions?.show?.operation?.[0] === 'dns_lookup',
		);
		expect(dns).toBeDefined();
		expect(dns?.required).toBe(true);
		for (const p of props) {
			if (p.name === 'operation' || p.type === 'notice') continue;
			expect(p.displayOptions?.show?.operation).toHaveLength(1);
		}
		const opts = props.find((p) => p.name === 'dns_lookupOptions');
		expect(opts?.type).toBe('collection');
	});

	it('adds a new tool with one table entry', () => {
		const extra = [
			...TOOLS,
			{
				name: 'new_tool',
				label: 'New Tool',
				description: 'A tool added in one entry',
				priceMicro: 5000,
				method: 'GET' as const,
				fields: [
					{
						name: 'q',
						label: 'Q',
						kind: 'string' as const,
						help: 'A query',
						required: true,
						initial: '',
					},
				],
			},
		];
		expect(buildOperationOptions(extra).map((o) => o.value)).toContain('new_tool');
		expect(buildProperties(extra).some((p) => p.name === 'q')).toBe(true);
	});
});
