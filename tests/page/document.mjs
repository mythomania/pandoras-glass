// document.mjs chromium|firefox <browser> <directory>: opens page.html there, whose frames are short.html and long.html with the headers of frame_headers.json, and prints line by line what
// tests/pages_page_test.lua asks about. The browser gets a new profile in the directory.
import { readFileSync } from "node:fs";
import { createServer } from "node:http";
import { extname, join } from "node:path";
import { launch } from "../driver.js";

const [kind, binary, directory] = process.argv.slice(2);
const kinds = { ".css": "text/css", ".html": "text/html", ".js": "text/javascript" }, framed = JSON.parse(readFileSync(join(directory, "frame_headers.json"), "utf8"));
const policy = readFileSync(join(directory, "policy"), "utf8"), asked = [];
const server = createServer((request, response) => {
	const path = request.url.slice(1);
	asked.push(path);
	const is_framed = path === "short.html" || path === "long.html";
	try {
		const body = readFileSync(join(directory, path));
		for (const [name, value] of Object.entries(is_framed ? framed : { "Content-Type": kinds[extname(path)] ?? "text/plain", "Content-Security-Policy": policy })) response.setHeader(name, value);
		response.end(body);
	} catch {
		response.statusCode = 404;
		response.end();
	}
});
await new Promise((go_on) => server.listen(0, "127.0.0.1", go_on));
const browser = await launch(kind, binary, directory);
await browser.open(`http://127.0.0.1:${server.address().port}/page.html`, 800, 600);
const said = await browser.evaluate(`new Promise((go_on) => {
	let last = "", count = 0;
	const look = () => {
		const now = [...document.querySelectorAll("iframe")].map((frame) => [frame.clientHeight, frame.contentDocument?.documentElement?.scrollHeight, frame.contentDocument?.readyState].join(" ")).join();
		count = now === last ? count + 1 : 0;
		last = now;
		if (count < 30) return requestAnimationFrame(look);
		go_on([...document.querySelectorAll("iframe")].map((frame) => ({ shown: frame.clientHeight, all: Math.ceil(frame.contentDocument.documentElement.getBoundingClientRect().height),
			text: frame.contentDocument.body.textContent.replace(/\\s+/g, "") })));
	};
	look();
})`);
await browser.evaluate(`void (globalThis.taken = [], addEventListener("keydown", (e) => { taken.push(e.key + e.defaultPrevented); e.preventDefault(); }))`);
await browser.press("ctrl+f");
const taken = await browser.evaluate("taken.join()");
const found = kind === "chromium" ? await browser.evaluate(`frames[1].find("Where it is")`) : undefined;
for (const [name, value] of Object.entries({
	short_shown: said[0].shown, short_all: said[0].all, short_text: said[0].text, long_shown: said[1].shown, long_size: Buffer.byteLength(said[1].text), taken, found,
	asked: asked.filter((path) => !path.endsWith(".js") && path !== "favicon.ico").sort().join(" "), problems: browser.problems.join(" "),
})) console.log(`${name}: ${value}`);
await browser.end();
server.close();
