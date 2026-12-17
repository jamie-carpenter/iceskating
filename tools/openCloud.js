// Roblox Open Cloud helper: uploads assets and manages developer products.
// Reads ROBLOX_API_KEY from .env and records every result in assets/manifest.json.
//
//   node tools/openCloud.js upload <file> <Model|Decal|Image|Audio> <displayName>
//   node tools/openCloud.js products:list
//   node tools/openCloud.js products:create <name> <priceInRobux> <description>
const fs = require("fs");
const path = require("path");

const ROOT = path.join(__dirname, "..");
const MANIFEST = path.join(ROOT, "assets", "manifest.json");
const CONFIG = {
	// the account that owns this game and the API key in .env
	userId: 2281359296,
	universeId: 10787670904,
};

function loadEnv() {
	const text = fs.readFileSync(path.join(ROOT, ".env"), "utf8");
	for (const line of text.split(/\r?\n/)) {
		const match = line.match(/^\s*([A-Z0-9_]+)\s*=\s*"?(.*?)"?\s*$/);
		if (match) process.env[match[1]] ??= match[2];
	}
	if (!process.env.ROBLOX_API_KEY) throw new Error("ROBLOX_API_KEY missing from .env");
}

function readManifest() {
	return fs.existsSync(MANIFEST) ? JSON.parse(fs.readFileSync(MANIFEST, "utf8")) : { assets: {}, products: {} };
}

function writeManifest(manifest) {
	fs.writeFileSync(MANIFEST, JSON.stringify(manifest, null, "\t") + "\n");
}

async function api(method, url, body, headers = {}) {
	const res = await fetch(url, { method, body, headers: { "x-api-key": process.env.ROBLOX_API_KEY, ...headers } });
	const text = await res.text();
	if (!res.ok) throw new Error(`${method} ${url} -> ${res.status}: ${text}`);
	return text ? JSON.parse(text) : {};
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const CONTENT_TYPES = {
	".fbx": "model/fbx",
	".png": "image/png",
	".wav": "audio/wav",
	".jpg": "image/jpeg",
	".ogg": "audio/ogg",
	".mp3": "audio/mpeg",
};

async function upload(file, assetType, displayName) {
	const abs = path.resolve(file);
	const contentType = CONTENT_TYPES[path.extname(abs).toLowerCase()];
	if (!contentType) throw new Error(`Unsupported file type: ${abs}`);

	const form = new FormData();
	form.append(
		"request",
		JSON.stringify({
			assetType,
			displayName,
			description: `Ice Skating - ${displayName}`,
			creationContext: { creator: { userId: String(CONFIG.userId) } },
		})
	);
	form.append("fileContent", new Blob([fs.readFileSync(abs)], { type: contentType }), path.basename(abs));

	let op = await api("POST", "https://apis.roblox.com/assets/v1/assets", form);
	for (let i = 0; !op.done && i < 60; i++) {
		await sleep(2000);
		op = await api("GET", `https://apis.roblox.com/assets/v1/${op.path}`);
	}
	if (!op.done) throw new Error(`Upload timed out: ${JSON.stringify(op)}`);
	const assetId = Number(op.response.assetId);

	const manifest = readManifest();
	manifest.assets[displayName] = { assetId, assetType, file: path.relative(ROOT, abs).split(path.sep).join("/") };
	writeManifest(manifest);
	console.log(`${displayName}: ${assetId}`);
	return assetId;
}

const PRODUCTS_URL = `https://apis.roblox.com/developer-products/v2/universes/${CONFIG.universeId}/developer-products`;

async function listProducts() {
	const result = await api("GET", `${PRODUCTS_URL}/creator?pageSize=50`);
	console.log(JSON.stringify(result, null, 2));
	return result.developerProducts ?? [];
}

async function createProduct(name, price, description) {
	const existing = (await listProducts()).find((p) => p.name === name);
	let product = existing;
	if (!product) {
		const form = new FormData();
		form.append("name", name);
		form.append("description", description);
		form.append("price", String(price));
		form.append("isForSale", "true");
		product = await api("POST", PRODUCTS_URL, form);
	}
	const manifest = readManifest();
	manifest.products[name] = { productId: Number(product.productId), price: Number(price) };
	writeManifest(manifest);
	console.log(`${name}: ${product.productId}`);
}

async function main() {
	loadEnv();
	const [command, ...args] = process.argv.slice(2);
	if (command === "upload") return upload(args[0], args[1], args[2]);
	if (command === "products:list") return listProducts();
	if (command === "products:create") return createProduct(args[0], Number(args[1]), args[2] ?? "");
	console.log("usage: upload <file> <type> <name> | products:list | products:create <name> <price> <description>");
}

main().catch((err) => {
	console.error(err.message);
	process.exit(1);
});
