// Asks Chromium and Firefox which properties, pseudo-classes and pseudo-elements they know, for lua/pages/browser_css_names.lua:
//
//   CHROMIUM=... FIREFOX=... bin/luajit lua/pdog_tests/apart.lua node data/browsers/names.mjs > names.json
import { launch } from "./driver.js";
import fs from "node:fs";
const dir = process.env.TESTS_APART;
const all = new Set(), pseudo = {};
fs.writeFileSync(dir+"/a.html","<!doctype html><p>x");
for (const [k,b] of [["chromium",process.env.CHROMIUM],["firefox",process.env.FIREFOX]]) {
 const br = await launch(k,b,dir,16);
 await br.open("file://"+dir+"/a.html",800,600);
 const names = await br.evaluate(`(()=>{const out=new Set();for(const n of getComputedStyle(document.documentElement))out.add(n);
  for(let o=document.documentElement.style;o;o=Object.getPrototypeOf(o))for(const n of Object.getOwnPropertyNames(o)){let d=n.replace(/[A-Z]/g,c=>'-'+c.toLowerCase());for(const c of [d,'-'+d])if(CSS.supports(c,'inherit'))out.add(c)}return [...out]})()`);
 for(const n of names)if(!n.startsWith('--'))all.add(n);
 const cand="active any-link autofill blank buffering checked closed current default defined dir(ltr) disabled empty enabled first first-child first-of-type focus focus-visible focus-within fullscreen future has(a) host host(a) host-context(a) hover in-range indeterminate invalid is(a) lang(en) last-child last-of-type left link local-link matches(a) modal muted not(a) nth-child(1) nth-last-child(1) nth-last-of-type(1) nth-of-type(1) only-child only-of-type open optional out-of-range past paused picture-in-picture placeholder-shown playing popover-open read-only read-write required right root scope seeking stalled state(a) target target-current target-text target-within user-invalid user-valid valid visited volume-locked where(a) xr-overlay heading heading(1) -webkit-any(a) -moz-any(a) -webkit-any-link -moz-any-link -webkit-autofill -webkit-full-screen -moz-full-screen -moz-focusring -moz-broken -moz-loading -webkit-drag -moz-drag-over -moz-first-node -moz-last-node -moz-only-whitespace -moz-ui-invalid -moz-ui-valid -webkit-scrollbar".split(" ").map(x=>":"+x).concat("after backdrop before cue file-selector-button first-letter first-line grammar-error highlight(a) marker part(a) placeholder selection slotted(a) spelling-error target-text view-transition details-content column checkmark picker(select) picker-icon scroll-marker scroll-button(*) -moz-selection -webkit-scrollbar -webkit-foo -moz-foo -ms-foo -moz-focus-inner -moz-placeholder foo -webkit-input-placeholder".split(" ").map(x=>"::"+x)).concat([":before",":after",":first-letter",":first-line",":selection"]);
 for(const [c,ok] of await br.evaluate(`${JSON.stringify(cand)}.map(c=>[c,CSS.supports('selector('+c+')')])`)) (pseudo[c]??={})[k]=ok;
 await br.end();
}
process.stdout.write(JSON.stringify({ all: [...all].sort(), pseudo }));
process.exit(0);
