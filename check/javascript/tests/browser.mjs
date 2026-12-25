// browser.mjs <directory> <new directory for its profile> <browser>: runs modules of the directory in a page of a browser
// without a window, and compares what they say. The standard input has a line "<module> <first> <last> <count> <file>" for
// each; the file has what run(seed, count, line) has to say for those seeds.
import { spawn } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { createServer } from "node:http";
import { extname, join, normalize } from "node:path";

const [directory, profile, browser] = process.argv.slice(2);
const wanted = readFileSync(0, "utf8").trim().split("\n").map((line) => {
	const [name, first, last, count, file] = line.split(" ");
	return { name, first: +first, last: +last, count: +count, hash: createHash("sha256").update(readFileSync(file)).digest("hex") };
});
const script = `
const said = [];
try {
	for (const one of ${JSON.stringify(wanted)}) {
		const { run } = await import("./" + one.name);
		const lines = [], start = performance.now();
		for (let seed = one.first; seed <= one.last; seed++) run(seed, one.count, (text) => lines.push(text + "\\n"));
		const ms = Math.round(performance.now() - start);
		const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(lines.join("")));
		said.push({ name: one.name, ms, lines: lines.length, hash: Array.from(new Uint8Array(hash), (b) => b.toString(16).padStart(2, "0")).join("") });
	}
} catch (error) {
	said.push({ error: String(error) });
}
await fetch("/said", { method: "POST", body: JSON.stringify(said) });
`;
const kinds = { ".js": "text/javascript", ".map": "application/json" };
const server = createServer((request, response) => {
	const path = normalize(new URL(request.url, "http://localhost").pathname);
	response.setHeader("content-security-policy", "default-src 'none'; script-src 'self'; connect-src 'self'");
	if (request.method === "POST" && path === "/said") {
		let body = "";
		request.on("data", (part) => (body += part));
		request.on("end", () => { response.end(); finish(JSON.parse(body)); });
	} else if (path === "/") {
		response.setHeader("content-type", "text/html");
		response.end('<!doctype html><meta charset="utf-8"><title>Test</title><script type="module" src="/test.js"></script>');
	} else {
		try {
			const text = path === "/test.js" ? script : readFileSync(join(directory, path));
			response.setHeader("content-type", kinds[extname(path)] ?? "text/plain");
			response.end(text);
		} catch {
			response.statusCode = 404;
			response.end();
		}
	}
});
let child;
function finish(said) {
	clearTimeout(timer);
	let good = said.length === wanted.length;
	for (const [index, one] of said.entries()) {
		const same = one.hash === wanted[index]?.hash;
		good &&= same;
		console.log(one.error ?? `${one.name}: ${one.lines} lines ${same ? "the same" : "DIFFERENT"}, ${one.ms} ms`);
	}
	process.exitCode = good ? 0 : 1;
	server.close();
	server.closeAllConnections();
	// The browser has processes of its own, all in the group that it leads.
	try { process.kill(-child.pid, "SIGKILL"); } catch {}
}
const timer = setTimeout(() => finish([{ error: "the browser said nothing for 60 seconds" }]), 60000);
server.listen(0, "127.0.0.1", () => {
	const address = `http://127.0.0.1:${server.address().port}/`;
	mkdirSync(profile);
	// Nothing but this machine: extensions that Firefox installs from the network open pages in front of this one. Port 9
	// discards what it gets, if there is anything.
	const settings = { "network.proxy.type": 1, "network.proxy.http": "127.0.0.1", "network.proxy.http_port": 9,
		"network.proxy.ssl": "127.0.0.1", "network.proxy.ssl_port": 9, "datareporting.policy.dataSubmissionEnabled": false };
	writeFileSync(join(profile, "user.js"), Object.entries(settings).map(([name, value]) => `user_pref("${name}", ${JSON.stringify(value)});\n`).join(""));
	const options = /firefox/i.test(browser) ? ["--headless", "--no-remote", "--profile", profile, address]
		: ["--headless", "--disable-gpu", "--no-first-run", "--disable-background-networking", "--disable-component-update",
			"--proxy-server=127.0.0.1:9", `--user-data-dir=${profile}`, address];
	child = spawn(browser, options, { stdio: "ignore", detached: true });
	child.on("error", (error) => finish([{ error: String(error) }]));
});
