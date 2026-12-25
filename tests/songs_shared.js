// Two browsers that show the songs of one program, used as a person would use them, for tests/songs_shared_test.lua, which runs the
// program and its window meanwhile:
//
//   bun tests/songs_shared.js chromium|firefox BINARY DIR
//
// DIR/link and DIR/link2: links; it waits for them. It writes a number and what the program has to do into DIR/ask, and goes on
// when that number and what the program says are in DIR/did. DIR/out: what was not as it should be, a line for each; it comes last.
import fs from "node:fs";
import { launch, PATIENCE } from "./driver.js";

const [kind, binary, dir] = process.argv.slice(2);
const wrong = [], browsers = [];
let asked = 0;
async function program(does) {
	fs.writeFileSync(`${dir}/ask.new`, `${++asked} ${does}`);
	fs.renameSync(`${dir}/ask.new`, `${dir}/ask`);
	for (;; await Bun.sleep(10)) {
		const did = fs.existsSync(`${dir}/did`) ? fs.readFileSync(`${dir}/did`, "utf8") : "", said = did.slice(did.indexOf(" ") + 1);
		if (!did.startsWith(`${asked} `)) continue;
		if (said.startsWith("failed: ")) throw new Error(`${does} ${said}`);
		return said;
	}
}
const is = (got, want, what) => { if (JSON.stringify(got) !== JSON.stringify(want)) wrong.push(`${what}: ${JSON.stringify(got)} instead of ${JSON.stringify(want)}`); };
/** Waits until the expression has that value. */
async function sees(browser, expression, want, what, most = PATIENCE) {
	let got;
	for (const end = Date.now() + most; Date.now() < end; await Bun.sleep(20)) {
		got = await browser.evaluate(expression).catch((error) => String(error));
		if (want instanceof RegExp ? want.test(got) : JSON.stringify(got) === JSON.stringify(want)) return;
	}
	throw new Error(`${what}: ${JSON.stringify(got)} instead of ${want}`);
}
/** Everything in one change takes that long (ms) when the computer is busy. */
const ALL = 300_000;
const COUNT = 'document.getElementById("count")?.textContent', STATUS = 'document.getElementById("actions/status")?.textContent';
const ALERTS = '[...document.querySelectorAll("[role=alert]")].map((one) => (one.closest("tr") ? "row: " : "top: ") + one.textContent).join()';
const row = (id) => `document.getElementById("main:list/${id}")`;
const title = (id) => `${row(id)}?.cells[0].textContent`;
const chosen = '[...document.querySelectorAll("tr[aria-selected=true]")].map((one) => one.cells[0].textContent)';
// Rows that are on the screen, the first and the last.
const seen = '(() => { const top = document.querySelector("header").getBoundingClientRect().bottom; const all = [...document.querySelectorAll("tbody tr")].filter((one) => { const box = one.getBoundingClientRect(); return box.top >= top - 1 && box.bottom <= innerHeight + 1; }); return [all[0]?.id, all.at(-1)?.id]; })()';
async function click(browser, expression, how) {
	// As somebody else may have moved it out of sight.
	await browser.evaluate(`(() => { const one = ${expression}; if (one.closest("tbody")) one.scrollIntoView({ block: "center" }); })()`);
	// Rows that come into sight can move it for some frames.
	const { x, y } = await browser.evaluate(`new Promise((good) => { let last; (function look() { const { left, top, height } = ${expression}.getBoundingClientRect(); if (top === last) good({ x: left + 20, y: top + height / 2 }); else { last = top; requestAnimationFrame(look); } })(); })`);
	await browser.click(x, y, how);
}
/** A page waits up to 37.5 s before it tries again (page/line.js). */
const connected = (browser, what) => sees(browser, STATUS, "", what);
const press = (id) => `document.getElementById("${id}")`;
/** The id of the n-th row that is there. */
const at = (n) => `document.querySelectorAll("tbody tr")[${n - 1}]?.id.replace("main:list/", "")`;
try {
	while (!fs.existsSync(`${dir}/link2`)) await Bun.sleep(20);
	for (const name of ["link", "link2"]) {
		fs.mkdirSync(`${dir}/${name}.profile`);
		const browser = await launch(kind, binary, `${dir}/${name}.profile`);
		browsers.push(browser);
		await browser.open(fs.readFileSync(`${dir}/${name}`, "utf8"), 800, 600);
	}
	const [one, two] = browsers;
	for (const browser of browsers) await sees(browser, `typeof view === "object" && ${COUNT}`, "100000 songs", "at the start");
	is(await one.evaluate("view.seen_count <= 1000"), true, "only some songs came");
	const first = await one.evaluate(at(1)), second = await one.evaluate(at(2)), third = await one.evaluate(at(3));

	// Renaming in one is seen by all.
	await click(one, row(first));
	await one.press("f2");
	await one.type("Aaa");
	await one.press("enter");
	await sees(one, title(first), "Aaa", "renamed in the first one");
	await sees(two, title(first), "Aaa", "seen by the second one");
	is(await program(`says ${first}`), "100000 songs, Aaa, seen", "in the window");
	is(await one.evaluate("document.activeElement.closest('table')?.id"), "main:list", "the list has the focus again");

	// Deleting in the other one, and each takes back its own.
	await click(two, row(second));
	await two.press("delete");
	await sees(one, COUNT, "99999 songs", "deleted in the second one");
	is(await program(`says ${second}`), "99999 songs, gone, not seen", "in the window");
	await one.press("ctrl+z");
	await sees(one, STATUS, /^Taken back: rename .* to “Aaa”$/, "what was taken back");
	await sees(two, `${title(first)} !== "Aaa"`, true, "taken back, seen by the second one");
	is(await one.evaluate(COUNT), "99999 songs", "what the other one did stays");
	await click(two, press("actions/undo"));
	await sees(one, COUNT, "100000 songs", "the second one takes its own back");
	await sees(two, COUNT, "100000 songs", "and sees it itself");
	await sees(two, chosen, [await two.evaluate(title(second))], "what came back is chosen");
	is(await program("steps"), "nothing, nothing, nothing", "nobody has anything more to take back");

	// The window.
	await program(`row ${third}`);
	await program("key f2");
	await program("type Aab");
	await program("key enter");
	await sees(one, title(third), "Aab", "renamed in the window");
	await sees(two, title(third), "Aab", "and seen by the second one");
	is(await one.evaluate(`${press("actions/undo")}.disabled`), true, "the first one has nothing of its own to take back");

	// Both change the same.
	await click(one, row(first));
	await one.press("f2"); await one.type("Aac"); await one.press("enter");
	await sees(two, title(first), "Aac", "renamed by the first one");
	await click(two, row(first));
	await two.press("f2"); await two.type("Aad"); await two.press("enter");
	await sees(one, title(first), "Aad", "then by the second one");
	await one.press("ctrl+z");
	await sees(one, ALERTS, /^top: This has been changed since: rename .* to “Aac”$/, "it isn't taken back");
	is(await one.evaluate(title(first)), "Aad", "the title of the second one stays");

	// Far away: only what is seen comes.
	await one.press("end");
	await sees(one, `${seen}[1] === document.activeElement.id && view.source.index_of(document.activeElement.id.replace("main:list/", ""))[0]`, 100000, "the last song");
	await one.press("up"); await one.press("up"); await one.press("page_up");
	await sees(one, 'document.activeElement.id.startsWith("main:list/") && view.source.index_of(view.choice.active)[0] < 99997', true, "a page before");
	await one.press("home"); await one.press("down");
	await sees(one, `document.activeElement.id === "main:list/" + view.source.key_at(2) && ${seen}[0] === "main:list/" + view.source.key_at(1)`, true, "the second song");
	is(await one.evaluate("view.seen_count <= 3000"), true, "still only some");
	// All of them.
	await one.press("ctrl+a");
	await sees(one, "view.choice.count", 100000, "all are chosen");
	is(await one.evaluate("[view.choice.keys.size, view.choice.many?.count]"), [0, 100000], "without all their ids");
	// While that is under way, everybody sees how far it is, and all as it was. What is pressed again does nothing.
	const progress = 'document.getElementById("progress")', DELETING = "Deleting what is chosen. Until that's done, everything stays as it was.";
	await program("hold");
	await one.press("delete");
	for (const browser of browsers) {
		await sees(browser, `${progress}?.getAttribute("role")`, "progressbar", "it is under way", ALL);
		await sees(browser, `Number(${progress}.getAttribute("aria-valuenow")) >= 20`, true, "how far it is", ALL);
		is(await browser.evaluate(`[${COUNT}, ${progress}.getAttribute("aria-label"), ${progress}.textContent === ${progress}.getAttribute("aria-valuetext")]`), ["100000 songs", "Being stored", true], "what is seen meanwhile");
	}
	is(await one.evaluate(STATUS), DELETING, "where it was done");
	is(await two.evaluate(STATUS), "Something large is being stored. What is done now comes after it.", "and elsewhere");
	await one.press("delete"); await one.press("ctrl+z"); await one.press("delete");
	is(await one.evaluate("view.going.length"), 1, "nothing more was begun");
	// What isn't here yet still comes, and the keys go on.
	await one.press("home"); await one.press("end");
	await sees(one, `document.activeElement.id === "main:list/" + view.source.key_at(100000)`, true, "the last song meanwhile");
	await program("go");
	await sees(two, COUNT, "0 songs", "all are deleted", ALL);
	await sees(one, STATUS, "What was chosen is deleted", "it says that it's done", ALL);
	is(await one.evaluate(`[${progress}, ${ALERTS}]`), [null, ""], "and nothing else");
	await sees(one, `${press("actions/undo")}.textContent`, "Undo delete 100000 songs", "and can come back", ALL);
	await click(one, press("actions/undo"));
	await sees(two, COUNT, "100000 songs", "they are back", ALL);
	await sees(one, `${chosen}.length > 0 && view.choice.count`, 100000, "and chosen");
	// The program is killed in the middle, and starts again: the page says it again, and it's done once.
	await sees(one, `${seen}[0] !== undefined`, true, "rows are there");
	// Not all of them were asked for, when none had been there.
	is(await two.evaluate("document.querySelectorAll('tbody tr').length < 2000"), true, "only what is near");
	await click(one, press(await one.evaluate(`${seen}[0]`)));
	await one.press("ctrl+a");
	await sees(one, "view.choice.count", 100000, "all are chosen again");
	await program("hold");
	await one.press("delete");
	await sees(one, `Number(${progress}?.getAttribute("aria-valuenow")) >= 20`, true, "deleted again", ALL);
	await program("kill");
	await sees(one, STATUS, "No connection. What you see may have changed.", "no connection in the middle of it");
	is(await one.evaluate(`[${COUNT}, ${progress}]`), ["100000 songs", null], "all as it was");
	await program("start");
	await sees(two, COUNT, "0 songs", "it was done after that", ALL);
	await sees(one, `${press("actions/undo")}.textContent`, "Undo delete 100000 songs", "once", ALL);
	await one.press("ctrl+z");
	await sees(two, COUNT, "100000 songs", "and taken back", ALL);
	await sees(one, `${progress} === null && view.choice.count`, 100000, "and all is chosen again", ALL);

	// What is open is there again: search, choice, place, a title that is half typed, and the focus.
	await click(one, press("search"));
	await one.type("winter");
	await sees(one, `${COUNT} + view.text()`, /^[1-9]\d{3} songswinter$/, "searched", ALL);
	const found = await one.evaluate(COUNT);
	await click(one, row(await one.evaluate(at(1))));
	for (let i = 0; i < 40; i++) await one.press("down");
	await sees(one, `document.activeElement.id === "main:list/" + view.source.key_at(41)`, true, "far down");
	const active = await one.evaluate("view.choice.active");
	await one.press("f2"); await one.type("Half ty");
	const before = await one.evaluate(`[${seen}, view.source.index_of(view.choice.active)[0]]`);
	const same = async (browser, what) => {
		await sees(browser, `typeof view === "object" && ${COUNT}`, found, `${what}: the search`);
		await sees(browser, "document.activeElement.value", "Half ty", `${what}: the title that is half typed, with the focus`);
		await sees(browser, `[${seen}, view.source.index_of(view.choice.active)[0]]`, before, `${what}: the place`);
		is(await browser.evaluate('document.getElementById("search").value'), "winter", `${what}: what is searched for`);
	};
	await Bun.sleep(600);
	await one.evaluate("void setTimeout(() => location.reload())");
	await Bun.sleep(300);
	await same(one, "loaded again");

	// Without the program: what is there can be read and scrolled, and it says why nothing else works.
	await program("stop");
	await sees(one, STATUS, "No connection. What you see may have changed.", "no connection");
	await one.type("ped");
	await one.press("enter");
	await sees(one, ALERTS, "row: There is no connection right now.", "it's said where the title is");
	is(await one.evaluate("document.activeElement.value"), "Half typed", "the title is still there");
	await click(two, row(await two.evaluate(at(3))));
	await two.press("down"); await two.press("down");
	await sees(two, `document.activeElement.id === "main:list/" + view.source.key_at(5)`, true, "the keys still go on");
	await two.press("delete");
	await sees(two, ALERTS, "top: There is no connection right now.", "nothing is deleted");
	await program("start");
	for (const browser of browsers) await connected(browser, "with the program again");
	await one.press("enter");
	await sees(one, `${ALERTS} + document.querySelectorAll("tr input").length`, "0", "the title is taken");
	is((await program(`says ${active}`)).split(", ")[1], "Half typed", "by the program");
	// Each history is there after that, too.
	await sees(one, `${press("actions/undo")}.textContent`, /to “Half typed”$/, "what can be taken back");
	await one.press("ctrl+z");
	await sees(one, STATUS, /^Taken back: rename/, "taken back after a new start");
	is((await program(`says ${active}`)).split(", ")[1] === "Half typed", false, "and in the program");

	// The line ends in the middle of a change. It was done once or not at all, and the page says which.
	for (const cut of ["stop", "power off"]) {
		await program("keep");
		const id = await two.evaluate(at(4)), was = await two.evaluate(title(id)), to = `Aa ${cut}`;
		await click(two, row(id));
		await sees(two, "view.choice.active", id, `${cut}: the song that was pressed`);
		await two.press("f2"); await two.type(to);
		is(await two.evaluate("document.activeElement.value"), to, `${cut}: what was typed is in the field`);
		const before = Number(await program("changes"));
		await two.press("enter");
		await program(cut);
		await program("start");
		await connected(two, "connected again");
		await sees(two, `${ALERTS} !== "" || !document.querySelector("tr input") || view.kept.asking().is_busy() === false`, true, "it has heard the end");
		const alert = await two.evaluate(ALERTS), is_open = await two.evaluate('!!document.querySelector("tr input")'), is_done = (await program(`says ${id}`)).split(", ")[1] === to;
		is(Number(await program("changes")), before + (is_done ? 1 : 0), `${cut}: done once or not at all`);
		if (alert !== "" && alert !== "row: The connection was lost, so it isn't known whether this was done.") wrong.push(`${cut}: ${alert}`);
		// What was done in the last moment before the power went is gone, as it wasn't saved yet.
		if (cut === "stop" && !is_open && !is_done) wrong.push(`${cut}: it says that it is done, and it isn't (${was})`);
		await two.press("escape");
	}

	// A device that isn't let in any more.
	await program("finish");
	await sees(one, STATUS, "This device is no longer let in. What you see may have changed.", "a device that was ended");
	for (const browser of browsers) wrong.push(...browser.problems.filter((text) => !/WebSocket|can.t establish a connection|connection to .* was interrupted/.test(text)));
} catch (error) {
	wrong.push(String(error).split("\n")[0]);
	for (const browser of browsers) wrong.push(...browser.problems.slice(0, 5));
}
for (const browser of browsers) await browser.end();
fs.writeFileSync(`${dir}/out.new`, wrong.join("\n").replace(/\/[0-9a-f]{32}\b/g, "/..."));
fs.renameSync(`${dir}/out.new`, `${dir}/out`);
