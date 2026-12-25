// command.mjs chromium|firefox <browser> <directory>: starts the songs with examples/run.lua as a person does, opens the link that it
// prints, searches, renames and reloads, and stops it with Ctrl+C. Says what is wrong then, one thing on each line. The browser
// gets a new profile in the directory, and the program keeps there what was done: without that it would be with what the person who
// runs the tests has.
import { spawn } from "node:child_process";
import { once } from "node:events";
import { join, resolve } from "node:path";
import { launch, PATIENCE } from "../driver.js";

const [kind, binary, directory] = process.argv.slice(2);
const root = resolve(import.meta.dirname, "../..");
const wrong = [];
// In a group of its own, as Ctrl+C reaches all that the terminal runs.
const program = spawn(join(root, "bin/luajit"), [join(root, "examples/run.lua"), "songs", "browser", `state=${join(directory, "state")}`], { detached: true, stdio: ["ignore", "pipe", "pipe"] });
const ended = once(program, "exit");
let printed = "", errors = "";
program.stderr.on("data", (data) => { errors += data; });
const link = await new Promise((go_on, fail) => {
	program.stdout.on("data", (data) => {
		printed += data;
		const found = /http:\/\/\S+(?=\s)/.exec(printed);
		if (found) go_on(found[0]);
	});
	program.on("exit", () => fail(new Error(`it ended without a link: ${errors}`)));
});
const browser = await launch(kind, binary, directory);
const { press, type, evaluate } = browser;

/** Until the expression is true in the page; also while it loads another one. */
async function until(what, expression) {
	const end = performance.now() + PATIENCE;
	while (!await evaluate(`!!(${expression})`).catch(() => false)) {
		if (performance.now() > end) throw new Error(`it never happens: ${what}`);
		await new Promise((go_on) => setTimeout(go_on, 50));
	}
}
const FIRST = 'document.querySelector("#main\\\\:list tr[id]")';
/** What a person sees of the program. */
const STATE = `[document.querySelector("h1").textContent, document.getElementById("search").value, ${FIRST}?.cells[0].textContent].join(" | ")`;
async function find_winter() {
	await until("the program runs", `document.readyState === "complete" && globalThis.view && ${FIRST}`);
	const all = await evaluate(STATE);
	await evaluate('document.getElementById("search").focus()');
	await type("winter");
	await until("the search finds some", `${FIRST}?.textContent.includes("Winter") && ${JSON.stringify(all)} !== ${STATE}`);
	return evaluate(STATE);
}

try {
	await browser.open(link, 1040, 700);
	// The first start brings the songs in bit by bit.
	for (const end = performance.now() + 150_000; performance.now() < end && await evaluate('document.getElementById("count")?.textContent').catch(() => "") !== "100000 songs";) await new Promise((go_on) => setTimeout(go_on, 200));
	const found = await find_winter();
	const [x, y] = await evaluate(`(() => { const box = ${FIRST}.getBoundingClientRect(); return [box.x + 40, box.y + 8]; })()`);
	await browser.click(x, y);
	await press("f2");
	await until("the title can be written", 'document.activeElement.id.endsWith("/rename")');
	await press("ctrl+a");
	await type("Winter by hand");
	await press("enter");
	await until("the new title is there", '[...document.querySelectorAll("#main\\\\:list tr[id]")].some((line) => line.cells[0].textContent === "Winter by hand")');
	await evaluate("void setTimeout(() => location.reload())");
	await new Promise((go_on) => setTimeout(go_on, 500));
	await until("it's as it was", `document.readyState === "complete" && globalThis.view && ${JSON.stringify(found)}.split(" | ").slice(0, 2).join() === ${STATE}.split(" | ").slice(0, 2).join()
		&& [...document.querySelectorAll("#main\\\\:list tr[id]")].some((line) => line.cells[0].textContent === "Winter by hand")`);
} catch (error) {
	wrong.push(String(error).split("\n")[0]);
} finally {
	wrong.push(...browser.problems);
	await browser.end();
	// What it says when it's interrupted isn't meant here.
	if (errors) wrong.push(errors);
	process.kill(-program.pid, "SIGINT");
	const late = setTimeout(() => {
		wrong.push("Ctrl+C doesn't end it");
		process.kill(-program.pid, "SIGKILL");
	}, 5000);
	await ended;
	clearTimeout(late);
}
// The path in an address is half of what lets somebody in.
if (wrong.length > 0) console.log(wrong.join("\n").replace(/\/[0-9a-f]{32}\b/g, "/..."));
