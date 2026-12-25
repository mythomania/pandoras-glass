// What a device goes through that comes in by a link, and what another program under the same name gets of it, for
// tests/web_test.lua, which hands something out meanwhile:
//
//   bun tests/entering.js chromium|firefox BINARY DIR
//
// DIR/link and DIR/link2: links of the program, whose page has the title "Songs". It writes DIR/end when the test is to end the
// device, and goes on when DIR/ended is there. DIR/out: what was not as it should be, a line for each; it comes last.
import fs from "node:fs";
import { launch } from "./driver.js";

const [kind, binary, dir] = process.argv.slice(2);
const wrong = [], link = fs.readFileSync(dir + "/link", "utf8"), own = new URL(link).origin;
const is = (got, want, what) => { if (got !== want) wrong.push(`${what}: ${JSON.stringify(got)} instead of ${JSON.stringify(want)}`); };

const got = [];
const other = Bun.serve({ hostname: "127.0.0.1", port: 0, fetch(request) {
	const { pathname } = new URL(request.url);
	if (pathname !== "/favicon.ico") got.push({ pathname, cookie: request.headers.get("cookie"), referrer: request.headers.get("referer"), all: request.url + JSON.stringify([...request.headers]) });
	return new Response("<!doctype html><title>Other</title>", { headers: { "content-type": "text/html" } });
} });
const theirs = `http://${new URL(link).hostname}:${other.port}`;

let browser;
try {
	browser = await launch(kind, binary, dir);
	// Until the page says so: scripts of it can open another one.
	const until = async (expression, what) => {
		for (const end = Date.now() + 10000; Date.now() < end; await Bun.sleep(30)) {
			try { if (await browser.evaluate(expression)) return; } catch {}
		}
		throw new Error(`${what}: ${await browser.evaluate("location.pathname.replace(/[0-9a-f]{32}/, 'PATH') + ' ' + document.title + ' ' + document.body?.textContent")}`);
	};
	const IN = "document.title === 'Songs' && document.readyState === 'complete'", OUT = "document.title === 'Not connected' && document.readyState === 'complete'";
	const KEPT = "localStorage.getItem('path')", PATH = "location.pathname";
	// What the live connection says first, or the reason why it ended.
	const LINE = `new Promise((done) => {
		const line = new WebSocket(Object.assign(new URL("line", location), { protocol: "ws:" }));
		line.onopen = () => line.send('[["hello","s1","${"a1".repeat(16)}",0,0]]');
		line.onmessage = (e) => done(e.data);
		line.onclose = (e) => done(String(e.code));
	})`;

	await browser.open(link);
	await until(IN, "comes in");
	const path = await browser.evaluate(PATH);
	is(/^\/[0-9a-f]{32}\/$/.test(path), true, "a path of its own");
	is(await browser.evaluate(KEPT), path, "it's kept");
	is(await browser.evaluate("location.hash + document.cookie"), "", "nothing of the word or the key is left");
	is(await browser.evaluate(LINE), '[["hello",0]]', "the line");

	// The other program, by a link in our own page, and as any page can lead there.
	await browser.evaluate(`(location.href = ${JSON.stringify(theirs)}, true)`);
	await until("document.title === 'Other'", "goes to the other program");
	is(await browser.evaluate("document.referrer"), "", "where it came from");
	is(await browser.evaluate(KEPT + " ?? 'nothing'"), "nothing", "what is kept for the other one");
	for (const at of ["/", "/line", `/${"0f".repeat(16)}/`, `/${"0f".repeat(16)}/line`]) await browser.open(theirs + at);
	for (const one of got) {
		is(one.cookie, null, "the cookie at " + one.pathname);
		is(one.referrer, null, "the referrer at " + one.pathname);
		is(one.all.includes(path.slice(1, -1)), false, "it has the path at " + one.pathname);
	}
	is(got.length, 5, "requests to the other program");
	// So the path is a secret, and this test can see a cookie.
	await browser.open(theirs + path);
	is(/^key-songs=[0-9a-f]{64}$/.test(got.at(-1).cookie), true, "a cookie where the path is known");

	await browser.open(own + "/");
	await until(IN, "/ leads there");
	is(await browser.evaluate(PATH), path, "/ leads to its path");
	// A second link isn't a second device.
	await browser.open(fs.readFileSync(dir + "/link2", "utf8"));
	await until(IN, "a second link");
	is(await browser.evaluate(PATH), path, "a second link leads to the same path");
	await browser.evaluate("localStorage.clear()");
	await browser.open(own + "/");
	await until(OUT, "/ without what is kept");
	is(await browser.evaluate(PATH), "/", "/ without what is kept");
	await browser.open(own + path);
	await until(IN, "its path without what is kept");

	await browser.evaluate(`localStorage.setItem("path", ${JSON.stringify(path)})`);
	fs.writeFileSync(dir + "/end", "");
	while (!fs.existsSync(dir + "/ended")) await Bun.sleep(20);
	await browser.open(own + "/");
	await until(OUT + " && " + KEPT + " === null", "once it's ended");
	is(await browser.evaluate(PATH), path, "it says so where it was");
	is(await browser.evaluate(LINE), "4001", "the line once it's ended");
	await browser.open(own + "/");
	await until(OUT, "/ once it's ended");
	is(await browser.evaluate(PATH), "/", "/ once it's ended");
} catch (error) {
	wrong.push(error.message);
}
await browser?.end();
fs.writeFileSync(dir + "/out.new", wrong.join("\n"));
fs.renameSync(dir + "/out.new", dir + "/out");
process.exit(0);
