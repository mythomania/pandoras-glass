// controls.mjs chromium|firefox <browser> <directory>: uses <directory>/controls.html with real events, as tests/controls_test.lua does the
// window. Says what is wrong then, one thing on each line. The browser gets a new profile in the directory.
import { join } from "node:path";
import { serve } from "../../page/serve.mjs";
import { launch } from "../driver.js";

const [kind, binary, directory] = process.argv.slice(2);
const { server, address } = await serve(directory);
const wrong = [];
const browser = await launch(kind, binary, directory);
const { press, type, evaluate } = browser;

// What an element is called: its label, or what is written on it.
const named = (name) => `[...document.querySelectorAll("button, select, input, textarea, label, #place")].find((node) => node.checkVisibility()
	&& (node.ariaLabel ?? node.textContent) === ${JSON.stringify(name)})`;
async function middle(name) {
	const at = await evaluate(`(() => {
		const box = ${named(name)}?.getBoundingClientRect();
		return box ? [box.x + box.width / 2, box.y + box.height / 2] : null;
	})()`);
	if (!at) throw new Error(`there is no ${name}`);
	return at;
}
const settled = () => evaluate("new Promise((go_on) => requestAnimationFrame(() => requestAnimationFrame(go_on)))");
const wait = (ms) => evaluate(`new Promise((go_on) => setTimeout(go_on, ${ms}))`);
const click = async (name, how) => browser.click(...await middle(name), how);
const point = async (name) => browser.move(...await middle(name));
/** What has the focus, which menus are open, and what was done last. */
const STATE = `(() => {
	const at = document.activeElement;
	const open = [...document.querySelectorAll("menu:popover-open")].map((menu) => menu.ariaLabel);
	return [at === document.body ? "nobody" : at.ariaLabel ?? at.textContent, open.join(" > "), document.getElementById("last").textContent].join(" | ");
})()`;
async function so(what, focus, menus, last) {
	await settled();
	const is = await evaluate(STATE), wanted = [focus, menus, last].join(" | ");
	if (is !== wanted) wrong.push(`${what}: ${is}\n  instead of ${wanted}`);
	for (const problem of browser.problems.splice(0)) wrong.push(`${what}: ${problem}`);
}
async function begin(what, act) {
	await browser.open(`${address}controls.html`, 1000, 700);
	try {
		await browser.move(1, 690);
		await act();
	} catch (error) {
		wrong.push(`${what}: ${String(error).split("\n")[0]}`);
	}
}
async function keys(...all) {
	for (const key of all) await press(key);
}

