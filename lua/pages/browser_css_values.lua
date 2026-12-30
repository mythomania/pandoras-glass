-- Which single words Chromium 158 and Firefox 160 take as the value of each property that pages.properties reads, as they said themselves (data/browsers/words.mjs). One that was asked for and that
-- neither takes is none for a browser either; about any other we don't know. Of values that aren't words, one stands for all of its kind, such as <length>.
--
--   browser_css_values.tested_keywords: Set(String). browser_css_values.accepted_keywords_by_property: by property, Set(String)
local M = {}

local function set(text)
	--: is(text, String)
	--: returns(Set(String))
	local all = {}
	--: is(all, Set(String))
	for one in text:gmatch("%S+") do all[one] = true end
	return all
end

M.tested_keywords = set([[
	auto none normal hidden visible scroll clip collapse separate static relative absolute fixed sticky left right center justify start end top middle bottom baseline sub super text-top
	text-bottom first last both inline-start inline-end match-parent justify-all -webkit-left -webkit-right -webkit-center -webkit-auto -moz-left -moz-right -moz-center block inline
	inline-block list-item flow flow-root run-in contents table inline-table table-row-group table-header-group table-footer-group table-row table-cell table-column table-column-group
	table-caption flex inline-flex grid inline-grid grid-lanes ruby ruby-base ruby-text -webkit-box -webkit-inline-box -webkit-flex -webkit-inline-flex -moz-box -moz-inline-box math
	thin medium thick solid double dashed dotted groove ridge inset outset wavy transparent currentcolor red canvas canvastext linktext -webkit-link -moz-default-color invert xx-small
	x-small small large x-large xx-large xxx-large smaller larger bold bolder lighter italic oblique serif sans-serif monospace cursive fantasy system-ui caption icon menu message-box
	small-caption status-bar small-caps all-small-caps petite-caps all-petite-caps unicase titling-caps uppercase lowercase capitalize full-width full-size-kana math-auto underline
	overline line-through blink spelling-error grammar-error from-font nowrap wrap balance pretty stable avoid pre pre-wrap pre-line break-spaces break-word break-all keep-all anywhere
	loose strict auto-phrase manual ltr rtl embed isolate bidi-override isolate-override plaintext content-box border-box padding-box margin-box fill-box stroke-box view-box disc circle
	square decimal decimal-leading-zero lower-alpha lower-latin upper-alpha upper-latin lower-roman upper-roman lower-greek armenian georgian hebrew lower-armenian upper-armenian
	cjk-decimal cjk-ideographic hiragana katakana disclosure-open disclosure-closed arabic-indic devanagari inside outside show hide open-quote close-quote no-open-quote no-close-quote
	light dark only max-content min-content fit-content stretch -webkit-fill-available -webkit-fit-content -webkit-max-content -webkit-min-content -moz-available -moz-fit-content
	-moz-max-content -moz-min-content intrinsic min-intrinsic cover contain round space repeat repeat-x repeat-y no-repeat local border text horizontal-tb vertical-rl vertical-lr
	sideways-rl sideways-lr lr tb rl lr-tb rl-tb tb-rl mixed upright sideways sideways-right multiply screen overlay darken lighten color-dodge color-burn hard-light soft-light
	difference exclusion hue saturation color luminosity plus-lighter fill scale-down pixelated crisp-edges smooth high-quality -webkit-optimize-contrast -moz-crisp-edges reset button
	textfield checkbox radio searchfield textarea menulist listbox meter progress-bar menulist-button size layout style paint content inline-size ultra-condensed extra-condensed
	condensed semi-condensed semi-expanded expanded extra-expanded ultra-expanded common-ligatures no-common-ligatures discretionary-ligatures historical-ligatures contextual
	no-contextual lining-nums oldstyle-nums proportional-nums tabular-nums diagonal-fractions stacked-fractions ordinal slashed-zero jis78 jis83 jis90 jis04 simplified traditional
	proportional-width preserve-3d flat slice clone inter-word inter-character distribute filled open dot triangle sesame alternate ease linear infinite forwards backwards running
	paused allow-end force-end -webkit-body -webkit-text -webkit-isolate -webkit-plaintext -moz-isolate -moz-none -moz-pre-wrap all each-line hanging under yes no true false 0 foo bar
	<zero> <number> <negative-number> <length> <negative> <percent> <negative-percent> <color> <string>]])

