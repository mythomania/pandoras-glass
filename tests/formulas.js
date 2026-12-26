// Says where Chromium has the elements of formulas, for tests/formulas_test.lua:
//
//   bun tests/formulas.js BINARY DIR FONT
//
// DIR/page.html has the formulas, each in a <p>, after an empty <span> that stands on their baseline. DIR/out: a line for each element in a <math>, with tabs between: the number of the formula and of the
// element in it, from 1, x from the left of the <math> and y from the baseline, down, width and height. DIR/picture.png: the page, if there is DIR/wanted.
import fs from "node:fs";
import { launch } from "./driver.js";

const [binary, dir, font] = process.argv.slice(2);
const server = Bun.serve({ hostname: "127.0.0.1", port: 0, async fetch(request) {
	const name = new URL(request.url).pathname.slice(1);
	const file = Bun.file(name === "font" ? font : `${dir}/${name}`);
	return await file.exists() ? new Response(file) : new Response("", { status: 404 });
} });

// Runs in the page.
function measure() {
	const out = [];
	[...document.querySelectorAll("p")].forEach((p, i) => {
		const base = p.querySelector("span").getBoundingClientRect().bottom, math = p.querySelector("math"), left = math.getBoundingClientRect().left;
		[math, ...math.querySelectorAll("*")].forEach((one, k) => {
			const r = one.getBoundingClientRect();
			if (one.getClientRects().length) out.push([i + 1, k + 1, r.x - left, r.y - base, r.width, r.height].join("\t"));
		});
	});
	return out.join("\n");
}

let browser, failed = 0;
try {
	browser = await launch("chromium", binary, dir, 16);
	await browser.open(`http://127.0.0.1:${server.port}/page.html`, 1000, 800);
	if (!await browser.evaluate("document.fonts.load('20px Formulas').then((all) => all.length > 0)")) throw new Error("the font wasn't loaded");
	fs.writeFileSync(`${dir}/out`, await browser.evaluate(`(${measure})()`) + "\n");
	if (fs.existsSync(dir + "/wanted")) {
		await browser.size(1000, await browser.evaluate("document.documentElement.scrollHeight"));
		fs.writeFileSync(`${dir}/picture.png`, Buffer.from(await browser.picture(), "base64"));
	}
	fs.writeFileSync(`${dir}/problems`, browser.problems.join("\n"));
} catch (error) {
	console.error(error.message);
	failed = 1;
}
await browser?.end();
process.exit(failed);
