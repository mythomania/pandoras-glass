// Asks Chromium and Firefox which single words, and which kinds of numbers, each property takes, for lua/pages/browser_css_values.lua. In: the names of the properties, with spaces.
//
//   CHROMIUM=... FIREFOX=... bin/luajit lua/pdog_tests/apart.lua node data/browsers/words.mjs names.txt > lua/pages/browser_css_values.lua
import { launch } from "./driver.js";
import fs from "node:fs";

const WORDS = `auto none normal hidden visible scroll clip collapse separate static relative absolute fixed sticky left right center justify start end top middle bottom baseline sub super text-top text-bottom
	first last both inline-start inline-end match-parent justify-all -webkit-left -webkit-right -webkit-center -webkit-auto -moz-left -moz-right -moz-center block inline inline-block list-item flow flow-root run-in contents
	table inline-table table-row-group table-header-group table-footer-group table-row table-cell table-column table-column-group table-caption flex inline-flex grid inline-grid grid-lanes ruby ruby-base ruby-text
	-webkit-box -webkit-inline-box -webkit-flex -webkit-inline-flex -moz-box -moz-inline-box math thin medium thick solid double dashed dotted groove ridge inset outset wavy transparent currentcolor red canvas canvastext linktext
	-webkit-link -moz-default-color invert xx-small x-small small large x-large xx-large xxx-large smaller larger bold bolder lighter italic oblique serif sans-serif monospace cursive fantasy system-ui caption icon menu message-box
	small-caption status-bar small-caps all-small-caps petite-caps all-petite-caps unicase titling-caps uppercase lowercase capitalize full-width full-size-kana math-auto underline overline line-through blink spelling-error
	grammar-error from-font nowrap wrap balance pretty stable avoid pre pre-wrap pre-line break-spaces break-word break-all keep-all anywhere loose strict auto-phrase manual ltr rtl embed isolate bidi-override isolate-override plaintext
	content-box border-box padding-box margin-box fill-box stroke-box view-box disc circle square decimal decimal-leading-zero lower-alpha lower-latin upper-alpha upper-latin lower-roman upper-roman lower-greek armenian georgian
	hebrew lower-armenian upper-armenian cjk-decimal cjk-ideographic hiragana katakana disclosure-open disclosure-closed arabic-indic devanagari inside outside show hide open-quote close-quote no-open-quote no-close-quote
	light dark only max-content min-content fit-content stretch -webkit-fill-available -webkit-fit-content -webkit-max-content -webkit-min-content -moz-available -moz-fit-content -moz-max-content -moz-min-content intrinsic min-intrinsic
	cover contain round space repeat repeat-x repeat-y no-repeat local border text horizontal-tb vertical-rl vertical-lr sideways-rl sideways-lr lr tb rl lr-tb rl-tb tb-rl mixed upright sideways sideways-right multiply screen overlay darken
	lighten color-dodge color-burn hard-light soft-light difference exclusion hue saturation color luminosity plus-lighter fill scale-down pixelated crisp-edges smooth high-quality -webkit-optimize-contrast -moz-crisp-edges reset button textfield
	checkbox radio searchfield textarea menulist listbox meter progress-bar menulist-button size layout style paint content inline-size ultra-condensed extra-condensed condensed semi-condensed semi-expanded expanded extra-expanded
	ultra-expanded common-ligatures no-common-ligatures discretionary-ligatures historical-ligatures contextual no-contextual lining-nums oldstyle-nums proportional-nums tabular-nums diagonal-fractions stacked-fractions ordinal slashed-zero
	jis78 jis83 jis90 jis04 simplified traditional proportional-width preserve-3d flat slice clone inter-word inter-character distribute filled open dot triangle sesame alternate ease linear infinite forwards backwards running paused
	allow-end force-end -webkit-body -webkit-text -webkit-isolate -webkit-plaintext -moz-isolate -moz-none -moz-pre-wrap all each-line hanging under yes no true false 0 foo bar`.split(/\s+/);
const KINDS = { "<zero>": "0", "<number>": "7", "<negative-number>": "-7", "<length>": "7px", "<negative>": "-7px", "<percent>": "7%", "<negative-percent>": "-7%", "<color>": "#123", "<string>": '"a"' };

const names = fs.readFileSync(process.argv[2], "utf8").trim().split(/\s+/);
const directory = process.env.TESTS_APART;
fs.writeFileSync(`${directory}/empty.html`, "<!doctype html><p>");
const taken = Object.fromEntries(names.map((name) => [name, new Set()]));
for (const [kind, path] of [["chromium", process.env.CHROMIUM], ["firefox", process.env.FIREFOX]]) {
	const browser = await launch(kind, path, directory, 16);
	await browser.open(`file://${directory}/empty.html`, 800, 600);
	const asked = [...WORDS.map((word) => [word, word]), ...Object.entries(KINDS)];
	const found = await browser.evaluate(`(() => { const asked = ${JSON.stringify(asked)}; return ${JSON.stringify(names)}.map((name) => [name, asked.filter(([, value]) => CSS.supports(name, value)).map(([word]) => word)]); })()`);
	for (const [name, words] of found) for (const word of words) taken[name].add(word);
	await browser.end();
}

const wrapped = (list) => {
	const lines = [];
	for (const word of list) {
		const last = lines.length - 1;
		if (last < 0 || lines[last].length + word.length > 180) lines.push(word);
		else lines[last] += ` ${word}`;
	}
	return lines.join("\n\t");
};
const together = new Map();
for (const name of names) {
	const words = [...taken[name]].sort().join(" ");
	together.set(words, [...(together.get(words) ?? []), name]);
}
process.stdout.write(`-- Which single words Chromium 158 and Firefox 160 take as the value of each property that pages.properties reads, as they said themselves (data/browsers/words.mjs). One that was asked for and that
-- neither takes is none for a browser either; about any other we don't know. Of values that aren't words, one stands for all of its kind, such as <length>.
--
--   browser_css_values.tested_keywords: Set(String). browser_css_values.accepted_keywords_by_property: by property, Set(String)
local M = {}

local function set(text)
	--: is(text, String)
	local all = {}
	--: is(all, Set(String))
	for one in text:gmatch("%S+") do all[one] = true end
	return all
end

M.tested_keywords = set([[
	${wrapped([...new Set(WORDS), ...Object.keys(KINDS)])}]])

M.accepted_keywords_by_property = {}
--: is(M.accepted_keywords_by_property, Map(String, Set(String)))
local function take(names, words)
	--: is(names, String); is(words, String)
	local all = set(words)
	for name in names:gmatch("%S+") do M.accepted_keywords_by_property[name] = all end
end
${[...together].map(([words, names]) => `take([[${wrapped(names)}]],\n\t[[${wrapped(words.split(" "))}]])`).join("\n")}

return M
`);
process.exit(0);
