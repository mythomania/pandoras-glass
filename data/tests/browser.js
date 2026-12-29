// Says where a headless browser draws what is in pages, for lua/everything_tests/by_hand/page_test.lua:
//
//   bun data/tests/browser.js chromium|firefox BINARY DIR FONT
//
// DIR/jobs: a line for each job, with tabs between: the name of its result, the page (a file in DIR), width and height of the
// window, what the person does (none, hover, press, click or focus), where the pointer is for that (x, y), the last key, or keys, in the id of what gets the
// focus, what else is so (dark, still, no_hover), its name and "painted" if there has to be a picture of it, too, DIR/NAME.png. DIR/NAME.out: a line for each painted box and each line of text, as page_test reads
// them. DIR/NAME.so: what is hovered, pressed and focused in the page. The browser is driver.js's.
import fs from "node:fs";
import { launch } from "../../tools/css/driver.js";

const [kind, binary, dir, font] = process.argv.slice(2);
// How large the person wants text, 16 if they didn't say.
const TEXT = +fs.readFileSync(dir + "/text", "utf8");

const server = Bun.serve({ hostname: "127.0.0.1", port: 0, async fetch(request) {
	const name = new URL(request.url).pathname.slice(1);
	const file = Bun.file(name === "font" ? font : `${dir}/${name}`);
	return await file.exists() ? new Response(file) : new Response("", { status: 404 });
} });

// Runs in the page.
function measure() {
	const out = [], f = (v) => v.toFixed(3);
	const color = (text) => {
		const [r, g, b, a = 1] = text.match(/[\d.]+/g).map(Number);
		return (((Math.round(a * 255) << 24 | r << 16 | g << 8 | b) >>> 0).toString(16)).padStart(8, "0");
	};
	const NONE = "00000000", canvas = color(getComputedStyle(document.body).backgroundColor);
	for (const el of [document.body, ...document.body.querySelectorAll("*")]) {
		// What isn't open has no boxes.
		if (el.closest("thead") || !el.getClientRects().length) continue;
		const s = getComputedStyle(el), r = el.getBoundingClientRect();
		let fill = color(s.backgroundColor);
		const line = parseFloat(s.borderTopWidth) > 0 ? color(s.borderTopColor) : NONE, ring = s.outlineStyle === "solid" ? color(s.outlineColor) : NONE;
		// The header only hides what is scrolled below it.
		if (el.tagName === "HEADER" && fill === canvas) fill = NONE;
		if (r.width > 0 && r.height > 0 && (fill !== NONE || line !== NONE || ring !== NONE)) {
			out.push(["box", el.tagName.toLowerCase() + "." + el.className, f(r.x), f(r.y), f(r.width), f(r.height), fill, line, ring, f(parseFloat(s.borderTopLeftRadius))]);
		}
		if (el.tagName === "IMG") {
			// As large as it fits between its borders and the room inside them.
			const [t, , b, l] = ["Top", "Right", "Bottom", "Left"].map((side) => parseFloat(s[`padding${side}`]) + parseFloat(s[`border${side}Width`]));
			const w = r.width - l - parseFloat(s.paddingRight) - parseFloat(s.borderRightWidth), h = r.height - t - b;
			const by = Math.min(w / el.naturalWidth, h / el.naturalHeight), fills = s.objectFit === "fill", wide = fills ? w : el.naturalWidth * by, high = fills ? h : el.naturalHeight * by;
			if (by > 0) out.push(["picture", "", f(r.x + l + (w - wide) / 2), f(r.y + t + (h - high) / 2), f(wide), f(high)]);
		}
		// Where a browser writes what is chosen, it doesn't say.
		if (el.closest("select")) continue;
		for (const n of el.childNodes) {
			if (n.nodeType !== 3 || !n.data.trim()) continue;
			// Lines, from where each letter is.
			const range = document.createRange(), lines = [];
			// Marks of direction have no width and no place of their own.
			let marks = "";
			for (let i = 0; i < n.length; i++) {
				if (/\s/.test(n.data[i])) { if (lines.length) lines.at(-1).text += n.data[i]; continue; }
				range.setStart(n, i);
				range.setEnd(n, i + 1);
				const b = range.getBoundingClientRect();
				if (!b.width) { marks += n.data[i]; continue; }
				let on = lines.at(-1);
				if (!on || Math.abs(b.top - on.y) > 3) lines.push(on = { text: "", x: Infinity, right: -Infinity, y: b.top, h: b.height });
				on.text += marks + n.data[i];
				marks = "";
				on.x = Math.min(on.x, b.left);
				on.right = Math.max(on.right, b.right);
			}
			for (const l of lines) out.push(["text", l.text.trim(), f(l.x), f(l.y + l.h / 2), f(l.right - l.x), f(parseFloat(s.fontSize)), color(s.color)]);
		}
	}
	return out.map((one) => one.join("\t")).join("\n");
}
const MEASURE = `(${measure})()`;
// What is turned has its lines and boxes askew, so what is painted is measured without that.
const STRAIGHT = `(() => {
	const style = document.head.appendChild(document.createElement("style"));
	style.textContent = "* { rotate: none !important; scale: none !important; }";
	const said = ${MEASURE};
	style.remove();
	return said;
})()`;
// For people who wonder why something looks as it does.
const SO = `[...["hover", "active", "focus", "focus-visible"].map((so) => so + ": " + ([...document.querySelectorAll(":" + so)]
	.map((el) => el.tagName.toLowerCase() + (el.id && "#" + el.id)).join(" ") || "nothing")), document.visibilityState, document.hasFocus() ? "with the focus" : "without the focus"].join(", ")`;