try {
	await begin("a menu by keys", async () => {
		await keys("tab", "enter"); await so("enter opens it", "New", "File", "Nothing yet");
		await keys("up"); await so("round the end", "Print", "File", "Nothing yet");
		await keys("enter"); await so("one that is off", "Print", "File", "Nothing yet");
		await keys("home", "escape"); await so("escape", "File", "", "Nothing yet");
		await keys("enter", "enter"); await so("chosen", "File", "", "New");
	});
	await begin("a submenu by keys", async () => {
		await keys("tab", "enter", "down", "right"); await so("into it", "As text", "File > Share", "Nothing yet");
		await keys("left"); await so("out of it", "Share", "File", "Nothing yet");
		await keys("enter"); await so("enter opens it", "As text", "File > Share", "Nothing yet");
		await keys("escape"); await so("one menu for each escape", "Share", "File", "Nothing yet");
		await keys("right", "down", "enter"); await so("chosen", "File", "", "As picture");
		await keys("enter", "w"); await so("letters", "Wrap", "File", "As picture");
		await wait(1100);
		await keys("space"); await so("space leaves it open", "Wrap", "File", "Wrap is off");
		await keys("tab"); await so("tab leaves it", "Size", "", "Wrap is off");
	});
	await begin("a menu by pointer", async () => {
		await click("File"); await so("opened", "New", "File", "Nothing yet");
		await click("Share"); await so("a click opens it at once", "Share", "File > Share", "Nothing yet");
		await click("Share"); await so("and doesn't close it", "Share", "File > Share", "Nothing yet");
		await click("By mail"); await so("chosen", "File", "", "By mail");
		await click("File");
		await browser.click(...await evaluate("(({ x, y }) => [x + 6, y + 6])(document.getElementById('actions/wrap').getBoundingClientRect())"));
		await so("a press beside it only closes it", "File", "", "By mail");
	});
	await begin("resting", async () => {
		await click("File"); await point("Share"); await so("not yet", "Share", "File", "Nothing yet");
		await wait(400); await so("rested", "Share", "File > Share", "Nothing yet");
		await keys("escape"); await so("escape closes only it", "Share", "File", "Nothing yet");
		const [x, y] = await middle("Share");
		await browser.move(x + 2, y); await wait(400); await so("it stays closed", "Share", "File", "Nothing yet");
		await point("New"); await browser.move(x, y); await browser.move(1, 690); await wait(400); await so("left before", "Share", "File", "Nothing yet");
		await click("Share"); await point("By mail"); await so("in it", "By mail", "File > Share", "Nothing yet");
		await point("Share"); await so("back", "Share", "File > Share", "Nothing yet");
		await point("New"); await wait(400); await so("resting on another", "New", "File", "Nothing yet");
	});
	await begin("a finger", async () => {
		await browser.tap(...await middle("File")); await so("opened", "New", "File", "Nothing yet");
		await browser.tap(...await middle("Share")); await so("opened", "Share", "File > Share", "Nothing yet");
		await browser.tap(...await middle("Share")); await so("closed", "Share", "File", "Nothing yet");
	});
	await begin("a screen reader", async () => {
		const read = (name) => evaluate(`void ${named(name)}.click()`);
		await read("File"); await so("opened", "New", "File", "Nothing yet");
		await read("Share"); await so("brought into it", "As text", "File > Share", "Nothing yet");
		await read("Share"); await so("closed", "Share", "File", "Nothing yet");
	});
	await begin("a context menu", async () => {
		const [x, y] = await evaluate("(({ x, y }) => [x + 50, y + 10])(document.getElementById('place').getBoundingClientRect())");
		await browser.click(x, y, { button: "right" }); await so("opened", "Look at it", "A place", "Nothing yet");
		const at = await evaluate("(({ x, y }) => [x, y])(document.querySelector('menu:popover-open').getBoundingClientRect())");
		if (Math.abs(at[0] - x) > 1 || Math.abs(at[1] - y) > 1) wrong.push(`the menu is at ${at}, not at ${x}, ${y}`);
		await click("Leave it"); await settled();
		if (!(await evaluate(STATE)).endsWith("|  | Leave it")) wrong.push(`chosen: ${await evaluate(STATE)}`);
	});
	const AT = "(({ x, y }) => [x + 50, y + 10])(document.getElementById('place').getBoundingClientRect())", after = () => wait(150);
	// How a phone's browser asks for the menu while the finger is down.
	const ask = ([x, y]) => evaluate(`document.elementFromPoint(${x}, ${y}).dispatchEvent(new PointerEvent("contextmenu", { bubbles: true, cancelable: true,
		clientX: ${x}, clientY: ${y}, pointerType: "touch" }))`);
	await begin("a long press where the browser sends a contextmenu", async () => {
		const at = await evaluate(AT);
		await browser.tap(...at, { ms: 700 }); await after(); 
		if (!(await evaluate(STATE)).includes("|  | Nothing yet")) wrong.push("a menu that the browser didn't ask for");
		await browser.tap(...at, { ms: 300, during: () => ask(at) }); await after(); await so("asked by it", "Look at it", "A place", "Nothing yet");
		await browser.tap(...await middle("Leave it")); await after();
		if (!(await evaluate(STATE)).endsWith("|  | Leave it")) wrong.push(`chosen with a finger: ${await evaluate(STATE)}`);
	});
	await begin("a long press where it sends none", async () => {
		const at = await evaluate(AT), [x, y] = at;
		await evaluate("(CSS.supports = () => true, true)");
		await browser.tap(x, y, { ms: 250 }); await after(); await so("a short one", "A place", "", "Nothing yet");
		await browser.tap(x, y, { ms: 700, to: [x + 14, y] }); await after(); await so("one that moved", "A place", "", "Nothing yet");
		await browser.tap(x, y, { ms: 700, to: [x + 6, y] }); await after(); await so("held", "Look at it", "A place", "Nothing yet");
		await keys("escape"); await so("closed", "A place", "", "Nothing yet");
		// Both, should it send one some day.
		await browser.tap(x, y, { ms: 700, during: () => ask([x + 5, y]) }); await after(); await so("only once", "Look at it", "A place", "Nothing yet");
		const is = await evaluate("document.querySelector('menu:popover-open').getBoundingClientRect().x");
		if (Math.abs(is - x) > 1) wrong.push(`the second one has moved the menu to ${is}`);
		await browser.tap(600, 600); await after();
		if (!(await evaluate(STATE)).includes("|  | Nothing yet")) wrong.push(`beside: ${await evaluate(STATE)}`);
		await browser.tap(x, y, { ms: 700 }); await after(); await browser.tap(...await middle("Leave it")); await after();
		if (!(await evaluate(STATE)).endsWith("|  | Leave it")) wrong.push(`chosen: ${await evaluate(STATE)}`);
	});
	await begin("a menu at the edge", async () => {
		const [x, y] = await evaluate("(({ right, y }) => [right - 5, y + 10])(document.getElementById('place').getBoundingClientRect())");
		const SIZE = "(({ x, y, right, width, height }) => [x, y, right, width, height])(document.querySelector('menu:popover-open').getBoundingClientRect())";
		await browser.click(...await evaluate(AT), { button: "right" }); await settled();
		const [, , , width, height] = await evaluate(SIZE);
		await keys("escape"); await browser.click(x, y, { button: "right" }); await settled();
		const [, top, right, w, h] = await evaluate(SIZE);
		if (Math.abs(w - width) > .1 || Math.abs(h - height) > .1) wrong.push(`the menu is ${w} x ${h} there, not ${width} x ${height}`);
		if (right > 1000.1 || Math.abs(top - y) > 1) wrong.push(`the menu ends at ${right} and begins at ${top}`);
		// Nor does a submenu, where there is room on neither side of the menu.
		const SUB = "(({ x, right, width, height }) => [x, right, width, height])([...document.querySelectorAll('menu:popover-open')][1].getBoundingClientRect())";
		await keys("escape"); await click("File"); await click("Share"); await settled();
		const wide = await evaluate(SUB);
		await browser.open(`${address}controls.html`, 200, 700); await click("File"); await click("Share"); await settled();
		const narrow = await evaluate(SUB);
		if (Math.abs(wide[2] - narrow[2]) > .1 || Math.abs(wide[3] - narrow[3]) > .1 || narrow[0] < 0 || narrow[1] > 200.1) wrong.push(`the submenu is at ${narrow}, and with room at ${wide}`);
	});
	await begin("a checkbox and a select", async () => {
		await click("Wrap"); await settled();
		await evaluate("document.getElementById('actions/size').focus()");
		await keys("l"); await settled();
		const is = await evaluate("[document.getElementById('actions/wrap').querySelector('input').checked, document.getElementById('actions/size').value, document.getElementById('last').textContent].join(' ')");
		if (is !== "false Large Size is Large") wrong.push(`a checkbox and a select: ${is}`);
	});
	// Of things that aren't a list, where the page can't be scrolled, and where it can.
	for (const count of [3, 60]) await begin(`the top grows over ${count} buttons`, async () => {
		const wants = [];
		const same = async (what, wanted) => {
			const is = await evaluate("[third.getBoundingClientRect().top - start, header.getBoundingClientRect().top]");
			if (Math.abs(is[0] - wanted) > 1 || is[1] !== 0) wants.push(`${what}: ${is}, not ${wanted}`);
		};
		await evaluate(`(async () => {
			const { hold_still } = await import("/still.js");
			globalThis.header = document.querySelector("header");
			document.querySelector("main").replaceChildren(...Array.from({ length: ${count} }, (_, i) => Object.assign(document.createElement("button"), { textContent: "Button " + i })));
			document.body.style.cssText = "display: block; height: auto";
			globalThis.third = document.querySelectorAll("main button")[2];
			globalThis.start = third.getBoundingClientRect().top;
			globalThis.grow = (by) => {
				const let_go = hold_still(false);
				if (by) header.append(Object.assign(document.createElement("p"), { id: "more", style: "margin: 0; height: " + by + "px" }));
				else document.getElementById("more").remove();
				let_go();
			};
		})()`);
		await evaluate("grow(38)"); await same("it grows", 0);
		await evaluate("grow(0)"); await same("and is as before", 0);
		// The top has 12 px between its parts.
		await evaluate("(grow(38), scrollTo(0, 0))"); await wait(200); await same("scrolled up", 50);
		await evaluate("grow(0)"); await same("with room above", 50);
		if (count > 3) {
			await evaluate("scrollBy(0, 80)"); await wait(200); await same("scrolled past that room", -30);
			await evaluate("scrollTo(0, 0)"); await wait(200); await same("it is gone", 0);
		}
		wrong.push(...wants);
	});
	await begin("a dialog", async () => {
		await click("Rename…"); await so("its first control", "Name", "", "Rename…");
		await keys("tab"); await so("tab", "Cancel", "", "Rename…");
		await keys("escape"); await so("escape", "Rename…", "", "Closed the dialog");
		await keys("enter", "end"); await type("d"); await click("Rename"); await so("done", "Rename…", "", "It is called “Untitledd”");
		await keys("shift+tab", "shift+tab", "shift+tab", "shift+tab", "enter", "r", "enter"); await so("from the menu", "Name", "", "Rename…");
	});
} finally {
	await browser.end();
	server.close();
	server.closeAllConnections();
}
console.log(wrong.join("\n"));
