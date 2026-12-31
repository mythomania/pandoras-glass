// serve.mjs <directory> [port]: serves the output of lua/annotated_lua/page.lua on 127.0.0.1, for trying it out.
import { readFileSync } from "node:fs";
import { createServer } from "node:http";
import { extname, join, normalize } from "node:path";
import { pathToFileURL } from "node:url";

const kinds = { ".css": "text/css", ".html": "text/html", ".js": "text/javascript" };

// Starts a server and returns it and its address. port: 0 for any free port. headers: Added to each response; replaces those set here.
export async function serve(directory, port = 0, headers = {}) {
	const server = createServer((request, response) => {
		try {
			const path = normalize(decodeURIComponent(new URL(request.url, "http://localhost").pathname));
			const text = readFileSync(join(directory, path));
			response.setHeader("content-type", kinds[extname(path)] ?? "text/plain");
			// So that a reload shows the result of a new build.
			response.setHeader("cache-control", "no-cache");
			for (const [name, value] of Object.entries(headers)) response.setHeader(name, value);
			response.end(text);
		} catch {
			response.statusCode = 404;
			response.end();
		}
	});
	await new Promise((go_on, fail) => {
		server.on("error", fail);
		server.listen(port, "127.0.0.1", go_on);
	});
	return { server, address: `http://127.0.0.1:${server.address().port}/` };
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
	const { address } = await serve(process.argv[2] ?? ".", Number(process.argv[3] ?? 0));
	console.log(`${address}list.html`);
}