M.accepted_keywords_by_property = {}
--: is(M.accepted_keywords_by_property, Map(String, Set(String)))
local function take(names, words)
	--: is(names, String); is(words, String)
	--: returns()
	local all = set(words)
	for name in names:gmatch("%S+") do M.accepted_keywords_by_property[name] = all end
end
take([[-webkit-animation animation]],
	[[-moz-available -moz-box -moz-center -moz-crisp-edges -moz-default-color -moz-fit-content -moz-inline-box -moz-isolate -moz-left -moz-max-content -moz-min-content -moz-none
	-moz-pre-wrap -moz-right -webkit-auto -webkit-body -webkit-box -webkit-center -webkit-fill-available -webkit-fit-content -webkit-flex -webkit-inline-box -webkit-inline-flex
	-webkit-isolate -webkit-left -webkit-link -webkit-max-content -webkit-min-content -webkit-optimize-contrast -webkit-plaintext -webkit-right -webkit-text 0 <number> <string> <zero>
	absolute all all-petite-caps all-small-caps allow-end alternate anywhere arabic-indic armenian auto auto-phrase avoid backwards balance bar baseline bidi-override blink block bold
	bolder border border-box both bottom break-all break-spaces break-word button canvas canvastext capitalize caption center checkbox circle cjk-decimal cjk-ideographic clip clone
	close-quote collapse color color-burn color-dodge common-ligatures condensed contain content content-box contents contextual cover crisp-edges currentcolor cursive dark darken
	dashed decimal decimal-leading-zero devanagari diagonal-fractions difference disc disclosure-closed disclosure-open discretionary-ligatures distribute dot dotted double each-line
	ease embed end exclusion expanded extra-condensed extra-expanded false fantasy fill fill-box filled first fit-content fixed flat flex flow flow-root foo force-end forwards from-font
	full-size-kana full-width georgian grammar-error grid grid-lanes groove hanging hard-light hebrew hidden hide high-quality hiragana historical-ligatures horizontal-tb hue icon
	infinite inline inline-block inline-end inline-flex inline-grid inline-size inline-start inline-table inset inside inter-character inter-word intrinsic invert isolate
	isolate-override italic jis04 jis78 jis83 jis90 justify justify-all katakana keep-all large larger last layout left light lighten lighter line-through linear lining-nums linktext
	list-item listbox local loose lower-alpha lower-armenian lower-greek lower-latin lower-roman lowercase lr lr-tb ltr luminosity manual margin-box match-parent math math-auto
	max-content medium menu menulist menulist-button message-box meter middle min-content min-intrinsic mixed monospace multiply no no-close-quote no-common-ligatures no-contextual
	no-open-quote no-repeat none normal nowrap oblique oldstyle-nums only open open-quote ordinal outset outside overlay overline padding-box paint paused petite-caps pixelated
	plaintext plus-lighter pre pre-line pre-wrap preserve-3d pretty progress-bar proportional-nums proportional-width radio red relative repeat repeat-x repeat-y reset ridge right rl
	rl-tb round rtl ruby ruby-base ruby-text run-in running sans-serif saturation scale-down screen scroll searchfield semi-condensed semi-expanded separate serif sesame show sideways
	sideways-lr sideways-right sideways-rl simplified size slashed-zero slice small small-caps small-caption smaller smooth soft-light solid space spelling-error square stable
	stacked-fractions start static status-bar sticky stretch strict stroke-box style sub super system-ui table table-caption table-cell table-column table-column-group
	table-footer-group table-header-group table-row table-row-group tabular-nums tb tb-rl text text-bottom text-top textarea textfield thick thin titling-caps top traditional
	transparent triangle true ultra-condensed ultra-expanded under underline unicase upper-alpha upper-armenian upper-latin upper-roman uppercase upright vertical-lr vertical-rl
	view-box visible wavy wrap x-large x-small xx-large xx-small xxx-large yes]])
take([[-webkit-appearance appearance]],
	[[auto button checkbox listbox menulist menulist-button meter none progress-bar radio searchfield textarea textfield]])
take([[-webkit-border-bottom-left-radius -webkit-border-bottom-right-radius -webkit-border-radius -webkit-border-top-left-radius -webkit-border-top-right-radius -webkit-padding-end
	-webkit-padding-start border-bottom-left-radius border-bottom-right-radius border-radius border-top-left-radius border-top-right-radius padding padding-block padding-block-end
	padding-block-start padding-bottom padding-inline padding-inline-end padding-inline-start padding-left padding-right padding-top]],
	[[0 <length> <percent> <zero>]])
