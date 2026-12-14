// Local sync server for Studio playtesting without the Rojo plugin.
// Serves the scripts described by default.project.json as JSON; Studio pulls them with
// loadstring(game:GetService("HttpService"):GetAsync("http://localhost:34873/sync.luau"))()
//   (append ?packages=1 to the sync.luau URL to also mirror Packages)
//
//   node tools/devServer.js            (run `npm run build:rojo` first when files are added)
const fs = require("fs");
const http = require("http");
const path = require("path");

const ROOT = path.join(__dirname, "..");
const PORT = 34873;
let SKIP = new Set(["Packages"]);

function scriptInfo(file) {
	const base = path.basename(file);
	const match = base.match(/^(.*?)(\.server|\.client)?\.(luau|lua)$/);
	if (!match) return null;
	// emitLegacyScripts is false, so like Rojo both script kinds are Scripts with a RunContext
	const runContext = match[2] === ".server" ? "Server" : match[2] === ".client" ? "Client" : undefined;
	return { name: match[1], className: runContext ? "Script" : "ModuleScript", runContext };
}

function addFile(out, instancePath, file, className, runContext) {
	const source = fs.readFileSync(file, "utf8");
	out.push({ path: instancePath, className, source, runContext });
}

function addDirectory(out, instancePath, dir) {
	// a directory with its own project file (e.g. a Wally package) is described by that file
	const nestedProject = path.join(dir, "default.project.json");
	if (fs.existsSync(nestedProject)) {
		const project = JSON.parse(fs.readFileSync(nestedProject, "utf8"));
		walk(out, project.tree, instancePath, dir);
		return;
	}
	const entries = fs.readdirSync(dir, { withFileTypes: true });
	const init = entries.find((e) => e.isFile() && /^init(\.server|\.client)?\.(luau|lua)$/.test(e.name));
	if (init) {
		const info = scriptInfo(init.name);
		addFile(out, instancePath, path.join(dir, init.name), info.className, info.runContext);
	} else {
		out.push({ path: instancePath, className: "Folder" });
	}
	for (const entry of entries) {
		if (entry === init) continue;
		const full = path.join(dir, entry.name);
		if (entry.isDirectory()) {
			addDirectory(out, [...instancePath, entry.name], full);
		} else {
			const info = scriptInfo(entry.name);
			if (info) addFile(out, [...instancePath, info.name], full, info.className, info.runContext);
		}
	}
}

function walk(out, node, instancePath, baseDir = ROOT) {
	if (node.$path) {
		const full = path.join(baseDir, node.$path);
		if (fs.statSync(full).isDirectory()) {
			addDirectory(out, instancePath, full);
		} else {
			const info = scriptInfo(full);
			addFile(out, instancePath, full, info.className, info.runContext);
		}
	} else if (instancePath.length > 1) {
		out.push({ path: instancePath, className: node.$className || "Folder" });
	}
	for (const [key, child] of Object.entries(node)) {
		if (key.startsWith("$") || SKIP.has(key)) continue;
		walk(out, child, [...instancePath, key], baseDir);
	}
}

function buildTree() {
	const project = JSON.parse(fs.readFileSync(path.join(ROOT, "default.project.json"), "utf8"));
	const out = [];
	for (const [service, node] of Object.entries(project.tree)) {
		if (service.startsWith("$")) continue;
		walk(out, node, [service]);
	}
	return out;
}

const server = http.createServer((req, res) => {
	try {
		const url = new URL(req.url, "http://localhost");
		SKIP = new Set(url.searchParams.get("packages") ? [] : ["Packages"]);
		if (url.pathname === "/tree") {
			res.writeHead(200, { "Content-Type": "application/json" });
			res.end(JSON.stringify(buildTree()));
		} else if (url.pathname === "/sync.luau") {
			res.writeHead(200, { "Content-Type": "text/plain" });
			res.end(fs.readFileSync(path.join(__dirname, "devSync.luau"), "utf8").replace("__QUERY__", url.search));
		} else {
			res.writeHead(404);
			res.end();
		}
	} catch (err) {
		res.writeHead(500);
		res.end(String(err.stack || err));
	}
});

server.listen(PORT, () => console.log(`dev sync server on http://localhost:${PORT}`));
