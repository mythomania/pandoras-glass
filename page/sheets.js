// The style sheets of looks that are only known in the page, such as those of the person's own look.json. The server's policy allows no style in the HTML, but these.
//
//   sheets(pictures) -> wear(page) -> whether the page looks different now. pictures(name): of the pictures that a look names
import * as styles from "./ui/styles.js";
/** @import { Page, Thing } from "./ui/things.js" */
/** @import { Sheet } from "./ui/looks.js" */
/** @import { Picture } from "./ui/markup.js" */

/**
 * What the style sheet depends on, besides the look: which kinds of things there are.
 * @param {Thing} thing
 * @returns {string}
 */
function kinds(thing) {
	const name = `${thing.kind} ${thing.look?.name ?? ""}`;
	return thing.kind === "group" ? `${name}(${thing.children.map(kinds).join()})` : name;
}

/** @param {(name: string) => Picture | undefined} pictures */
export function sheets(pictures) {
	/** @type {WeakMap<Sheet, Map<string, CSSStyleSheet>>} */
	const known = new WeakMap();
	/** @param {Page} page */
	return (page) => {
		const key = [page.main, ...page.top].map(kinds).join(), all = known.get(page.look) ?? new Map();
		known.set(page.look, all);
		let sheet = all.get(key);
		if (!sheet) {
			sheet = new CSSStyleSheet();
			// What is in the rows says `of` in its rules, and isn't asked for only to be looked at here.
			const { main } = page, bare = main.kind === "table" ? { ...main, source: { ...main.source, count: () => 0 } } : main;
			sheet.replaceSync(styles.css({ ...page, main: bare }, pictures));
			all.set(key, sheet);
		}
		if (document.adoptedStyleSheets[0] === sheet) return false;
		document.adoptedStyleSheets = [sheet];
		return true;
	};
}

/**
 * For style sheets that are files.
 * @param {Map<Sheet, HTMLLinkElement>} links
 */
export function linked(links) {
	/** @param {Page} page */
	return (page) => {
		let is_other = false;
		for (const [sheet, link] of links) {
			const media = sheet === page.look ? "all" : "not all";
			if (link.media === media) continue;
			link.media = media;
			is_other = true;
		}
		return is_other;
	};
}
