// late.mjs chromium|firefox <browser> <directory> <number of songs>: opens <directory>/list.html without its script, uses the page as it came as HTML, then adds
// the script. Says what is wrong then, one thing on each line. The browser gets a new profile in the directory.
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { serve } from "../../page/serve.mjs";
import { launch } from "../driver.js";

const [kind, binary, directory, count] = process.argv.slice(2);
writeFileSync(join(directory, "late.html"), readFileSync(join(directory, "list.html"), "utf8").replace(/<script.*?<\/script>/, ""));
const { server, address } = await serve(directory);
const wrong = [];
const browser = await launch(kind, binary, directory);
async function begin() {
	await browser.open(`${address}late.html?count=${count}`, 1040, 480);
	await browser.evaluate(`(() => {
		globalThis.old = [...document.body.querySelectorAll("*")];
		globalThis.seen = [];
		new MutationObserver((all) => {
			for (const { type, target, attributeName, addedNodes, removedNodes } of all) {
				for (const node of removedNodes) if (old.includes(node)) seen.push("removed " + node.nodeName + " " + node.id);
				if (type === "attributes" && old.includes(target)) seen.push(attributeName + " of " + target.nodeName + " " + target.id);
				for (const node of addedNodes) if (node.nodeName !== "TBODY" && old.includes(target)) seen.push("added " + node.nodeName);
			}
		}).observe(document.body, { subtree: true, childList: true, attributes: true });
	})()`);
}
async function go_on() {
	await browser.evaluate(`new Promise((go_on) => {
		document.body.append(Object.assign(document.createElement("script"), { type: "module", src: "/example/song_program.js" }));
		const look = () => globalThis.view ? requestAnimationFrame(() => requestAnimationFrame(go_on)) : setTimeout(look, 20);
		look();
	})`);
	for (const problem of browser.problems.splice(0)) wrong.push(problem);
}
async function same(what, expression, wanted) {
	const is = JSON.stringify(await browser.evaluate(expression));
	if (is !== JSON.stringify(wanted)) wrong.push(`${what}: ${is} instead of ${JSON.stringify(wanted)}`);
}
try {
	await begin();
	await go_on();
	await same("elements that are gone", "old.filter((node) => !node.isConnected && node.nodeName !== 'SCRIPT').length", 0);
	// The field had the focus at the start only. Tab gets to a table without an active line, which only a script can move.
	await same("what has changed", "[...new Set(seen)].filter((one) => one !== 'added SCRIPT')", ["autofocus of INPUT search", "tabindex of TABLE main:list"]);

	await begin();
	const at = await browser.evaluate("(({ x, y, width, height }) => [x + width / 2, y + height / 2])(document.getElementById('search').getBoundingClientRect())");
	await browser.click(...at);
	await browser.type("winter");
	await browser.press("left");
	await go_on();
	await same("the field", "document.getElementById('search').value", "winter");
	await same("what is searched for", "view.looks_for()", "winter");
	await same("the caret", "document.getElementById('search').selectionStart", 5);
	await same("the focus", "document.activeElement.id", "search");
	await browser.type("x");
	await same("typing goes on", "document.getElementById('search').value", "wintexr");

	await begin();
	await browser.wheel(300, 300, 1000);
	await browser.evaluate("new Promise((go_on) => setTimeout(go_on, 700))");
	const before = await browser.evaluate("scrollY");
	if (before < 500) wrong.push(`the HTML alone doesn't scroll: ${before}`);
	await go_on();
	await same("where it is scrolled to", "scrollY", before);
} finally {
	await browser.end();
	server.close();
	server.closeAllConnections();
}
console.log(wrong.join("\n"));
