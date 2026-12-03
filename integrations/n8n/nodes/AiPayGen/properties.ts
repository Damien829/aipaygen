import type { INodeProperties, INodePropertyOptions } from 'n8n-workflow';
import { CALL_TOOL, optionsCollectionName } from './request';
import { formatPrice, TOOLS, type ToolDef, type ToolField } from './tools';

const sorted = <T extends { name?: string; displayName?: string }>(items: T[]): T[] =>
	[...items].sort((a, b) =>
		String(a.name ?? a.displayName).localeCompare(String(b.name ?? b.displayName)),
	);

/** Operation dropdown, generated from the tool table (alphabetical), plus Call Tool. */
export function buildOperationOptions(tools: ToolDef[] = TOOLS): INodePropertyOptions[] {
	const fromTable: INodePropertyOptions[] = sorted(
		tools.map((t) => ({
			name: t.label,
			value: t.name,
			action: `${t.label} (${formatPrice(t.priceMicro)})`,
			description: `${t.description}. Price per call: ${formatPrice(t.priceMicro)}.`,
		})),
	);
	return [
		...fromTable,
		{
			name: 'Call Tool',
			value: CALL_TOOL,
			action: 'Call any AIPayGen tool by name',
			description: 'Call any AIPayGen tool by name with JSON parameters (GET or POST)',
		},
	];
}

function fieldProperty(field: ToolField, tool: ToolDef): INodeProperties {
	const base = {
		displayName: field.label,
		name: field.name,
		description: field.help,
		placeholder: field.placeholder,
	};
	switch (field.kind) {
		case 'number':
			return {
				...base,
				type: 'number',
				default: (field.initial as number) ?? 0,
				typeOptions: { minValue: field.min, maxValue: field.max },
			};
		case 'boolean':
			return { ...base, type: 'boolean', default: (field.initial as boolean) ?? false };
		case 'options':
			return {
				...base,
				type: 'options',
				default: (field.initial as string) ?? field.options?.[0]?.value ?? '',
				options: (field.options ?? []).map((o) => ({ name: o.name, value: o.value })),
			};
		default:
			return { ...base, type: 'string', default: (field.initial as string) ?? '' };
	}
	void tool;
}

/** Per-tool fields: required ones at the top, optional ones in an options collection, all shown only for that operation. */
export function buildToolProperties(tools: ToolDef[] = TOOLS): INodeProperties[] {
	const props: INodeProperties[] = [];
	for (const tool of tools) {
		const show = { show: { operation: [tool.name] } };
		for (const field of tool.fields.filter((f) => f.required)) {
			props.push({ ...fieldProperty(field, tool), required: true, displayOptions: show });
		}
		const optional = tool.fields.filter((f) => !f.required);
		if (optional.length > 0) {
			props.push({
				displayName: 'Options',
				name: optionsCollectionName(tool),
				type: 'collection',
				placeholder: 'Add Option',
				default: {},
				displayOptions: show,
				options: sorted(optional.map((f) => fieldProperty(f, tool))) as INodeProperties[],
			});
		}
	}
	return props;
}

const callToolShow = { show: { operation: [CALL_TOOL] } };

export const callToolProperties: INodeProperties[] = [
	{
		displayName: 'Tool Name',
		name: 'toolName',
		type: 'string',
		required: true,
		default: '',
		placeholder: 'text_utils',
		description:
			'The AIPayGen tool to call: the name in /v1/&lt;name&gt;. See https://aipaygen.com/tools.',
		displayOptions: callToolShow,
	},
	{
		displayName: 'HTTP Method',
		name: 'httpMethod',
		type: 'options',
		default: 'GET',
		description: 'GET sends the parameters in the query string, POST as a JSON body',
		options: [
			{ name: 'GET', value: 'GET' },
			{ name: 'POST', value: 'POST' },
		],
		displayOptions: callToolShow,
	},
	{
		displayName: 'Parameters (JSON)',
		name: 'parameters',
		type: 'json',
		default: '{}',
		placeholder: '{"op": "sha256", "text": "hello"}',
		description: 'The tool inputs as a JSON object',
		displayOptions: callToolShow,
	},
];

export function buildProperties(tools: ToolDef[] = TOOLS): INodeProperties[] {
	return [
		{
			displayName:
				'Most calls cost $0.001-$0.02 from your AIPayGen credit, and failed calls are not charged. Get a free key with <code>POST https://aipaygen.com/v1/keys</code>. See <a href="https://aipaygen.com/docs" target="_blank">the docs</a>.',
			name: 'pricingNotice',
			type: 'notice',
			default: '',
		},
		{
			displayName: 'Operation',
			name: 'operation',
			type: 'options',
			noDataExpression: true,
			options: buildOperationOptions(tools),
			default: 'text_utils',
		},
		...buildToolProperties(tools),
		...callToolProperties,
	];
}