take([[-webkit-box-decoration-break box-decoration-break]],
	[[clone slice]])
take([[-webkit-box-shadow -webkit-filter -webkit-transform backdrop-filter background-image border-image-source box-shadow filter list-style-image mask-image rotate text-shadow transform]],
	[[none]])
take([[-webkit-box-sizing box-sizing]],
	[[border-box content-box]])
take([[-webkit-line-clamp]],
	[[<number> none]])
take([[-webkit-margin-after -webkit-margin-before -webkit-margin-end -webkit-margin-start bottom inset left margin margin-block margin-block-end margin-block-start margin-bottom
	margin-inline margin-inline-end margin-inline-start margin-left margin-right margin-top right text-underline-offset top]],
	[[0 <length> <negative-percent> <negative> <percent> <zero> auto]])
take([[-webkit-opacity opacity]],
	[[0 <negative-number> <negative-percent> <number> <percent> <zero>]])
take([[-webkit-text-fill-color background-color border-block-end-color border-block-start-color border-bottom-color border-color border-inline-end-color border-inline-start-color
	border-left-color border-right-color border-top-color color outline-color text-decoration-color]],
	[[-moz-default-color -webkit-link <color> canvas canvastext currentcolor linktext menu red transparent]])
take([[animation-name font-family list-style list-style-type]],
	[[-moz-available -moz-box -moz-center -moz-crisp-edges -moz-default-color -moz-fit-content -moz-inline-box -moz-isolate -moz-left -moz-max-content -moz-min-content -moz-none
	-moz-pre-wrap -moz-right -webkit-auto -webkit-body -webkit-box -webkit-center -webkit-fill-available -webkit-fit-content -webkit-flex -webkit-inline-box -webkit-inline-flex
	-webkit-isolate -webkit-left -webkit-link -webkit-max-content -webkit-min-content -webkit-optimize-contrast -webkit-plaintext -webkit-right -webkit-text <string> absolute all
	all-petite-caps all-small-caps allow-end alternate anywhere arabic-indic armenian auto auto-phrase avoid backwards balance bar baseline bidi-override blink block bold bolder border
	border-box both bottom break-all break-spaces break-word button canvas canvastext capitalize caption center checkbox circle cjk-decimal cjk-ideographic clip clone close-quote
	collapse color color-burn color-dodge common-ligatures condensed contain content content-box contents contextual cover crisp-edges currentcolor cursive dark darken dashed decimal
	decimal-leading-zero devanagari diagonal-fractions difference disc disclosure-closed disclosure-open discretionary-ligatures distribute dot dotted double each-line ease embed end
	exclusion expanded extra-condensed extra-expanded false fantasy fill fill-box filled first fit-content fixed flat flex flow flow-root foo force-end forwards from-font full-size-kana
	full-width georgian grammar-error grid grid-lanes groove hanging hard-light hebrew hidden hide high-quality hiragana historical-ligatures horizontal-tb hue icon infinite inline
	inline-block inline-end inline-flex inline-grid inline-size inline-start inline-table inset inside inter-character inter-word intrinsic invert isolate isolate-override italic jis04
	jis78 jis83 jis90 justify justify-all katakana keep-all large larger last layout left light lighten lighter line-through linear lining-nums linktext list-item listbox local loose
	lower-alpha lower-armenian lower-greek lower-latin lower-roman lowercase lr lr-tb ltr luminosity manual margin-box match-parent math math-auto max-content medium menu menulist
	menulist-button message-box meter middle min-content min-intrinsic mixed monospace multiply no no-close-quote no-common-ligatures no-contextual no-open-quote no-repeat none normal
	nowrap oblique oldstyle-nums only open open-quote ordinal outset outside overlay overline padding-box paint paused petite-caps pixelated plaintext plus-lighter pre pre-line pre-wrap
	preserve-3d pretty progress-bar proportional-nums proportional-width radio red relative repeat repeat-x repeat-y reset ridge right rl rl-tb round rtl ruby ruby-base ruby-text run-in
	running sans-serif saturation scale-down screen scroll searchfield semi-condensed semi-expanded separate serif sesame show sideways sideways-lr sideways-right sideways-rl simplified
	size slashed-zero slice small small-caps small-caption smaller smooth soft-light solid space spelling-error square stable stacked-fractions start static status-bar sticky stretch
	strict stroke-box style sub super system-ui table table-caption table-cell table-column table-column-group table-footer-group table-header-group table-row table-row-group
	tabular-nums tb tb-rl text text-bottom text-top textarea textfield thick thin titling-caps top traditional transparent triangle true ultra-condensed ultra-expanded under underline
	unicase upper-alpha upper-armenian upper-latin upper-roman uppercase upright vertical-lr vertical-rl view-box visible wavy wrap x-large x-small xx-large xx-small xxx-large yes]])
