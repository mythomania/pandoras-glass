-- What one.lua makes of a few files, and what it refuses.
local outside = ...
local failures, count = {}, 0

local function run(files)
	local lines, why = {}, nil
	local ok = outside.load(outside.directory .. "javascript/one.lua")({ arguments = { "dir", "page.js" }, read = function(path)
		return files[path:match("^dir/(.*)$")] or error("there is no " .. path, 0)
	end, output = function(path, text)
		lines[#lines + 1] = "=== " .. path .. "\n" .. text .. (text:sub(-1) == "\n" and "" or "\n")
	end, print_error = function(text) why = text end })
	return ok ~= false and table.concat(lines), why
end

local function expect(what, got, want)
	count = count + 1
	if got ~= want then failures[#failures + 1] = ("%s: expected\n%s\ngot\n%s"):format(what, tostring(want), tostring(got)) end
end

local FILES = {
	["page.js"] = 'import thing from "./a/thing.js";\nimport * as all from "./b.js";\nimport { one, two as second } from "./b.js";\nrun(thing, all, one, second);\n',
	["a/thing.js"] = 'import { one } from "../b.js";\nexport default (x) => {\n\treturn x + one;\n};\nexport { one as again, thing };\nfunction thing() {}\n//# sourceMappingURL=thing.js.map\n',
	["a/thing.js.map"] = '{"version":3,"sources":["../../lua/a/thing.lua"],"mappings":""}\n',
	["b.js"] = "export const one = 1;\nexport async function two() {}\nexport class Three {}\n",
}
expect("all forms", run(FILES), [[
=== page.js
// b.js
const $m1 = (() => {
const one = 1;
async function two() {}
class Three {}
return { one, two, Three };
})();
// a/thing.js
const $m2 = (() => {
const { one } = $m1;
const $default = (x) => {
	return x + one;
};

function thing() {}
return { default: $default, again: one, thing };
})();
// page.js
const $m3 = (() => {
const { default: thing } = $m2;
const all = $m1;
const { one, two: second } = $m1;
run(thing, all, one, second);
return {  };
})();
//# sourceMappingURL=page.js.map
=== page.js.map
{"version":3,"file":"page.js","sections":[{"offset":{"line":9,"column":0},"map":{"version":3,"sources":["lua/a/thing.lua"],"mappings":""}}]}
]])

-- Comments go where nothing comes after them, and only comments.
for text, want in pairs({
	["a; // one\nb;"] = "a;\nb;", ["/** one\n * two */\nb;"] = "\n\nb;", ["a(/* one */ 1);"] = "a(/* one */ 1);", ["a; /* one */  \nb;"] = "a;\nb;",
	['a("// no"); // yes'] = 'a("// no");', ["a('/* no', \"\\\"// no\");"] = "a('/* no', \"\\\"// no\");", ["a(`// no ${b(`/* no */`, { c: 1 })} // no`); // yes"] = "a(`// no ${b(`/* no */`, { c: 1 })} // no`);",
	["a(/[/*]\\/\\/* no/g); // yes"] = "a(/[/*]\\/\\/* no/g);", ["a = b / c; // yes / no"] = "a = b / c;", ["return /\\/\\//.test(a); // yes"] = "return /\\/\\//.test(a);",
	["a = (b) / 2; // yes\nc / 1;"] = "a = (b) / 2;\nc / 1;", ["a = `\n// no\n`;"] = "a = `\n// no\n`;", ["a; //# sourceMappingURL=x"] = "a;",
}) do
	local got = run({ ["page.js"] = text .. "\n" })
	expect(text, got and got:match("^=== page.js\n// page.js\nconst %$m1 = %(%(%) => {\n(.*)\nreturn {  };\n}%)%(%);\n"), want)
end

for text, why in pairs({
	['import a, { b } from "./b.js";'] = 'page.js: one.lua doesn\'t know import a, { b } from "./b.js";', ['import "./b.js";'] = 'page.js: one.lua doesn\'t know import "./b.js";',
	['import a from "b";'] = 'page.js: one.lua doesn\'t know import a from "b";', ["export let a = 1;"] = "page.js: one.lua doesn't know export let a = 1;",
	["export const { a } = b;"] = "page.js: one.lua doesn't know export const { a } = b;", ["export default function () {}"] = "page.js: one.lua doesn't know export default function () {}",
	['export * from "./b.js";'] = 'page.js: one.lua doesn\'t know export * from "./b.js";', ["export {"] = "page.js: one.lua doesn't know export {",
	["a(import.meta.url);"] = "page.js: one.lua doesn't know import.meta", ["const $m1 = 1;"] = "page.js: one.lua doesn't know names like its own, $m1",
	['import a from "./page.js";'] = "page.js and page.js import each other", ['import a from "./none.js";'] = "there is no dir/none.js",
	["a('b"] = "a text without an end", ["a(`b"] = "a text without an end", ["/* a"] = "a comment without an end", ["a = /b"] = "a regular expression without an end",
}) do
	local _, got = run({ ["page.js"] = text .. "\n", ["b.js"] = "" })
	expect(text, got, why)
end

outside.print(("%d of %d good"):format(count - #failures, count))
for _, one in ipairs(failures) do outside.print(one) end
return #failures == 0
