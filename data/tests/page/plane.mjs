// plane.mjs chromium|firefox <browser> <directory> <width> <height> <bars>: does the steps of <directory>/steps in <directory>/plane.html, or
// plane_rtl.html after "== rtl", and writes to <directory>/said what one sees after each. lua/everything_tests/by_hand/plane_test.lua says what the steps mean and does
// the same in a window. The browser gets a new profile in the directory.
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { serve } from "../../../page/serve.mjs";
import { launch } from "../../../tools/css/driver.js";

const [kind, binary, directory, width, height, bars] = process.argv.slice(2);
// As lua/web/server.lua has it.
const { server, address } = await serve(directory, 0, { "content-security-policy": "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self'; font-src 'self'" });
const browser = await launch(kind, binary, directory, 16, undefined, Number(bars));
const { evaluate } = browser;

// Runs in the page: where all of the plane is in what is seen of it, whose size comes first.
function state() {
	const node = document.querySelector("figure"), around = node.getBoundingClientRect(), all = node.querySelector("span").getBoundingClientRect();
	const at = document.activeElement, round = (n) => n.toFixed(1);
	const x = all.x - around.x - node.clientLeft, y = all.y - around.y - node.clientTop;
	return [`${document.getElementById("last").textContent}, ${chosen()}`, `${node.clientWidth} ${node.clientHeight}`, [x, y, all.width, all.height].map(round).join(" "),
		at === document.body ? "nobody" : at.closest("table") ? "Marks" : at.ariaLabel ?? at.textContent, area()].join(" | ");
}
const inner = async (x, y) => evaluate(`(() => { const node = document.querySelector("figure"), box = node.getBoundingClientRect();
	return [box.x + node.clientLeft + ${x}, box.y + node.clientTop + ${y}]; })()`);
// Until it has stood still for a while.
const settled = () => evaluate(`new Promise((go_on) => {
	let last = "", count = 0;
	const look = () => {
		const node = document.querySelector("figure"), now = [node.scrollLeft, node.scrollTop, node.scrollWidth, document.getElementById("last").textContent].join();
		count = now === last ? count + 1 : 0;
		last = now;
		if (count < 12) requestAnimationFrame(look); else go_on();
	};
	look();
})`);
async function step(line) {
	const [does, ...rest] = line.split(" "), n = rest.map(Number);
	// Chromium keeps a wheel for what it began on, or for nobody, until the pointer has gone elsewhere.
	if (does === "wheel") await browser.move(1, 1);
	switch (does) {
		case "==": {
			await evaluate("sessionStorage.clear()").catch(() => {});
			return browser.open(`${address}plane${rest[0] === "rtl" ? "_rtl" : ""}.html`, Number(width), Number(height));
		}
		case "again":
			await evaluate("(keep(), true)");
			return browser.open(await evaluate("location.href"), Number(width), Number(height));
		case "size": return browser.size(n[0], n[1]);
		case "key": return browser.press(rest[0]);
		case "wheel": return browser.wheel(...await inner(n[0], n[1]), n[3], n[2], rest[4] === "ctrl");
		case "pinch": return browser.pinch(...await inner(n[0], n[1]), n[2], n[3]);
		case "press": {
			const at = await evaluate(`(() => { const node = [...document.querySelectorAll("button")].find((one) => one.textContent === ${JSON.stringify(rest.join(" "))}), box = node.getBoundingClientRect();
				return [box.x + box.width / 2, box.y + box.height / 2]; })()`);
			return browser.click(...at);
		}
		case "row": {
			const at = await evaluate(`(() => { const node = [...document.querySelectorAll("tr")].find((one) => one.textContent === ${JSON.stringify(rest[0])});
				node.scrollIntoView({ block: "nearest", behavior: "instant" });
				const box = node.getBoundingClientRect();
				return [box.x + 5, box.y + box.height / 2]; })()`);
			return browser.click(...at);
		}
		case "click": return browser.click(...await inner(n[0], n[1]));
		case "finger": return browser.tap(...await inner(n[0], n[1]), { to: await inner(n[2], n[3]) });
		case "drag": {
			await browser.hold(...await inner(n[0], n[1]));
			await browser.move(...await inner(n[2], n[3]));
			return browser.release(...await inner(n[2], n[3]));
		}
		default: throw new Error(`nobody knows ${does}`);
	}
}
// Of the styles in the HTML, which that policy forbids, until the script sets them.
const problems = () => browser.problems.splice(0).filter((one) => !/style-src-attr|inline style/.test(one));
const said = [];
try {
	for (const line of readFileSync(join(directory, "steps"), "utf8").split("\n").filter((one) => one)) {
		try {
			await step(line);
			await settled();
			said.push(`${line}\n  ${[await evaluate(`(${state})()`), ...problems()].join(" | ")}`);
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