take([[aspect-ratio]],
	[[0 <number> <zero> auto]])
take([[background]],
	[[-moz-default-color -webkit-link 0 <color> <length> <negative-percent> <negative> <percent> <zero> border-box bottom canvas canvastext center content-box currentcolor fixed left
	linktext local menu no-repeat none padding-box red repeat repeat-x repeat-y right round scroll space text top transparent]])
take([[background-blend-mode mix-blend-mode]],
	[[color color-burn color-dodge darken difference exclusion hard-light hue lighten luminosity multiply normal overlay plus-lighter saturation screen soft-light]])
take([[block-size height inline-size min-block-size min-height min-inline-size min-width width]],
	[[-moz-available -moz-fit-content -moz-max-content -moz-min-content -webkit-fill-available -webkit-fit-content -webkit-max-content -webkit-min-content 0 <length> <percent> <zero> auto
	fit-content max-content min-content stretch]])
take([[border border-block border-block-end border-block-start border-bottom border-inline border-inline-end border-inline-start border-left border-right border-top]],
	[[-moz-default-color -webkit-link 0 <color> <length> <zero> canvas canvastext currentcolor dashed dotted double groove hidden inset linktext medium menu none outset red ridge solid
	thick thin transparent]])
take([[border-block-end-style border-block-start-style border-bottom-style border-inline-end-style border-inline-start-style border-left-style border-right-style border-style
	border-top-style]],
	[[dashed dotted double groove hidden inset none outset ridge solid]])
take([[border-block-end-width border-block-start-width border-bottom-width border-inline-end-width border-inline-start-width border-left-width border-right-width border-top-width
	border-width outline-width]],
	[[0 <length> <zero> medium thick thin]])
take([[border-collapse]],
	[[collapse separate]])
take([[border-image]],
	[[0 <number> <percent> <zero> none repeat round space stretch]])
take([[border-spacing]],
	[[0 <length> <zero>]])
take([[caption-side]],
	[[bottom top]])
take([[clear]],
	[[both inline-end inline-start left none right]])
take([[clip]],
	[[auto]])
take([[clip-path]],
	[[border-box content-box fill-box margin-box none padding-box stroke-box view-box]])
take([[color-scheme]],
	[[-moz-available -moz-box -moz-center -moz-crisp-edges -moz-default-color -moz-fit-content -moz-inline-box -moz-isolate -moz-left -moz-max-content -moz-min-content -moz-none
	-moz-pre-wrap -moz-right -webkit-auto -webkit-body -webkit-box -webkit-center -webkit-fill-available -webkit-fit-content -webkit-flex -webkit-inline-box -webkit-inline-flex
	-webkit-isolate -webkit-left -webkit-link -webkit-max-content -webkit-min-content -webkit-optimize-contrast -webkit-plaintext -webkit-right -webkit-text absolute all all-petite-caps
	all-small-caps allow-end alternate anywhere arabic-indic armenian auto auto-phrase avoid backwards balance bar baseline bidi-override blink block bold bolder border border-box both
	bottom break-all break-spaces break-word button canvas canvastext capitalize caption center checkbox circle cjk-decimal cjk-ideographic clip clone close-quote collapse color
	color-burn color-dodge common-ligatures condensed contain content content-box contents contextual cover crisp-edges currentcolor cursive dark darken dashed decimal
	decimal-leading-zero devanagari diagonal-fractions difference disc disclosure-closed disclosure-open discretionary-ligatures distribute dot dotted double each-line ease embed end
	exclusion expanded extra-condensed extra-expanded false fantasy fill fill-box filled first fit-content fixed flat flex flow flow-root foo force-end forwards from-font full-size-kana
	full-width georgian grammar-error grid grid-lanes groove hanging hard-light hebrew hidden hide high-quality hiragana historical-ligatures horizontal-tb hue icon infinite inline
	inline-block inline-end inline-flex inline-grid inline-size inline-start inline-table inset inside inter-character inter-word intrinsic invert isolate isolate-override italic jis04
	jis78 jis83 jis90 justify justify-all katakana keep-all large larger last layout left light lighten lighter line-through linear lining-nums linktext list-item listbox local loose
	lower-alpha lower-armenian lower-greek lower-latin lower-roman lowercase lr lr-tb ltr luminosity manual margin-box match-parent math math-auto max-content medium menu menulist
	menulist-button message-box meter middle min-content min-intrinsic mixed monospace multiply no no-close-quote no-common-ligatures no-contextual no-open-quote no-repeat none normal
	nowrap oblique oldstyle-nums open open-quote ordinal outset outside overlay overline padding-box paint paused petite-caps pixelated plaintext plus-lighter pre pre-line pre-wrap
	preserve-3d pretty progress-bar proportional-nums proportional-width radio red relative repeat repeat-x repeat-y reset ridge right rl rl-tb round rtl ruby ruby-base ruby-text run-in
	running sans-serif saturation scale-down screen scroll searchfield semi-condensed semi-expanded separate serif sesame show sideways sideways-lr sideways-right sideways-rl simplified
	size slashed-zero slice small small-caps small-caption smaller smooth soft-light solid space spelling-error square stable stacked-fractions start static status-bar sticky stretch
	strict stroke-box style sub super system-ui table table-caption table-cell table-column table-column-group table-footer-group table-header-group table-row table-row-group
	tabular-nums tb tb-rl text text-bottom text-top textarea textfield thick thin titling-caps top traditional transparent triangle true ultra-condensed ultra-expanded under underline
	unicase upper-alpha upper-armenian upper-latin upper-roman uppercase upright vertical-lr vertical-rl view-box visible wavy wrap x-large x-small xx-large xx-small xxx-large yes]])
