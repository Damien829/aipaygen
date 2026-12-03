import { TOOLS_BY_NAME, type ToolDef, type ToolField } from './tools';

/** Raises a user-facing error. The node passes one that throws NodeOperationError. */
export type Fail = (message: string) => never;

export const BASE_URL = 'https://aipaygen.com';
export const CALL_TOOL = 'callTool';
const TOOL_NAME_RE = /^[a-z0-9_]{1,64}$/;

export interface BuiltRequest {
	method: 'GET' | 'POST';
	url: string;
	qs?: Record<string, string | number | boolean>;
	body?: Record<string, unknown>;
}

/** Reads one top-level node parameter. */
export type ParamReader = (name: string, fallback?: unknown) => unknown;

export function optionsCollectionName(tool: ToolDef): string {
	return `${tool.name}Options`;
}

function isEmpty(value: unknown): boolean {
	return value === undefined || value === null || value === '';
}

function splitList(value: unknown): string[] {
	return String(value)
		.split(',')
		.map((s) => s.trim())
		.filter(Boolean);
}

function coerce(field: ToolField, value: unknown, method: 'GET' | 'POST'): unknown {
	if (field.kind === 'list') {
		const items = splitList(value);
		return method === 'GET' ? items.join(',') : items;
	}
	if (field.kind === 'number') return Number(value);
	if (field.kind === 'boolean') return Boolean(value);
	return String(value);
}

/** Collects the tool's inputs: required fields at the top level, optional ones from the options collection. */
export function collectToolInput(
	tool: ToolDef,
	read: ParamReader,
	options: Record<string, unknown>,
): Record<string, unknown> {
	const input: Record<string, unknown> = {};
	for (const field of tool.fields) {
		const raw = field.required ? read(field.name, '') : options[field.name];
		if (isEmpty(raw)) continue;
		const value = coerce(field, raw, tool.method);
		if (value === '' || (Array.isArray(value) && value.length === 0)) continue;
		input[field.name] = value;
	}
	return input;
}

/** Parses the Call Tool "Parameters" value: a JSON string, an object, or empty. */
export function parseParameters(value: unknown, fail: Fail): Record<string, unknown> {
	if (isEmpty(value)) return {};
	let parsed: unknown = value;
	if (typeof value === 'string') {
		try {
			parsed = JSON.parse(value);
		} catch {
			return fail('Parameters must be valid JSON, for example {"op":"sha256","text":"hello"}');
		}
	}
	if (parsed === null || typeof parsed !== 'object' || Array.isArray(parsed)) {
		return fail('Parameters must be a JSON object');
	}
	return parsed as Record<string, unknown>;
}

/** Builds the HTTP request for one item, for a table operation or for Call Tool. */
export function buildRequest(
	operation: string,
	read: ParamReader,
	readOptions: (collection: string) => Record<string, unknown>,
	fail: Fail,
): BuiltRequest {
	if (operation === CALL_TOOL) {
		const toolName = String(read('toolName', '')).trim();
		if (!TOOL_NAME_RE.test(toolName)) {
			return fail('Tool Name must be lowercase letters, digits and underscores, e.g. text_utils');
		}
		const url = `${BASE_URL}/v1/${toolName}`;
		const params = parseParameters(read('parameters', ''), fail);
		if (read('httpMethod', 'GET') === 'POST') return { method: 'POST', url, body: params };
		const qs: Record<string, string | number | boolean> = {};
		for (const [k, v] of Object.entries(params)) {
			if (v === undefined || v === null) continue;
			qs[k] = Array.isArray(v)
				? v.join(',')
				: typeof v === 'object'
					? JSON.stringify(v)
					: (v as string);
		}
		return { method: 'GET', url, qs };
	}
	const tool = TOOLS_BY_NAME[operation];
	if (!tool) return fail(`Unknown operation: ${operation}`);
	const input = collectToolInput(tool, read, readOptions(optionsCollectionName(tool)));
	const url = `${BASE_URL}/v1/${tool.name}`;
	if (tool.method === 'POST') return { method: 'POST', url, body: input };
	return { method: 'GET', url, qs: input as Record<string, string | number | boolean> };
}
