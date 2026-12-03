import type {
	IAuthenticateGeneric,
	ICredentialTestRequest,
	ICredentialType,
	INodeProperties,
} from 'n8n-workflow';

export class AIPayGenApi implements ICredentialType {
	name = 'aiPayGenApi';

	displayName = 'AIPayGen API';

	icon = 'file:../nodes/AiPayGen/aipaygen.svg' as const;

	documentationUrl = 'https://aipaygen.com/docs';

	properties: INodeProperties[] = [
		{
			displayName: 'API Key',
			name: 'apiKey',
			type: 'string',
			typeOptions: { password: true },
			default: '',
			required: true,
			description:
				'Your AIPayGen key (starts with apg_). Get a free one with: curl -X POST https://aipaygen.com/v1/keys',
		},
	];

	authenticate: IAuthenticateGeneric = {
		type: 'generic',
		properties: {
			headers: {
				Authorization: '=Bearer {{$credentials.apiKey}}',
			},
		},
	};

	test: ICredentialTestRequest = {
		request: {
			baseURL: 'https://aipaygen.com',
			url: '/v1/whoami',
			method: 'GET',
		},
	};
}
