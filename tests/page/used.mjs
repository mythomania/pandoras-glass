// used.mjs chromium|firefox <browser> <directory> <number of songs>: does the steps of <directory>/steps in <directory>/list.html, and
// writes to <directory>/said what one sees after each. tests/used_test.lua says what the steps mean and does the same in a
// window. The browser gets a new profile in the directory.
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { serve } from "../../page/serve.mjs";
import { launch } from "../driver.js";

const [kind, binary, directory, count, width, height] = process.argv.slice(2);
const { server, address } = await serve(directory);

// Runs in the page. What there is only as data is asked of the program (view); that the elements say the same is looked at.
function state() {
	const { source, choice, renames, list } = globalThis.view;
	const all = [], ids = [];
	for (let i = 1; i <= source.count(); i++) {
		const id = source.key_at(i);
		ids.push(id);
		if (choice.has(id) && all.length < 4) all.push(source.name(id));
	}
	const { active } = list.grid();
	const wrong = [];
	const table = document.getElementById("main:list");
	const lines = [...table.querySelectorAll("tr[id]")].map((line) => Object.assign(line, { key: line.id.slice("main:list/".length) }));
	for (const line of lines) {
		if ((line.ariaSelected === "true") !== choice.has(line.key)) wrong.push(`${line.key} looks ${line.ariaSelected === "true" ? "" : "not "}chosen`);
		if (!ids.includes(line.key)) wrong.push(`${line.key} is still there`);
		if ((line.tabIndex === 0) !== (line.key === active)) wrong.push(`${line.key} has tabindex ${line.tabIndex}`);
		const name = [...line.cells].slice(0, 2).map((cell) => cell.textContent).join(", ");
		if (!line.querySelector("input") && name !== source.name(line.key)) wrong.push(`${line.key} says ${name}`);
	}
	const shown = lines.map((line) => line.key);
	const from = ids.indexOf(shown[0]);
	if (shown.some((id, i) => i > 0 && ids.indexOf(id) <= ids.indexOf(shown[i - 1])) || (shown.length && from < 0)) wrong.push("the order is wrong");
	const button = (id) => {
		const node = document.getElementById(`actions/${id}`);
		return node.textContent + (node.disabled || node.ariaDisabled === "true" ? " (off)" : "");
	};
	const node = active && document.getElementById(`main:list/${active}`);
	const box = node?.getBoundingClientRect();
	const top = document.querySelector("header").getBoundingClientRect().bottom;
	const is_seen = box && box.top + box.height / 2 > top && box.top + box.height / 2 < innerHeight;
	const first = lines.find((line) => {
		const box = line.getBoundingClientRect();
		return box.top > top - box.height / 2;
	});
	const at = document.activeElement;
	const focus = at === document.body ? "none" : at.closest("menu") ? `menu item ${at.textContent}` : at.id.endsWith("/rename") ? "title"
		: at.closest("table") ? "list" : at.id.replace("actions/", "");
	const field = table.querySelector("input"), menu = document.querySelector("menu:popover-open");
	const editor = field && globalThis.view.title(field.closest("tr").key).on;
	if (field && editor.text !== field.value) wrong.push(`the field says ${field.value}, and the program ${editor.text}`);
	return [`${source.count()} songs`, button("undo"), button("redo"), `form ${globalThis.view.form()}`, `search '${document.getElementById("search").value}'`,
		`${choice.count} chosen: ${all.join("; ")}`, `active ${active ? source.name(active) : "none"}${is_seen ? " in sight" : ""}`, `focus ${focus}`,
		`top ${first ? ids.indexOf(first.key) + 1 : "none"}`,
		`title ${field ? `'${field.value}'` : "none"}`, `menu ${menu ? [...menu.querySelectorAll("button")].map((one) => one.textContent).join(" ") : "none"}`,
		...(document.querySelector("h1").textContent === `${source.count()} songs` ? [] : ["the heading is wrong"]), ...wrong.slice(0, 5)].join(" | ");
}
const PRESSED = 40;

