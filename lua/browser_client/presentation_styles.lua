-- The CSS rules for windows, the bar at the top of each and the command palette in a page (browser_client.presentation). What depends on the settings is in variables that browser_client.presentation sets.
local M = {}

M.CSS = [[
body { min-height: 100dvh; }
article[hidden] { display: none !important; }
article:focus { outline: none; }
/* The text of the window itself: there, the caret says enough. */
article > main > textarea:focus, article > section > textarea:focus { outline: none; }
/* Beside ☰ and Close, with a line for each if it's long. */
.bar > nav, .bar > :is([id$="bar/said"], [id$="bar/lines"]) { flex: 1 1 0; min-width: 8rem; }
.bar > .bar_buttons, .bar > .bar_tabs { flex: 1 0 100%; }
.bar_tabs { flex-wrap: wrap; }
.bar > [id$="bar/menu"] { display: contents; }
.bar_above { text-decoration: underline color-mix(in srgb, currentcolor 40%, transparent); text-underline-offset: .2em; }
@media (pointer: coarse) {
	.bar_above, .bar_press, .bar_button, .bar_segment { min-height: 44px; min-width: 44px; align-content: center; justify-content: center; }
}
.docked[hidden] { display: none !important; }
.docked {
	position: absolute;
	overflow: hidden;
	> p { margin: 1rem; color: var(--ink, inherit); }
	> article {
		height: 100%;
		box-sizing: border-box;
		overflow: auto;
		backdrop-filter: var(--backdrop, none);
		background-image: var(--backdrop-noise, none);
		background-size: var(--noise-size);
		border: 1px solid var(--edge);
		border-radius: var(--round);
	}
}
.desk > article { min-height: 100dvh; align-content: start; }
.desk.overlaps {
	position: fixed;
	inset: 0;
	overflow: hidden;

	> article {
		position: absolute;
		min-height: 0;
		overflow: auto;
		backdrop-filter: var(--backdrop, none);
		background-image: var(--backdrop-noise, none);
		background-size: var(--noise-size);
		border: 1px solid var(--edge);
		border-radius: var(--round);
		box-shadow: 0 2px 8px rgb(0 0 0 / .25);

		&.active { box-shadow: 0 8px 32px rgb(0 0 0 / .45); }
		&.filling { border: 0; border-radius: 0; }
		&.clear { box-shadow: none; }
		> header { cursor: default; touch-action: none; user-select: none; }
	}
}
.palette {
	width: min(620px, 100vw - 16px);
	max-width: none;
	margin: 8px auto;
	padding: 0;
	border: 1px solid var(--edge);
	border-radius: var(--round);
	background: var(--backdrop-noise, none) 0 0 / var(--noise-size, auto);
	color: inherit;
	backdrop-filter: var(--backdrop, none);

	> article { max-height: min(440px, 100dvh - 16px); overflow: auto; }
	&::backdrop { background: none; }
}
.desk :is(menu[popover], .bar_button, .bar_segments) {
	backdrop-filter: var(--marking, none);
	background-image: var(--marking-noise, none);
	background-size: var(--noise-size);
}
.desk :is(.help_popup, dialog[id*="dialog:chooser"]) {
	backdrop-filter: var(--panel, none);
	background-image: var(--panel-noise, none) !important;
	background-size: var(--noise-size) !important;
}
/* Below the button that opened it, as far as there is room. */
.desk dialog[id*="dialog:chooser"]:modal {
	inset: 0 auto auto 0;
	max-width: min(40rem, 100vw - 16px);
	max-height: calc(100dvh - var(--panel-y) - 8px);
	translate: clamp(8px, var(--panel-x), calc(100vw - 100% - 8px)) var(--panel-y);

	div { align-content: start; }
}
@media (min-width: 700px) { .palette { margin-top: 15dvh; } }
@media print {
	.desk.overlaps { position: static; }
	.desk.overlaps > article { position: static; width: auto !important; height: auto !important; overflow: visible; box-shadow: none; }
}
]]

return M
