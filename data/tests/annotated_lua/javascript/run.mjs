// run.mjs <directory> <module> <first seed> <last seed> <count>: prints what run(seed, count, line) of a module there says for
// each seed. Without the seeds: what run(line) says.
import { resolve } from "node:path";
import { pathToFileURL } from "node:url";

const [directory, name, first, last, count] = process.argv.slice(2);
const { run } = await import(pathToFileURL(resolve(directory, name)).href);
const lines = [];
const line = (text) => lines.push(text + "\n");
if (first === undefined) run(line);
for (let seed = Number(first); seed <= Number(last); seed++) run(seed, Number(count), line);
process.stdout.write(lines.join(""));