take([[column-count]],
	[[<number> auto]])
take([[column-width]],
	[[0 <length> <zero> auto]])
take([[contain]],
	[[content inline-size layout none paint size strict style]])
take([[content]],
	[[<string> close-quote no-close-quote no-open-quote none normal open-quote]])
take([[content-visibility]],
	[[auto hidden visible]])
take([[direction]],
	[[ltr rtl]])
take([[display]],
	[[-webkit-box -webkit-flex -webkit-inline-box -webkit-inline-flex block contents flex flow flow-root grid inline inline-block inline-flex inline-grid inline-table list-item math none
	ruby ruby-base ruby-text table table-caption table-cell table-column table-column-group table-footer-group table-header-group table-row table-row-group]])
take([[empty-cells]],
	[[hide show]])
take([[float]],
	[[inline-end inline-start left none right]])
take([[font]],
	[[caption icon menu message-box small-caption status-bar]])
take([[font-feature-settings font-variation-settings]],
	[[normal]])
take([[font-kerning]],
	[[auto none normal]])
take([[font-size]],
	[[0 <length> <percent> <zero> large larger math medium small smaller x-large x-small xx-large xx-small xxx-large]])
take([[font-size-adjust]],
	[[0 <number> <zero> from-font none]])
take([[font-stretch]],
	[[<percent> condensed expanded extra-condensed extra-expanded normal semi-condensed semi-expanded ultra-condensed ultra-expanded]])
take([[font-style]],
	[[italic normal oblique]])
take([[font-variant]],
	[[all-petite-caps all-small-caps common-ligatures contextual diagonal-fractions discretionary-ligatures full-width historical-ligatures jis04 jis78 jis83 jis90 lining-nums
	no-common-ligatures no-contextual none normal oldstyle-nums ordinal petite-caps proportional-nums proportional-width ruby simplified slashed-zero small-caps stacked-fractions sub
	super tabular-nums text titling-caps traditional unicase]])
take([[font-variant-caps]],
	[[all-petite-caps all-small-caps normal petite-caps small-caps titling-caps unicase]])
take([[font-variant-east-asian]],
	[[full-width jis04 jis78 jis83 jis90 normal proportional-width ruby simplified traditional]])
take([[font-variant-ligatures]],
	[[common-ligatures contextual discretionary-ligatures historical-ligatures no-common-ligatures no-contextual none normal]])
take([[font-variant-numeric]],
	[[diagonal-fractions lining-nums normal oldstyle-nums ordinal proportional-nums slashed-zero stacked-fractions tabular-nums]])
take([[font-variant-position]],
	[[normal sub super]])
take([[font-weight]],
	[[<number> bold bolder lighter normal]])
take([[hanging-punctuation]],
	[[]])
take([[hyphens]],
	[[auto manual none]])
