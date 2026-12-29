// styled.mjs <chromium> <directory>: what each element of the pages in <directory>/pages.json, a list of texts, looks like in the browser, to <directory>/styles.json: for each page a list of
// its elements from <html> on, in their order, each { property: value } with values as lua/everything_tests/by_hand/pages_styles_test.lua writes its own. <directory>/values.json: a list of [property, value] ->
// <directory>/taken.json: whether the browser takes each. The pages run no scripts.
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { launch } from "../../../tools/css/driver.js";

const [binary, directory] = process.argv.slice(2);

// Runs in the page.
async function styles(pages, dark) {
	const number = (value) => String(Math.round(value * 100) / 100 + 0);
	const length = (value) => {
		if (value.unit) return number(value.value) + (value.unit === "percent" ? "%" : value.unit === "number" ? "" : value.unit);
		if (value.operator === "sum") {
			let px = 0, percent = 0;
			for (const one of value.values) if (one.unit) one.unit === "percent" ? percent += one.value : px += one.value; else return value.toString();
			return percent ? `calc(${number(percent)}% + ${number(px)}px)` : number(px) + "px";
		}
		return value.toString();
	};
	const color = (text) => {
		const parts = /^rgba?\(([\d.]+), ([\d.]+), ([\d.]+)(?:, ([\d.]+))?\)$/.exec(text);
		if (!parts) return text;
		const byte = (value) => Math.round(value).toString(16).padStart(2, "0");
		return byte((parts[4] ?? 1) * 255) + byte(parts[1]) + byte(parts[2]) + byte(parts[3]);
	};
	const LENGTHS = ("margin-top margin-right margin-bottom margin-left padding-top padding-right padding-bottom padding-left width height min-width min-height max-width max-height " +
		"border-top-left-radius border-bottom-right-radius font-size line-height text-indent letter-spacing word-spacing vertical-align tab-size text-underline-offset").split(" ");
	const COLORS = "color background-color border-top-color border-right-color border-bottom-color border-left-color text-decoration-color".split(" ");
	const WORDS = ("display direction box-sizing font-weight font-style font-family visibility overflow-x overflow-y text-align text-transform text-decoration-line text-decoration-style white-space overflow-wrap " +
		"word-break list-style-type list-style-position border-collapse border-spacing caption-side empty-cells table-layout position opacity unicode-bidi border-top-style border-right-style border-bottom-style " +
		"border-left-style border-top-width border-left-width box-shadow text-shadow content quotes").split(" ");
	const all = [];
	const frame = document.createElement("iframe");
	frame.sandbox = "allow-same-origin";
	frame.style.cssText = "width: 800px; height: 600px; border: 0";
	document.body.append(frame);
	for (const source of pages) {
		// Not srcdoc, where no page is in quirks mode.
		frame.contentDocument.open();
		frame.contentDocument.write(source);
		frame.contentDocument.close();
		frame.contentDocument.documentElement.getBoundingClientRect();
		const view = frame.contentWindow, page = frame.contentDocument;
		all.push([...page.querySelectorAll("*")].map((element) => {
			const map = element.computedStyleMap(), own = view.getComputedStyle(element), out = { tag: element.localName };
			for (const name of LENGTHS) {
				const value = map.get(name);
				out[name] = value ? length(value) : own.getPropertyValue(name);
				if (out[name] === "-webkit-baseline-middle") out[name] = "middle";
				if (name.startsWith("min-") && out[name] === "auto") out[name] = "0px";
			}
			for (const name of COLORS) out[name] = color(own.getPropertyValue(name));
			for (const name of WORDS) out[name] = own.getPropertyValue(name).replace(/rgba?\([^)]*\)/g, color).replace(/-?\d+\.\d+(e-\d+)?/g, (text) => number(+text));
			// What it takes for "serif" as long as nobody has said a family.
			if (out["font-family"] === '"Times New Roman"') out["font-family"] = "serif";
			if (out["font-style"] === "oblique") out["font-style"] = "italic";
			for (const which of ["before", "after"]) out[which] = view.getComputedStyle(element, "::" + which).content;
			return out;
		}));
	}
	frame.remove();
	return all;
}

const read = (name) => JSON.parse(readFileSync(join(directory, name), "utf8"));
const pages = read("pages.json"), values = read("values.json");
const browser = await launch("chromium", binary, directory, 16);
try {
	writeFileSync(join(directory, "empty.html"), "<!doctype html><title>x</title><body>");
	await browser.open(`file://${directory}/empty.html`, 1000, 800);
	const all = [];
	for (let i = 0; i < pages.length; i += 20) all.push(...await browser.evaluate(`(${styles})(${JSON.stringify(pages.slice(i, i + 20))})`));
	writeFileSync(join(directory, "styles.json"), JSON.stringify(all));
	writeFileSync(join(directory, "taken.json"), JSON.stringify(await browser.evaluate(`${JSON.stringify(values)}.map(([name, value]) => CSS.supports(name, value))`)));
} finally {
	await browser.end();
}
process.exit(0);