// What is hovered can take a frame to be so.
const PAINTED = "new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(() => done(true))))";
const READY = `document.fonts.load("16px same").then(() => document.fonts.ready).then(() => document.fonts.check("16px same"))`;
// The id of a check is that of its label, and so on. A page would be scrolled sideways to what sticks out because it's turned.
const focus = (id) => `(() => {
	const key = ${JSON.stringify(id)}, at = document.getElementById(key) ?? [...document.querySelectorAll("[id]")].find((el) => el.id.endsWith("/" + key) || el.id.endsWith(":" + key));
	(at.matches("label, fieldset, details") ? at.querySelector(":scope > summary") ?? at.querySelector("input:checked") ?? at.querySelector("input") : at).focus({ focusVisible: true, preventScroll: true });
})()`;

let failed = 0, browser;
try {
	browser = await launch(kind, binary, dir, TEXT);
	let open, touched = false, before = "";
	for (const job of fs.readFileSync(dir + "/jobs", "utf8").trim().split("\n")) {
		const [name, file, w, h, action, x, y, id, words = "", , more] = job.split("\t");
		if (words !== before) await browser.so(words.split(" ").filter(Boolean));
		await browser.size(+w, +h);
		// Where nothing is but what fills the page: page_test only takes pages of which all else ends above it. It can't be where a thing may be, as Firefox can send
		// where the pointer was to a page that is opened later.
		const away = () => browser.move(w - 1, h - 1);
		if (file !== open || touched || words !== before) {
			// Where the pointer still is from the last job would count, too.
			await away();
			await browser.open(`http://127.0.0.1:${server.port}/${file}`);
			if (!await browser.evaluate(READY)) throw new Error("the font wasn't loaded");
		}
		[open, before, touched] = [file, words, action !== "none"];
		if (action === "focus") await browser.evaluate(focus(id));
		else if (action !== "none") await (action === "press" || action === "click" ? browser.hold : browser.move)(+x, +y);
		if (action === "click") {
			await browser.release(+x, +y);
			// A window knows of nothing hovered that is behind what is open.
			await away();
		}
		// Firefox then shows late, or not at all, what an action changes.
		if (await browser.evaluate("document.visibilityState") !== "visible") throw new Error("something is in front of the page, so it's hidden");
		if (action !== "none" || more === "painted") await browser.evaluate(PAINTED);
		fs.writeFileSync(`${dir}/${name}.so`, await browser.evaluate(SO));
		if (more === "painted") fs.writeFileSync(`${dir}/${name}.png`, Buffer.from(await browser.picture(), "base64"));
		fs.writeFileSync(`${dir}/${name}.out`, await browser.evaluate(more === "painted" ? STRAIGHT : MEASURE) + "\n");
		if (more === "said") {
			const asked = fs.readFileSync(`${dir}/${name}.ask`, "utf8").split("\n");
			fs.writeFileSync(`${dir}/${name}.said`, (await browser.said(asked)).join("\n"));
		}
		if (action === "press") await browser.release(+x, +y);
	}
} catch (error) {
	console.error(error.message);
	failed = 1;
}
await browser?.end();
process.exit(failed);
