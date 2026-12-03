/**
 * The ONE table that drives the node: every operation, its input fields and its price come from here.
 * To add a tool, add one entry to TOOLS. Names, fields and prices mirror the AIPayGen tool registry
 * (https://aipaygen.com/tools).
 */

export type FieldType = 'string' | 'number' | 'boolean' | 'options' | 'list';

export interface ToolFieldOption {
	name: string;
	value: string;
}

export interface ToolField {
	/** The API parameter name. */
	name: string;
	label: string;
	kind: FieldType;
	help: string;
	/** Required fields sit at the top of the operation; optional ones go under "Options". */
	required?: boolean;
	initial?: string | number | boolean;
	placeholder?: string;
	/** For kind 'options'. */
	options?: ToolFieldOption[];
	/** For kind 'number'. */
	min?: number;
	max?: number;
}

export interface ToolDef {
	/** API tool name: the path segment in /v1/<name>. */
	name: string;
	/** Operation label in the dropdown. */
	label: string;
	/** Short sentence for the dropdown description. */
	description: string;
	/** Per-call price in micro-USD (1_000_000 = $1), as in the AIPayGen registry. 0 = free. */
	priceMicro: number;
	method: 'GET' | 'POST';
	fields: ToolField[];
}

const opts = (...values: string[]): ToolFieldOption[] => values.map((v) => ({ name: v, value: v }));

