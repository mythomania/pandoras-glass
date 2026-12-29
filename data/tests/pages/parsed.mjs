// parsed.mjs chromium|firefox <browser> <directory>: what the browser makes of each page in <directory>/pages.json, a list of texts, to <directory>/trees.json: a list of the same trees as texts, as
// lua/everything_tests/html_test.lua writes its own. DOMParser runs no scripts and loads nothing. The browser gets a new profile in the directory.
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { launch } from "../../../tools/css/driver.js";

const [kind, binary, directory] = process.argv.slice(2);

// Runs in the page.
function trees(pages) {
	const KINDS = { "http://www.w3.org/1999/xhtml": "", "http://www.w3.org/2000/svg": "svg ", "http://www.w3.org/1998/Math/MathML": "math " };
	return pages.map((source) => {
		const page = new DOMParser().parseFromString(source, "text/html");
		const out = [];
		let last = null;
		const add = (depth, says, is_text) => {
			if (last && last.is_text && is_text && last.depth === depth) last.says += says;
			else out.push(last = { depth, says, is_text });
		};
		const look = (parent, depth) => {
			for (const node of parent.childNodes) {
				if (node.nodeType === Node.TEXT_NODE || node.nodeType === Node.CDATA_SECTION_NODE) add(depth, node.data, true);
				if (node.nodeType !== Node.ELEMENT_NODE) continue;
				add(depth, `<${KINDS[node.namespaceURI]}${node.localName}>`, false);
				for (const line of [...node.attributes].map((one) => `${one.namespaceURI ? one.name.replace(":", " ") : one.name}="${one.value}"`).sort()) add(depth + 1, line, false);
				if (node.content) {
					add(depth + 1, "content", false);
					look(node.content, depth + 2);
				}
				look(node, depth + 1);
			}
		};
		look(page, 0);
		return [page.compatMode, ...out.map((one) => "  ".repeat(one.depth) + (one.is_text ? `"${one.says}"` : one.says))].join("\n");
	});
}

const pages = JSON.parse(readFileSync(join(directory, "pages.json"), "utf8"));
const browser = await launch(kind, binary, directory, 16);
try {
	await browser.open("about:blank", 800, 600);
	const all = [];
	for (let i = 0; i < pages.length; i += 100) all.push(...await browser.evaluate(`(${trees})(${JSON.stringify(pages.slice(i, i + 100))})`));
	writeFileSync(join(directory, "trees.json"), JSON.stringify(all));
} finally {
	await browser.end();
}