take([[image-rendering]],
	[[-moz-crisp-edges -webkit-optimize-contrast auto crisp-edges pixelated smooth]])
take([[isolation]],
	[[auto isolate]])
take([[letter-spacing word-spacing]],
	[[0 <length> <negative-percent> <negative> <percent> <zero> normal]])
take([[line-break]],
	[[anywhere auto loose normal strict]])
take([[line-height]],
	[[0 <length> <number> <percent> <zero> normal]])
take([[list-style-position]],
	[[inside outside]])
take([[mask]],
	[[0 <length> <negative-percent> <negative> <percent> <zero> border-box bottom center content-box fill-box left no-repeat none padding-box repeat repeat-x repeat-y right round space
	stroke-box top view-box]])
take([[max-block-size max-height max-inline-size max-width]],
	[[-moz-available -moz-fit-content -moz-max-content -moz-min-content -webkit-fill-available -webkit-fit-content -webkit-max-content -webkit-min-content 0 <length> <percent> <zero>
	fit-content max-content min-content none stretch]])
take([[object-fit]],
	[[contain cover fill none scale-down]])
take([[outline]],
	[[-moz-default-color -webkit-link 0 <color> <length> <zero> auto canvas canvastext currentcolor dashed dotted double groove inset linktext medium menu none outset red ridge solid
	thick thin transparent]])
take([[outline-style]],
	[[auto dashed dotted double groove inset none outset ridge solid]])
take([[overflow overflow-x overflow-y]],
	[[auto clip hidden overlay scroll visible]])
take([[overflow-wrap word-wrap]],
	[[anywhere break-word normal]])
take([[perspective]],
	[[0 <length> <zero> none]])
take([[position]],
	[[absolute fixed relative static sticky]])
take([[quotes]],
	[[auto none]])
take([[scale]],
	[[0 <negative-number> <negative-percent> <number> <percent> <zero> none]])
take([[shape-outside]],
	[[border-box content-box margin-box none padding-box]])
take([[tab-size]],
	[[0 <length> <number> <zero>]])
take([[table-layout]],
	[[auto fixed]])
take([[text-align]],
	[[-moz-center -moz-left -moz-right -webkit-auto -webkit-center -webkit-left -webkit-right center end justify left match-parent right start]])
take([[text-align-last]],
	[[auto center end justify left right start]])
take([[text-decoration]],
	[[-moz-default-color -moz-none -webkit-link 0 <color> <length> <negative-percent> <negative> <percent> <zero> auto blink canvas canvastext currentcolor dashed dotted double from-font
	grammar-error line-through linktext menu none overline red solid spelling-error transparent underline wavy]])
take([[text-decoration-line]],
	[[blink grammar-error line-through none overline spelling-error underline]])
take([[text-decoration-skip-ink]],
	[[all auto none]])
take([[text-decoration-style]],
	[[-moz-none dashed dotted double solid wavy]])
take([[text-decoration-thickness]],
	[[0 <length> <negative-percent> <negative> <percent> <zero> auto from-font]])
take([[text-emphasis-style]],
	[[<string> circle dot filled none open sesame triangle]])
take([[text-indent]],
	[[0 <length> <negative-percent> <negative> <percent> <zero>]])
take([[text-justify]],
	[[auto distribute inter-character inter-word none]])
take([[text-orientation]],
	[[mixed sideways sideways-right upright]])
take([[text-overflow]],
	[[<string> clip]])
take([[text-transform]],
	[[capitalize full-size-kana full-width lowercase math-auto none uppercase]])
take([[text-wrap]],
	[[auto balance nowrap pretty stable wrap]])
take([[translate]],
	[[0 <length> <negative-percent> <negative> <percent> <zero> none]])
take([[unicode-bidi]],
	[[-webkit-isolate -webkit-plaintext bidi-override embed isolate isolate-override normal plaintext]])
take([[vertical-align]],
	[[0 <length> <negative-percent> <negative> <percent> <zero> baseline bottom center first hanging last middle sub super text-bottom text-top top]])
take([[visibility]],
	[[collapse hidden visible]])
take([[white-space]],
	[[break-spaces collapse normal nowrap pre pre-line pre-wrap wrap]])
take([[word-break]],
	[[auto-phrase break-all break-word keep-all normal]])
take([[writing-mode]],
	[[horizontal-tb lr lr-tb rl rl-tb sideways-lr sideways-rl tb tb-rl vertical-lr vertical-rl]])
take([[zoom]],
	[[0 <number> <percent> <zero> normal]])

return M
