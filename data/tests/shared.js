// Two browsers that share the songs of one program, over the line, for lua/everything_tests/by_hand/shared_test.lua, which hands them out meanwhile:
//
//   bun data/tests/shared.js chromium|firefox BINARY DIR
//
// DIR/link and DIR/link2: links; it waits for them. It writes a number and what the program has to do into DIR/ask, and
// goes on when that number is in DIR/did. DIR/out: what was not as it should be, a line for each; it comes last.
import fs from "node:fs";
import { launch, PATIENCE } from "../../tools/css/driver.js";

const [kind, binary, dir] = process.argv.slice(2);
const wrong = [], browsers = [];
const is = (got, want, what) => { if (got !== want) wrong.push(`${what}: ${JSON.stringify(got)} instead of ${JSON.stringify(want)}`); };
let asked = 0;
async function program(does) {
	fs.writeFileSync(`${dir}/ask.new`, `${++asked} ${does}`);
	fs.renameSync(`${dir}/ask.new`, `${dir}/ask`);
	while (!fs.existsSync(`${dir}/did`) || fs.readFileSync(`${dir}/did`, "utf8") !== String(asked)) await Bun.sleep(20);
}
async function sees(browser, want, what) {
	let got;
	for (const end = Date.now() + PATIENCE; Date.now() < end; await Bun.sleep(30)) {
		got = await browser.evaluate('document.querySelector("p")?.textContent').catch(() => undefined);
		if (want instanceof RegExp ? want.test(got) : got === want) return;
	}
	throw new Error(`${what}: ${JSON.stringify(got)} instead of ${want}`);
}
try {
	while (!fs.existsSync(`${dir}/link2`)) await Bun.sleep(20);
	for (const name of ["link", "link2"]) {
		fs.mkdirSync(`${dir}/${name}.profile`);
		const browser = await launch(kind, binary, `${dir}/${name}.profile`);
		browsers.push(browser);
		await browser.open(fs.readFileSync(`${dir}/${name}`, "utf8"));
	}
	const [one, two] = browsers;
	await sees(one, "here: A, B, C", "the first one");
	await sees(two, "here: A, B, C", "the second one");
	is(await one.evaluate('rename("a", "From one")'), "done ", "a change");
	await sees(two, "here: From one, B, C", "it's seen by the other");
	await sees(one, "here: From one, B, C", "and by itself");
	is(await two.evaluate('rename("b", "")'), "refused A title can't be empty.", "a change that is refused");
	is((await two.evaluate('rename("b", "boom")')).startsWith("refused Failed."), true, "a change that fails");
	is(await two.evaluate("ask(true)"), "a,b,c", "a question");
	is(await two.evaluate("ask(false)"), "a,b,c", "a question that takes a while");
	await one.evaluate("void setTimeout(() => location.reload())");
	await program("own");
	await sees(one, "here: From one, B, by itself", "after it was loaded again");

	await program("stop");
	await sees(one, "broken: From one, B, by itself", "without the program");
	is((await one.evaluate('rename("a", "lost")')).startsWith("refused No connection."), true, "a change without the program");
	await program("start");
	await sees(one, "here: From one, B, by itself", "with the program again");
	is(await one.evaluate('rename("a", "Again")'), "done ", "a change after that");
	await sees(two, "here: Again, B, by itself", "seen by the other after that");
	// The program ends in the same moment, with or without having heard of the change.
	await two.evaluate('void (globalThis.last = rename("b", "At the end"))');
	await program("stop and lose");
	await program("start");
	const last = await two.evaluate("last");
	const is_done = last === "done ";
	is(is_done || last === "unknown ", true, `a change just before the end is ${last}`);
	await sees(two, /^here: /, "connected again after that");
	is(await two.evaluate('rename("b", "Known")'), "done ", "a change as another page");
	await sees(one, "here: Again, Known, by itself", "after that");
	is(await one.evaluate("problems.join()"), "", "what the first one said by itself");

	await program("other stamp");
	await sees(one, "other stamp: ", "a page of another program, which was loaded again once");
	await program("same stamp");
	await two.evaluate("void setTimeout(() => location.reload())");
	await sees(two, "here: Again, Known, by itself", "the right program again");
	await program("end");
	await sees(two, "not let in: Again, Known, by itself", "a device that was ended");
	for (const browser of browsers) wrong.push(...browser.problems.filter((text) => !/WebSocket|can.t establish a connection|connection to .* was interrupted/.test(text)));
} catch (error) {
	wrong.push(String(error).split("\n")[0]);
}
for (const browser of browsers) await browser.end();
fs.writeFileSync(`${dir}/out.new`, wrong.join("\n").replace(/\/[0-9a-f]{32}\b/g, "/..."));
fs.renameSync(`${dir}/out.new`, `${dir}/out`);
