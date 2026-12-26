// placed.mjs <chromium> <directory>: where the browser has everything of the pages in <directory>/pages.json, a list of { html, width }, to <directory>/places.json: for each page { elements, words, height }.
// elements: of each element from <html> on, in their order, the rectangles that it has, as [x, y, w, h], or null if that can't be compared; words: of each word, by its node and what stands between spaces, [text, rectangle, ...], none if it isn't shown. The pages run no scripts.
// With a third argument a picture of each page goes to <directory>/<number>.png.
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { launch } from "../driver.js";

const [binary, directory, pictures] = process.argv.slice(2);

// Runs in the page.
async function places(pages) {
	const all = [];
	for (const { html, width } of pages) {
		const frame = document.createElement("iframe");
		frame.sandbox = "allow-same-origin";
		frame.style.cssText = `width: ${width}px; height: 600px; border: 0; position: absolute; left: 0; top: 0`;
		document.body.append(frame);
		const page = frame.contentDocument;
		page.open();
		page.write(html);
		page.close();
		// Else letters begin at whole pixels only.
		page.documentElement.style.textRendering = "geometricPrecision";
		await Promise.all([...page.images].map((image) => image.decode().catch(() => {})));
		const round = (value) => Math.round(value * 1000) / 1000;
		const rects = (of) => [...of.getClientRects()].map((one) => [one.x, one.y, one.width, one.height].map(round));
		// The rectangles of blocks in an inline element count for it, too, over the whole width: left out.
		const display = (element) => frame.contentWindow.getComputedStyle(element).display;
		// One without anything of its own to be seen has those of what's in it.
		const is_bare = (one) => {
			const own = frame.contentWindow.getComputedStyle(one);
			return own.display === "inline" && one.children.length > 0 && own.backgroundColor === "rgba(0, 0, 0, 0)" && ["paddingLeft", "borderLeftWidth", "marginLeft"].every((name) => !parseFloat(own[name]));
		};
		const elements = [...page.querySelectorAll("*")].map((one) => is_bare(one) || display(one) === "inline" && [...one.querySelectorAll("*")].some((inner) => !/^(inline|none|contents|math|ruby)/.test(display(inner))) ? null : rects(one));
		const words = [];
		const walk = page.createTreeWalker(page.documentElement, NodeFilter.SHOW_TEXT), range = page.createRange();
		for (let node = walk.nextNode(); node; node = walk.nextNode()) {
			if (node.parentElement.closest("head, script, style, math, svg, select, textarea")) continue;
			for (const word of node.data.matchAll(/[^ \t\r\n\f]+/g)) {
				range.setStart(node, word.index);
				range.setEnd(node, word.index + word[0].length);
				const found = rects(range);
				words.push([word[0], ...found]);
			}
		}
		all.push({ elements, words, height: round(page.documentElement.getBoundingClientRect().height) });
		frame.remove();
	}
	return all;
}

const pages = JSON.parse(readFileSync(join(directory, "pages.json"), "utf8"));
const browser = await launch("chromium", binary, directory, 16);
try {
	writeFileSync(join(directory, "empty.html"), "<!doctype html><title>x</title><body style='margin: 0'>");
	await browser.open(`file://${directory}/empty.html`, 1000, 800);
	const all = [];
	for (let i = 0; i < pages.length; i += 20) all.push(...await browser.evaluate(`(${places})(${JSON.stringify(pages.slice(i, i + 20))})`));
	writeFileSync(join(directory, "places.json"), JSON.stringify(all));
	if (pictures) {
		for (const [i, { html, width }] of pages.entries()) {
			writeFileSync(join(directory, "page.html"), html);
			await browser.open(`file://${directory}/page.html`, width, Math.max(100, Math.min(3000, Math.ceil(all[i].height) + 20)));
			await browser.evaluate(`document.documentElement.style.textRendering = "geometricPrecision"`);
			writeFileSync(join(directory, `${i + 1}.png`), Buffer.from(await browser.picture(), "base64"));
		}
	}
} finally {
	await browser.end();
}
process.exit(0);
