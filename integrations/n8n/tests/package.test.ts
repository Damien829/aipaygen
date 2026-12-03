import { describe, expect, it } from 'vitest';
import pkg from '../package.json';
import { AIPayGenApi } from '../credentials/AIPayGenApi.credentials';

describe('credential', () => {
	const cred = new AIPayGenApi();

	it('has one required password field named apiKey', () => {
		expect(cred.name).toBe('aiPayGenApi');
		expect(cred.properties).toHaveLength(1);
		expect(cred.properties[0]).toMatchObject({ name: 'apiKey', type: 'string', required: true });
		expect(cred.properties[0].typeOptions?.password).toBe(true);
	});

	it('authenticates with a Bearer header', () => {
		expect(cred.authenticate).toEqual({
			type: 'generic',
			properties: { headers: { Authorization: '=Bearer {{$credentials.apiKey}}' } },
		});
	});

	it('tests against the free whoami endpoint', () => {
		expect(cred.test.request).toMatchObject({
			baseURL: 'https://aipaygen.com',
			url: '/v1/whoami',
			method: 'GET',
		});
	});
});

describe('package.json', () => {
	it('follows the community node naming and keyword rules', () => {
		expect(pkg.name).toBe('n8n-nodes-aipaygen');
		expect(pkg.name.startsWith('n8n-nodes-')).toBe(true);
		expect(pkg.keywords).toContain('n8n-community-node-package');
		expect(pkg.license).toBe('MIT');
		expect(pkg.author.email).toBeTruthy();
	});

	it('declares no runtime dependencies', () => {
		expect(pkg.dependencies).toBeUndefined();
		expect(pkg.peerDependencies['n8n-workflow']).toBeDefined();
	});

	it('publishes only dist and points n8n at it', () => {
		expect(pkg.files).toEqual(['dist']);
		expect(pkg.n8n.n8nNodesApiVersion).toBe(1);
		for (const p of [...pkg.n8n.credentials, ...pkg.n8n.nodes])
			expect(p.startsWith('dist/')).toBe(true);
	});

	it('has the built n8n files and icons (run after npm run build)', async () => {
		expect(pkg.n8n.nodes).toEqual(['dist/nodes/AiPayGen/AiPayGen.node.js']);
		expect(pkg.n8n.credentials).toEqual(['dist/credentials/AIPayGenApi.credentials.js']);
		const node = await import('../dist/nodes/AiPayGen/AiPayGen.node.js');
		expect(typeof node.AiPayGen).toBe('function');
		const cred = await import('../dist/credentials/AIPayGenApi.credentials.js');
		expect(typeof cred.AIPayGenApi).toBe('function');
		const icons = Object.keys(import.meta.glob('../dist/nodes/AiPayGen/*.svg', { query: '?raw' }));
		expect(icons.map((i) => i.split('/').pop()).sort()).toEqual([
			'aipaygen.dark.svg',
			'aipaygen.light.svg',
		]);
	});
});
