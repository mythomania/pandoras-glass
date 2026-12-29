// mistakes.mjs <seed> <count>: plants random mistakes in a copy of the compiler, one at a time, and prints those that the
// tests don't notice, and those with which they take five times as long as without. Some of them change nothing that comes
// out; that has to be judged by reading. unnoticed.txt has those for which that was done. WORKERS: how many copies are tried at the
// same time, 4 without it, which together took more than 4 GB of memory when this was written.
import { spawn } from "node:child_process";
import { cpSync, mkdtempSync, readFileSync, readdirSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../../../..");
const PARTS = ["check", "lua", "page"];
// What is replaced, and by what.
const KINDS = [
	[/ and /g, " or "], [/ or /g, " and "], [/ == /g, " ~= "], [/ ~= /g, " == "], [/\bnot /g, ""], [/ \+ 1\b/g, ""], [/ - 1\b/g, ""],
	[/\btrue\b/g, "false"], [/\bfalse\b/g, "true"], [/ > /g, " >= "], [/ < /g, " <= "], [/ <= /g, " < "], [/ >= /g, " > "],
	[/^\t+c\.\w+\(.*\)$/gm, ""], [/^\t+add\(.*\)$/gm, ""], [/^\t+list\[#list \+ 1\] = .*[^{]$/gm, ""],
	[/ \+ /g, " - "], [/#(\w+) == 1\b/g, "#$1 == 2"], [/"(\w+)"\]/g, '"$1x"]'],
];
let state = Number(process.argv[2]);
const pick = (n) => (state = (state * 48271) % 2147483647) % n;

const directory = "lua/annotated_lua/javascript";
const places = [];
for (const name of readdirSync(join(root, directory)).filter((name) => name.endsWith(".lua") && name !== "refusals.lua").sort()) {
	const source = readFileSync(join(root, directory, name), "utf8");
	for (const [pattern, by] of KINDS) {
		for (const match of source.matchAll(pattern)) {
			const line = source.slice(0, match.index).split("\n").length;
			if (/^\s*--/.test(source.split("\n")[line - 1])) continue;
			const text = match[0].replace(new RegExp(pattern.source, "m"), by);
			places.push({ name, line, source, from: match.index, to: match.index + match[0].length, text });
		}
	}
}
const chosen = [];
for (let left = Number(process.argv[3]); left > 0 && places.length > 0; left--) chosen.push(places.splice(pick(places.length), 1)[0]);

const base = mkdtempSync(join(tmpdir(), "mistakes-"));
let missed = 0, done = 0, late = 0;
// Gives "good", "bad" or, if it took more than that many seconds, "late". 0: any number.
function test(copy, seconds) {
	const start = performance.now();
	return new Promise((settle) => {
		const child = spawn("timeout", [String(seconds), join(copy, "check/run"), "javascript/tests/all.lua"], { stdio: "ignore",
			env: { ...process.env, CHROMIUM: "", FIREFOX: "", PROCESSES: "1", FAILED: "255", COUNT: "16" } });
		child.on("close", (code) => settle(code === 0 ? "good" : seconds > 0 && performance.now() - start > seconds * 1000 ? "late" : "bad"));
	});
}
async function work(id) {
	const copy = join(base, String(id));
	for (const part of PARTS) cpSync(join(root, part), join(copy, part), { recursive: true });
	// What page/build reads and nothing here changes: LuaJIT, the headers of C and the libraries; and what starts the tests.
	for (const kept of ["bin", "data", "native", "tools"]) symlinkSync(join(root, kept), join(copy, kept));
	const start = performance.now();
	if (await test(copy, 0) !== "good") throw new Error("the tests fail without a mistake");
	const limit = Math.ceil((performance.now() - start) / 200);
	for (let one = chosen.pop(); one; one = chosen.pop()) {
		const file = join(copy, directory, one.name);
		writeFileSync(file, one.source.slice(0, one.from) + one.text + one.source.slice(one.to));
		const result = await test(copy, limit);
		writeFileSync(file, one.source);
		done++;
		if (result !== "bad") {
			if (result === "good") missed++;
			else late++;
			const was = one.source.slice(one.from, one.to).trim();
			console.log(`${result === "good" ? "" : "too long: "}${one.name}:${one.line}:${one.from - one.source.lastIndexOf("\n", one.from - 1)}: '${was}' -> '${one.text.trim()}'\n\t${one.source.split("\n")[one.line - 1].trim()}`);
		}
	}
}
await Promise.all(Array.from({ length: Number(process.env.WORKERS ?? 4) }, (_, at) => work(at + 1)));
rmSync(base, { recursive: true });
console.log(`${done} mistakes, ${missed} not noticed, ${late} took too long`);