const browser = await launch(kind, binary, directory);
const said = [];
/** A long press, in the page as in Safari on an iPhone. */
async function hold(x, y) {
	await browser.evaluate("(CSS.supports = () => true, true)");
	await browser.tap(x, y, { ms: 700 });
	// What still follows from the press.
	return browser.evaluate("new Promise((go_on) => setTimeout(go_on, 150))");
}
async function settled() {
	// Firefox can show another place for a moment, which page/seen.js sees to.
	await browser.evaluate(`new Promise((go_on) => {
		const end = performance.now() + 1000;
		const look = () => { if (visualViewport.offsetTop >= 1 && performance.now() < end) requestAnimationFrame(look); else go_on(); };
		requestAnimationFrame(() => requestAnimationFrame(look));
	})`);
}
/** Where to press: beside the left edge of a line, or in the middle of anything else. */
async function place(expression, is_line) {
	const at = await browser.evaluate(`(() => {
		const node = ${expression};
		if (!node) return null;
		const box = node.getBoundingClientRect(), x = box.x + ${is_line ? PRESSED : "box.width / 2"}, y = box.y + ${is_line ? 8 : "box.height / 2"};
		return node.contains(document.elementFromPoint(x, y)) ? [x, y] : null;
	})()`);
	if (!at) throw new Error("it isn't there, or behind something");
	return at;
}
async function step(line) {
	const [, does, what = ""] = /^(\S+) ?(.*)$/.exec(line);
	const n = /^\d+/.exec(what)?.[0];
	if (does === "type") return browser.type(what);
	if (does === "key") return browser.press(what);
	if (does === "wheel") {
		await browser.wheel(300, 300, +what);
		// Until it has stood still for a while.
		return browser.evaluate(`new Promise((go_on) => {
			let at = scrollY, count = 0;
			const look = () => { count = scrollY === at ? count + 1 : 0; at = scrollY; if (count < 12) requestAnimationFrame(look); else go_on(); };
			look();
		})`);
	}
	if (does === "says") {
		const moved = await browser.evaluate(`(async () => {
			const places = () => new Map([...document.querySelectorAll("tbody tr")].map((line) => [line.id, line.getBoundingClientRect().top]));
			const before = places();
			view.wrong = ${what ? `{ why: ${JSON.stringify(what)}, offline: false }` : "undefined"};
			view.changes.wrote("problem");
			await new Promise((go_on) => requestAnimationFrame(() => requestAnimationFrame(go_on)));
			for (const [id, y] of places()) {
				if (before.has(id) && y > -500 && y < 1000 && Math.abs(y - before.get(id)) > 1.5) return id + " moves by " + (y - before.get(id));
			}
			return "";
		})()`);
		if (moved) throw new Error(moved);
		return;
	}
	if (does === "wait") return browser.evaluate("new Promise((go_on) => setTimeout(go_on, 1200))");
	const how = { ctrl: what.includes("ctrl"), shift: what.includes("shift"), button: does === "menu" ? "right" : "left", count: does === "double" ? 2 : 1 };
	if (what === "beside") return browser.click(600, 470);
	const [x, y] = await place(n ? `document.getElementById("main:list/" + view.source.key_at(${n}))`
		: what.startsWith("item ") ? `[...document.querySelectorAll("menu:popover-open button")].find((one) => one.textContent === ${JSON.stringify(what.slice(5))})`
		: `document.getElementById(${JSON.stringify(what === "search" ? what : `actions/${what}`)})`, n !== undefined);
	if (does === "hold") return hold(x, y);
	return browser.click(x, y, how);
}
try {
	for (const line of readFileSync(join(directory, "steps"), "utf8").split("\n").filter((one) => one)) {
		try {
			if (line.startsWith("== ")) {
				await browser.open(`${address}list.html?count=${count}`, Number(width), Number(height));
			} else await step(line);
			await settled();
			said.push(`${line}\n  ${[await browser.evaluate(`(${state})()`), ...browser.problems.splice(0)].join(" | ")}`);
		} catch (error) {
			said.push(`${line}\n  ${String(error).split("\n")[0]}`);
		}
	}
} finally {
	writeFileSync(join(directory, "said"), said.join("\n"));
	await browser.end();
	server.close();
	server.closeAllConnections();
}
