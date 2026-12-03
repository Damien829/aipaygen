import type {
	IDataObject,
	IExecuteFunctions,
	IHttpRequestOptions,
	INodeExecutionData,
	INodeType,
	INodeTypeDescription,
	JsonObject,
} from 'n8n-workflow';
import { NodeApiError, NodeConnectionTypes, NodeOperationError } from 'n8n-workflow';
import { buildProperties } from './properties';
import { buildRequest } from './request';

export class AiPayGen implements INodeType {
	description: INodeTypeDescription = {
		displayName: 'AIPayGen',
		name: 'aiPayGen',
		icon: { light: 'file:aipaygen.light.svg', dark: 'file:aipaygen.dark.svg' },
		group: ['transform'],
		version: [1],
		subtitle: '={{$parameter["operation"]}}',
		description:
			'Call AIPayGen pay-per-call tools (DNS, WHOIS, SSL, tech stack, page to Markdown, text utilities and more). Most calls cost $0.001-$0.02 from credit. A free key is required.',
		defaults: {
			name: 'AIPayGen',
		},
		inputs: [NodeConnectionTypes.Main],
		outputs: [NodeConnectionTypes.Main],
		usableAsTool: true,
		credentials: [
			{
				name: 'aiPayGenApi',
				required: true,
			},
		],
		properties: buildProperties(),
	};

	async execute(this: IExecuteFunctions): Promise<INodeExecutionData[][]> {
		const items = this.getInputData();
		const returnData: INodeExecutionData[] = [];

		for (let itemIndex = 0; itemIndex < items.length; itemIndex++) {
			try {
				const operation = this.getNodeParameter('operation', itemIndex) as string;
				const built = buildRequest(
					operation,
					(name, fallback) => this.getNodeParameter(name, itemIndex, fallback),
					(collection) => this.getNodeParameter(collection, itemIndex, {}) as IDataObject,
					(message) => {
						throw new NodeOperationError(this.getNode(), message, { itemIndex });
					},
				);

				const options: IHttpRequestOptions = {
					method: built.method,
					url: built.url,
					json: true,
					headers: { 'User-Agent': 'n8n-nodes-aipaygen/0.1.0' },
				};
				if (built.qs) options.qs = built.qs;
				if (built.body) options.body = built.body;

				const response = await this.helpers.httpRequestWithAuthentication.call(
					this,
					'aiPayGenApi',
					options,
				);

				const json: IDataObject =
					response !== null && typeof response === 'object' && !Array.isArray(response)
						? (response as IDataObject)
						: { result: response as IDataObject[keyof IDataObject] };
				returnData.push({ json, pairedItem: { item: itemIndex } });
			} catch (error) {
				if (this.continueOnFail()) {
					returnData.push({
						json: { error: (error as Error).message },
						pairedItem: { item: itemIndex },
					});
					continue;
				}
				if (error instanceof NodeOperationError) {
					throw new NodeOperationError(this.getNode(), error, { itemIndex });
				}
				throw new NodeApiError(this.getNode(), error as JsonObject, { itemIndex });
			}
		}

		return [returnData];
	}
}