export const TOOLS: ToolDef[] = [
	{
		name: 'text_utils',
		label: 'Text Utilities',
		description: 'Hashes, Base64/URL encoding, slugs, UUIDs, JSON formatting, text stats',
		priceMicro: 1000,
		method: 'GET',
		fields: [
			{
				name: 'op',
				label: 'Function',
				kind: 'options',
				required: true,
				initial: 'sha256',
				help: 'Which text operation to run',
				options: opts(
					'sha256',
					'sha1',
					'sha512',
					'base64_encode',
					'base64_decode',
					'url_encode',
					'url_decode',
					'slugify',
					'uuid',
					'json_format',
					'stats',
					'readability',
				),
			},
			{
				name: 'text',
				label: 'Text',
				kind: 'string',
				required: true,
				initial: '',
				help: 'Input text, up to 100,000 characters (leave empty for uuid)',
			},
			{
				name: 'count',
				label: 'UUID Count',
				kind: 'number',
				min: 1,
				max: 100,
				initial: 1,
				help: 'How many UUIDs to generate (uuid only)',
			},
		],
	},
	{
		name: 'dns_lookup',
		label: 'DNS Lookup',
		description: 'Resolve DNS records and identify the DNS host and email provider',
		priceMicro: 1000,
		method: 'GET',
		fields: [
			{
				name: 'domain',
				label: 'Domain',
				kind: 'string',
				required: true,
				initial: '',
				placeholder: 'stripe.com',
				help: 'Domain name to resolve',
			},
			{
				name: 'types',
				label: 'Record Types',
				kind: 'list',
				placeholder: 'A,MX,TXT',
				help: 'Comma-separated record types: A, AAAA, CNAME, MX, NS, TXT, SOA, CAA. Defaults to A, AAAA, MX, NS, TXT.',
			},
		],
	},
	{
		name: 'domain_whois',
		label: 'Domain WHOIS (RDAP)',
		description: 'Registrar, creation and expiry dates, domain age, nameservers, DNSSEC',
		priceMicro: 2000,
		method: 'GET',
		fields: [
			{
				name: 'domain',
				label: 'Domain',
				kind: 'string',
				required: true,
				initial: '',
				placeholder: 'openai.com',
				help: 'Domain name to look up',
			},
		],
	},
	{
		name: 'ssl_certificates',
		label: 'SSL Certificates',
		description: 'Current certificate, issuer, days to expiry and subdomains from CT logs',
		priceMicro: 3000,
		method: 'GET',
		fields: [
			{
				name: 'domain',
				label: 'Domain',
				kind: 'string',
				required: true,
				initial: '',
				placeholder: 'stripe.com',
				help: 'Domain name to check',
			},
		],
	},
	{
		name: 'tech_stack',
		label: 'Website Tech Stack',
		description: 'Detect the framework, CMS, hosting, analytics and more behind a website',
		priceMicro: 3000,
		method: 'GET',
		fields: [
			{
				name: 'url',
				label: 'URL',
				kind: 'string',
				required: true,
				initial: '',
				placeholder: 'https://linear.app',
				help: 'Website URL or domain',
			},
		],
	},
	{
		name: 'page_to_markdown',
		label: 'Page to Markdown',
		description: 'Fetch a web page and return its main content as clean Markdown',
		priceMicro: 2000,
		method: 'GET',
		fields: [
			{
				name: 'url',
				label: 'URL',
				kind: 'string',
				required: true,
				initial: '',
				placeholder: 'https://blog.cloudflare.com',
				help: 'Page URL',
			},
			{
				name: 'max_chars',
				label: 'Max Characters',
				kind: 'number',
				min: 1000,
				max: 100000,
				initial: 20000,
				help: 'Maximum Markdown length (1,000 to 100,000)',
			},
		],
	},
	{
		name: 'site_metadata',
		label: 'Site Metadata',
		description: 'Title, description, social profiles, public contacts, key pages and feeds',
		priceMicro: 2000,
		method: 'GET',
		fields: [
			{
				name: 'url',
				label: 'URL',
				kind: 'string',
				required: true,
				initial: '',
				placeholder: 'https://www.notion.so',
				help: 'Website URL or domain',
			},
		],
	},
	{
		name: 'security_headers',
		label: 'Security Headers',
		description: "Grade a website's HTTP security headers A-F and list what is missing",
		priceMicro: 1000,
		method: 'GET',
		fields: [
			{
				name: 'url',
				label: 'URL',
				kind: 'string',
				required: true,
				initial: '',
				placeholder: 'https://example.com',
				help: 'Website URL or domain',
			},
		],
	},
	{
		name: 'email_security',
		label: 'Email Security Audit',
		description: "Audit a domain's SPF, DMARC, DKIM, MTA-STS and BIMI with an A-F grade",
		priceMicro: 2000,
		method: 'GET',
		fields: [
			{
				name: 'domain',
				label: 'Domain',
				kind: 'string',
				required: true,
				initial: '',
				placeholder: 'github.com',
				help: 'Domain name to audit',
			},
		],
	},
	{
		name: 'search_marketplace',
		label: 'Search Marketplace',
		description: 'Search APIs, MCP servers, skills and agents in the AIPayGen marketplace',
		priceMicro: 0,
		method: 'GET',
		fields: [
			{
				name: 'query',
				label: 'Query',
				kind: 'string',
				required: true,
				initial: '',
				placeholder: 'weather forecast API',
				help: "What you need. Constraints in words are applied, e.g. 'under $0.01' or 'pay per call'.",
			},
			{
				name: 'kind',
				label: 'Kind',
				kind: 'string',
				help: 'Limit results to one kind of listing (for example api, mcp, skill, agent)',
			},
			{
				name: 'limit',
				label: 'Limit',
				kind: 'number',
				min: 1,
				max: 50,
				initial: 10,
				help: 'Max number of results to return',
			},
		],
	},
	{
		name: 'find_tool',
		label: 'Find Tool',
		description: 'Describe a job and get the best matching APIs and MCP servers with call details',
		priceMicro: 0,
		method: 'GET',
		fields: [
			{
				name: 'need',
				label: 'Need',
				kind: 'string',
				required: true,
				initial: '',
				placeholder: 'current weather for a city',
				help: 'What you want to get done, in plain words (3 to 300 characters)',
			},
			{
				name: 'pay_with_x402',
				label: 'Only x402-Payable',
				kind: 'boolean',
				initial: false,
				help: 'Whether to return only options payable per call with x402',
			},
			{
				name: 'limit',
				label: 'Limit',
				kind: 'number',
				min: 1,
				max: 10,
				initial: 5,
				help: 'Max number of options to return',
			},
		],
	},
	{
		name: 'ai_crawler_check',
		label: 'AI Crawler Check',
		description: "Which AI crawlers a site's robots.txt allows or blocks",
		priceMicro: 0,
		method: 'GET',
		fields: [
			{
				name: 'url',
				label: 'URL',
				kind: 'string',
				required: true,
				initial: '',
				placeholder: 'https://example.com',
				help: 'The site to check',
			},
		],
	},
	{
		name: 'ai_terms',
		label: 'AI Terms Lookup',
		description: "Read a site's AI Terms file: may your agent read this page, for which use?",
		priceMicro: 0,
		method: 'GET',
		fields: [
			{
				name: 'url',
				label: 'URL',
				kind: 'string',
				required: true,
				initial: '',
				placeholder: 'https://example.com/blog/post',
				help: 'The page you want to read',
			},
			{
				name: 'use',
				label: 'Use',
				kind: 'options',
				initial: 'agent',
				help: 'What you will do with the page',
				options: opts('search', 'answer', 'training', 'agent'),
			},
		],
	},
	{
		name: 'summarize',
		label: 'Summarize',
		description: 'Summarize text or a web page into a TL;DR, bullets or a paragraph',
		priceMicro: 3000,
		method: 'POST',
		fields: [
			{
				name: 'text',
				label: 'Text',
				kind: 'string',
				help: 'Text to summarize (first 12,000 characters are used). Use this or URL.',
			},
			{
				name: 'url',
				label: 'URL',
				kind: 'string',
				help: 'A public web page to summarize instead of text',
			},
			{
				name: 'style',
				label: 'Style',
				kind: 'options',
				initial: 'bullets',
				help: 'Shape of the summary',
				options: opts('bullets', 'paragraph', 'tldr'),
			},
			{
				name: 'max_words',
				label: 'Max Words',
				kind: 'number',
				min: 10,
				max: 500,
				initial: 120,
				help: 'Rough length limit for the summary',
			},
			{
				name: 'language',
				label: 'Language',
				kind: 'string',
				help: "Write the summary in this language. Default: the source's language.",
			},
		],
	},
	{
		name: 'extract_data',
		label: 'Extract Structured Data',
		description: 'Turn text or a web page into a JSON object with the fields you name',
		priceMicro: 4000,
		method: 'POST',
		fields: [
			{
				name: 'fields',
				label: 'Fields',
				kind: 'list',
				required: true,
				initial: '',
				placeholder: 'company,price: monthly price in USD,emails',
				help: 'Comma-separated fields to extract, each optionally with a hint after a colon (1 to 30 fields)',
			},
			{
				name: 'text',
				label: 'Text',
				kind: 'string',
				help: 'Text to read (first 12,000 characters are used). Use this or URL.',
			},
			{
				name: 'url',
				label: 'URL',
				kind: 'string',
				help: 'A public web page to read instead of text',
			},
		],
	},
	{
		name: 'translate',
		label: 'Translate',
		description: 'Translate text between 100+ languages (up to 2,000 characters)',
		priceMicro: 3000,
		method: 'GET',
		fields: [
			{
				name: 'text',
				label: 'Text',
				kind: 'string',
				required: true,
				initial: '',
				help: 'The text to translate (up to 2,000 characters)',
			},
			{
				name: 'target_lang',
				label: 'Target Language',
				kind: 'string',
				required: true,
				initial: '',
				placeholder: 'Spanish',
				help: 'Language to translate into, as a name or code (Spanish, es, pt-BR)',
			},
			{
				name: 'source_lang',
				label: 'Source Language',
				kind: 'string',
				help: 'Source language, if known. Detected automatically when left empty.',
			},
		],
	},
];

/** Price in USD for display, e.g. 1000 -> "$0.001", 0 -> "free". */
export function formatPrice(priceMicro: number): string {
	if (priceMicro === 0) return 'free';
	return `$${(priceMicro / 1_000_000).toFixed(3)}`;
}

export const TOOLS_BY_NAME: Record<string, ToolDef> = Object.fromEntries(
	TOOLS.map((t) => [t.name, t]),
);
