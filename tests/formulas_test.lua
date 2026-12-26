-- Formulas: whether each part is where Chromium has it, with the same font (tests/formulas.js), and what is read of TeX, MathML and Word's formulas.
--
-- STIX_TWO_MATH and LIBERTINUS_MATH say where these fonts are, CHROMIUM and BUN where the browser and what drives it are; without them this is skipped. FORMULAS: how many random formulas (100); SEED: the first
-- of them (1). SIZE: that of the letters, in pixels (200). NEAR: how far a part may be off, in em (0.04); with 0 it is said how far they are. KEEP=1 keeps the page of a test that failed, the browser's
-- picture of it and ours.
local support = ...
local display = require("draw.list")
local formulas = require("pages.formulas")
local letters = require("pages.formulas.letters")
local raster = require("draw.raster")
local trees = require("pages.tree")
local utf8 = require("unicode.utf8")

local M = {}
local eq = support.eq

-- So large that it doesn't matter that Chromium rounds what a letter covers up to whole pixels.
local SIZE = support.setting("SIZE", 200)
-- How far the edges of a part may be from where the browser has them, in em. It rounds to 64ths of a pixel, and letters to whole ones, at every step.
local NEAR = support.setting("NEAR", 0.04)

local TEX = {
	"x", "x+y=z", "a-b\\times c", "-a+(-b)", "x^2", "x_i", "x_i^2", "x'", "f''(x)", "x^{y^{z^w}}", "\\frac{a}{b}", "\\frac{a+b}{c-d}", "\\dfrac{1}{2}+\\tfrac{1}{2}", "\\frac{1}{1+\\frac{1}{1+\\frac{1}{x}}}", "\\binom{n}{k}",
	"\\sqrt{x}", "\\sqrt[3]{x+1}", "\\sqrt{\\frac{a}{b}}", "\\sqrt{\\sqrt{\\sqrt{x}}}", "\\sum_{i=1}^{n} i", "\\int_0^\\infty e^{-x^2}\\,dx", "\\prod_{p}\\frac{1}{1-p^{-s}}", "\\lim_{x\\to 0}\\frac{\\sin x}{x}", "\\max_{x\\in A} f(x)",
	"\\oint\\limits_C F", "\\left(\\frac{a}{b}\\right)^2", "\\left[\\sum_{i} x_i\\right]", "\\left\\{\\frac{\\frac{a}{b}}{\\frac{c}{d}}\\right\\}", "\\left.\\frac{df}{dx}\\right|_{x=0}", "\\left\\langle a\\middle|b\\right\\rangle",
	"\\bigl(\\Bigl(\\biggl(\\Biggl(x\\Biggr)\\biggr)\\Bigr)\\bigr)", "|x|", "\\|x\\|", "\\hat{x}+\\bar{y}+\\tilde z+\\vec{v}+\\dot a+\\ddot b", "\\widehat{abc}", "\\overline{a+b}", "\\underline{a+b}", "\\overbrace{a+b+c}^{n}", "\\underbrace{a+b+c}_{n}",
	"\\overrightarrow{AB}", "\\begin{matrix}a&b\\\\c&d\\end{matrix}", "\\begin{pmatrix}1&0\\\\0&1\\end{pmatrix}", "\\begin{vmatrix}a&b\\\\c&d\\end{vmatrix}", "f(x)=\\begin{cases}1&\\text{if }x>0\\\\0&\\text{otherwise}\\end{cases}",
	"\\begin{aligned}a&=b+c\\\\&=d\\end{aligned}", "\\begin{array}{l|r}a&b\\\\\\hline ccc&ddd\\end{array}", "\\begin{gathered}a\\\\b+c\\end{gathered}", "\\mathbb{R}^n\\to\\mathcal{L}", "\\mathbf{x}\\cdot\\mathfrak{g}", "\\mathrm{d}x", "\\mathsf{ab}\\mathtt{cd}",
	"\\operatorname{foo}(x)", "\\alpha\\beta\\Gamma\\Delta", "a\\quad b\\,c\\;d", "\\text{if and only if}", "A\\xrightarrow[below]{above}B", "\\overset{!}{=}", "\\underset{x}{y}", "a\\equiv b\\pmod{n}", "\\nabla\\times\\mathbf{E}=-\\frac{\\partial\\mathbf{B}}{\\partial t}",
	"\\iint_D f\\,dA", "\\bigcup_{i\\in I}A_i\\subseteq B", "\\sum_{\\substack{i<n\\\\j<m}}a_{ij}", "x\\mapsto x^2, y", "3.14 \\cdot 10^{-3}", "\\neg p\\lor q\\Rightarrow r", "\\left\\lfloor\\frac{x}{2}\\right\\rfloor", "\\boxed{E=mc^2}",
	"\\overrightarrow{ABCDEFG}", "x\\xRightarrow{defghij}y", "\\widetilde{abcd}", "\\int_0^1\\!\\!f",
	"\\begin{pmatrix}a\\\\b\\\\c\\\\d\\\\e\\\\f\\\\g\\\\h\\end{pmatrix}", "\\sqrt{\\begin{matrix}a\\\\b\\\\c\\\\d\\\\e\\\\f\\end{matrix}}", "\\phantom{x}y\\vphantom{\\frac{a}{b}}", "a \\over b", "{}_a^b X", "\\scriptstyle a+b", "\\smallmatrix",
}
TEX[#TEX] = "\\begin{smallmatrix}a&b\\\\c&d\\end{smallmatrix}"

-- What TeX doesn't make.
local MATHML = {
	"<math><mmultiscripts><mi>X</mi><mi>a</mi><mi>b</mi><mprescripts/><mi>c</mi><mi>d</mi></mmultiscripts></math>", "<math><mpadded width='3em' height='1em' depth='0.5em' lspace='0.3em' voffset='0.2em'><mi>x</mi></mpadded><mi>y</mi></math>",
	"<math><mfrac linethickness='5px'><mi>a</mi><mi>b</mi></mfrac></math>", "<math><mrow><mo>(</mo><mfrac><mi>a</mi><mi>b</mi></mfrac><mo>)</mo></mrow></math>", "<math><mstyle scriptlevel='2'><mi>x</mi></mstyle><mi mathsize='150%'>y</mi></math>",
	"<math><msup><mi>a</mi></msup><mi>b</mi></math>", "<math><merror><mi>x</mi></merror></math>", "<math><mrow><mo>+</mo><mn>1</mn></mrow><mo>=</mo><mover><mo>=</mo><mi>d</mi></mover><mi>x</mi></math>",
	"<math><munder><mo>→</mo><mrow><mi>a</mi><mi>b</mi><mi>c</mi><mi>d</mi></mrow></munder></math>", "<math><mrow><mo stretchy='true'>↑</mo><mfrac><mi>a</mi><mfrac><mi>a</mi><mi>b</mi></mfrac></mfrac></mrow></math>",
	"<math><mtable columnalign='left right'><mtr><mtd><mi>a</mi></mtd><mtd><mi>b</mi></mtd></mtr></mtable></math>", "<math><mi>sin</mi><mspace width='1em' height='1em' depth='1em'/><ms>s</ms></math>",
	"<math><semantics><mi>x</mi><annotation>no</annotation></semantics></math>", "<math><mo lspace='1em' rspace='50%'>+</mo><mi>x</mi></math>",
}

-- Always the same after the same seed (Park and Miller's).
local drawn = 1
local function random(n)
	drawn = drawn * 48271 % 2147483647
	return math.floor(drawn / 2147483647 * n) + 1
end

local LEAVES = { "x", "y", "a", "n", "12", "\\alpha", "\\Omega", "f", "\\infty", "+", "=", "-", "\\times", ",", "\\leq", "\\to", "\\sin", "\\partial", "\\mathbb{Z}", "(", ")", "|" }
local MADE = { "\\frac{%s}{%s}", "{%s}^{%s}", "{%s}_{%s}", "\\sqrt{%s %s}", "\\left(%s,%s\\right)", "\\sum_{%s}^{%s}", "\\int_{%s}^{%s}", "\\overline{%s}%s", "\\sqrt[%s]{%s}", "\\hat{%s}%s", "\\lim_{%s}%s", "\\begin{bmatrix}%s&%s\\end{bmatrix}",
	"\\underbrace{%s}_{%s}", "\\binom{%s}{%s}", "%s %s", "\\left|%s\\right|_{%s}", "\\dfrac{%s}{%s}", "\\begin{cases}%s\\\\%s\\end{cases}", "x_{%s}^{%s}", "\\prod\\nolimits_{%s}^{%s}" }
local function invented(deep)
	if deep == 0 or random(4) == 1 then
		local out = {}
		for i = 1, random(3) do out[i] = LEAVES[random(#LEAVES)] end
		return table.concat(out, " ")
	end
	return (MADE[random(#MADE)]:format(invented(deep - 1), invented(deep - 1)))
end

local function escaped(text) return (text:gsub("[&<\"]", { ["&"] = "&amp;", ["<"] = "&lt;", ["\""] = "&quot;" })) end
-- A slanted letter is written as such: Chromium draws "f" as 𝑓, but takes the height and depth of the upright one for it.
local function written(node)
	if node.is == "text" then
		local parent, text = node.parent, node.text
		local cps = utf8.decode(text)
		if parent.name == "mi" and #cps == 1 and not parent.attributes.mathvariant then text = utf8.char(letters.styled(cps[1], "italic")) end
		return escaped(text)
	end
	local out, names = { "<", node.name }, {}
	for name in pairs(node.attributes) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do out[#out + 1] = (' %s="%s"'):format(name, escaped(node.attributes[name])) end
	out[#out + 1] = ">"
	for _, one in ipairs(node.nodes) do out[#out + 1] = written(one) end
	out[#out + 1] = "</" .. node.name .. ">"
	return table.concat(out)
end

local function program(variable, ...)
	return support.program(variable, ...) or support.skip(("there is no %s (%s says where it is)"):format((...), variable))
end

local function fonts_of(path)
	local all = support.fonts()
	local list = all.list({ assert(all.face(path)) })
	return function() return list end
end

local function picture_of(laid, w, h, x, y)
	local surface, list = raster.new(support.memory, w, h), display.new()
	list:fill(0, 0, w, h, 0xFFFFFFFF)
	laid.draw(list, x, y, 0xFF000000)
	return surface, list
end

-- cases: { source, element }. spare: how many of them may have a fence of the next size.
local compare
function compare(cases, variable, size, spare)
	local font, bun, chromium = support.program(variable), program("BUN", "bun"), program("CHROMIUM", "chromium", "chromium-browser")
	if not font then support.skip(variable .. " doesn't say where the font is (tests/servers)") end
	local fonts, directory = fonts_of(font), support.directory()
	local page = { ("<!DOCTYPE html><meta charset=utf-8><style>@font-face { font-family: Formulas; src: url(font) } body { margin: 10px; font: %fpx Formulas } math { font-family: Formulas } p { margin: 10px 0; white-space: nowrap; width: 100000px }"):format(size),
		"span { display: inline-block }</style>" }
	for _, one in ipairs(cases) do page[#page + 1] = "<p><span></span>" .. written(one.element) .. "</p>" end
	local keeps = support.setting("KEEP", 0) ~= 0
	if keeps then directory.write("wanted", "picture") end
	directory.write("page.html", table.concat(page, "\n"))
	local ok, printed = support.run(support.LONGEST, bun, support.root .. "/tests/formulas.js", chromium, directory.path, font)
	if not ok then error("Chromium didn't work: " .. printed, 0) end
	local there = {}
	for line in directory.read("out"):gmatch("[^\n]+") do
		local n, k, x, y, w, h = line:match("(%d+)\t(%d+)\t(%S+)\t(%S+)\t(%S+)\t(%S+)")
		there[n .. " " .. k] = { tonumber(x), tonumber(y), tonumber(w), tonumber(h) }
	end
	local wrong, wrong_cases, count, most = {}, {}, 0, 0
	local y, list = 10, display.new()
	for n, one in ipairs(cases) do
		local numbers = { [one.element] = 1 }
		for k, element in ipairs(trees.all(one.element)) do numbers[element] = k + 1 end
		local laid = formulas.laid(one.element, { fonts = fonts, size = size })
		local off, what = 0, ""
		for _, place in ipairs(laid.places) do
			local got = there[n .. " " .. numbers[place.element]]
			-- Chromium makes no boxes for what is in a table's cell but not its content, and says nothing of an empty one's place.
			if got and place.element.name ~= "mspace" then
				local want = { place.x, place.y - place.ascent, place.w, place.ascent + place.descent }
				count = count + 1
				for i, name in ipairs({ "x", "y", "width", "height" }) do
					local by = math.abs(want[i] - got[i]) / size
					if by > off then off, what = by, ("<%s> %s: %s %.2f, in Chromium %.2f"):format(place.element.name, trees.words(place.element):sub(1, 20), name, want[i], got[i]) end
				end
			end
		end
		most = math.max(most, off)
		if off > NEAR then wrong_cases[#wrong_cases + 1] = one end
		if off > NEAR then wrong[#wrong + 1] = ("%s: off by %.3f em: %s"):format(one.source, off, what) end
		y = y + laid.ascent
		laid.draw(list, 10, math.floor(y), 0xFF000000)
		y = y + laid.descent + 10
	end
	if keeps and #wrong > 0 then
		local w, h = 50 * size, math.ceil(y)
		local surface = raster.new(support.memory, w, h)
		raster.fill(surface, 0, 0, w, h, 0xFFFFFFFF)
		list:replay(surface, 0, 0, 1, support.glyphs())
		local out = {}
		for i = 0, w * h - 1 do
			local pixel = surface.px:get(i)
			out[i + 1] = string.char(math.floor(pixel / 65536) % 256, math.floor(pixel / 256) % 256, pixel % 256)
		end
		directory.write("ours.ppm", ("P6 %d %d 255\n"):format(w, h) .. table.concat(out))
	else directory.remove() end
	if #wrong == 0 then return end
	-- Where a fence has to be just as large as one of its sizes in the font, rounding makes it the next one, but seldom at every size.
	if size == SIZE and #wrong <= #cases / 10 and NEAR > 0 then
		compare(wrong_cases, variable, SIZE * 0.93, spare)
		return
	elseif size == SIZE * 0.93 then
		compare(wrong_cases, variable, SIZE * 1.07, spare)
		return
	elseif #wrong <= spare and most < 0.3 then return end
	error(("%d of %d formulas aren't where Chromium has them, the farthest of their %d parts off by %.4f em%s:\n%s"):format(#wrong, #cases, count, most, keeps and ", see " .. directory.path or "", table.concat(wrong, "\n")), 0)
end

local function all_cases()
	local cases = {}
	for _, is_display in ipairs({ true, false }) do
		for _, source in ipairs(TEX) do
			local element = assert(formulas.read(source, "TeX", is_display))
			-- In a line, so that its baseline can be seen.
			element.attributes.display = nil
			if is_display then element.attributes.displaystyle = "true" end
			cases[#cases + 1] = { source = source .. (is_display and "" or " (in a line)"), element = element }
		end
	end
	for _, source in ipairs(MATHML) do cases[#cases + 1] = { source = source, element = assert(formulas.read(source, "MathML")) } end
	return cases
end

function M.formulas_are_where_chromium_has_them() compare(all_cases(), "STIX_TWO_MATH", SIZE, 0) end
function M.so_with_another_font() compare(all_cases(), "LIBERTINUS_MATH", SIZE, 0) end

function M.random_formulas_are_where_chromium_has_them()
	local first, cases = support.setting("SEED", 1), {}
	for seed = first, first + support.setting("FORMULAS", 100) - 1 do
		drawn = (seed * 7919 + 1) % 2147483647
		local source = invented(3)
		local element, why = formulas.read(source, "TeX", true)
		if not element then error(("SEED=%d %s: %s"):format(seed, source, why), 0) end
		element.attributes.display, element.attributes.displaystyle = nil, "true"
		cases[#cases + 1] = { source = ("SEED=%d %s"):format(seed, source), element = element }
	end
	compare(cases, "STIX_TWO_MATH", SIZE, math.max(2, #cases * 0.01))
end

-- Our fonts of the interface have no MATH table.
local function plain_fonts() return fonts_of(support.BUNDLED) end
local function reads(source, notation)
	local element, why = formulas.read(source, notation, true)
	return element and written(element) or "not read: " .. (why or "")
end

function M.what_is_not_known_is_named()
	for source, why in pairs({ ["\\foo"] = "\\foo", ["a+\\begin{foo}b\\end{foo}"] = "\\begin{foo}", ["\\color{red}x"] = "\\color", ["\\newcommand{\\a}{b}"] = "\\newcommand", ["\\frac{a}"] = "\\frac without what belongs to it", ["{a"] = "a { without }",
		["a}"] = "a } without {", ["x^2^3"] = "two superscripts of the same thing", ["x_1_2"] = "two subscripts of the same thing", ["\\left(a"] = "\\left without \\right", ["\\right)"] = "\\right", ["\\sqrt[3"] = "\\sqrt[ without ]",
		["\\begin{matrix}a"] = "\\begin{matrix} without its \\end", ["a & b"] = "&", ["$x$"] = "$", ["#1"] = "#", [("{"):rep(5000)] = "more than 60 groups inside each other", [("x^{"):rep(5000)] = "more than 60 groups inside each other" }) do
		eq(reads(source, "TeX"), "not read: " .. why, source:sub(1, 40))
	end
	eq(reads("<p>x</p>", "MathML"), "not read: there is no <math> in it")
	eq(reads("<math>" .. ("<mrow>"):rep(5000), "MathML"), "not read: too much is in one another")
end

function M.tex_becomes_mathml()
	local function inside(source) return (reads(source, "TeX"):match("^<math display=\"block\"><semantics><mrow>(.*)</mrow><annotation encoding=\"application/x%-tex\">")) end
	eq(inside("\\frac{a}{2}"), "<mfrac><mi>𝑎</mi><mn>2</mn></mfrac>")
	eq(inside(""), "")
	assert(reads("a<b", "TeX"):find("<annotation encoding=\"application/x-tex\">a&lt;b</annotation>", 1, true))
end

function M.what_is_not_laid_out_is_named()
	local function outside(source, notation)
		local out = {}
		for i, one in ipairs(formulas.outside(assert(formulas.read(source, notation)))) do out[i] = one.what end
		table.sort(out)
		return table.concat(out, ", ")
	end
	eq(outside("<math><mfenced><mi>x</mi></mfenced></math>", "MathML"), "<mfenced> in a formula")
	eq(outside("<math dir=rtl display=foo><mi class=a onclick=x mathvariant=zz style='color: red'>x</mi></math>", "MathML"), "<math dir=\"rtl\">, <math display=\"foo\">, <mi mathvariant=\"zz\">, <mi onclick=\"x\">, <mi style=\"color: red\">")
	eq(outside("<math><mtable><mtr><mtd rowspan=2><mi>a</mi></mtd></mtr></mtable></math>", "MathML"), "<mtd rowspan=\"2\">")
	-- What this makes itself is all laid out.
	for _, source in ipairs(TEX) do eq(outside(source, "TeX"), "", source) end
	for _, source in ipairs(MATHML) do eq(outside(source, "MathML"), "", source) end
end

function M.words_for_those_who_do_not_see_it()
	local options = { fonts = plain_fonts(), size = 20 }
	eq(formulas.laid(assert(formulas.read("\\frac{a}{b}", "TeX")), options).text, "\\frac{a}{b}")
	eq(formulas.laid(assert(formulas.read("<math alttext='a over b'><mfrac><mi>a</mi><mi>b</mi></mfrac></math>", "MathML")), options).text, "a over b")
	eq(formulas.laid(assert(formulas.read("<math><mi>x</mi><mo>=</mo><msqrt><mn>2</mn></msqrt></math>", "MathML")), options).text, "x = 2")
end

function M.a_font_without_a_table_for_formulas()
	local fonts = plain_fonts()
	local function laid(source) return formulas.laid(assert(formulas.read(source, "TeX", true)), { fonts = fonts, size = 20 }) end
	for _, source in ipairs(TEX) do
		local one = laid(source)
		assert(one.w > 0 and one.ascent + one.descent > 0 and one.w < 1000 and one.ascent + one.descent < 1000, source)
		local surface, list = picture_of(one, math.ceil(one.w) + 4, math.ceil(one.ascent + one.descent) + 4, 2, 2 + math.ceil(one.ascent))
		raster.fill(surface, 0, 0, surface.w, surface.h, 0xFFFFFFFF)
		list:replay(surface, 0, 0, 1, support.glyphs())
		local dark = 0
		for i = 0, surface.stride * surface.h - 1 do if surface.px:get(i) % 256 < 128 then dark = dark + 1 end end
		assert(dark > 0, "nothing is drawn of " .. source)
	end
	local low, high = laid("\\left(x\\right)"), laid("\\left(\\frac{\\frac{a}{b}}{\\frac{c}{d}}\\right)")
	local function fence(one)
		for _, place in ipairs(one.places) do if place.element.name == "mo" then return place.ascent + place.descent end end
	end
	assert(fence(high) > 2 * fence(low), "the fence doesn't grow")
end

function M.formulas_of_word()
	local function read(inside) return reads("<m:oMath xmlns:m='http://schemas.openxmlformats.org/officeDocument/2006/math'>" .. inside .. "</m:oMath>", "Office") end
	local function math(inside) return "<math display=\"block\"><mrow>" .. inside .. "</mrow></math>" end
	local function run(text) return "<m:r><m:t>" .. text .. "</m:t></m:r>" end
	eq(read("<m:f><m:num>" .. run("a") .. "</m:num><m:den>" .. run("2") .. "</m:den></m:f>"), math("<mfrac><mi>𝑎</mi><mn>2</mn></mfrac>"))
	eq(read("<m:sSup><m:e>" .. run("x") .. "</m:e><m:sup>" .. run("2") .. "</m:sup></m:sSup>"), math("<msup><mi>𝑥</mi><mn>2</mn></msup>"))
	eq(read("<m:rad><m:radPr><m:degHide m:val='1'/></m:radPr><m:deg/><m:e>" .. run("x") .. "</m:e></m:rad>"), math("<msqrt><mi>𝑥</mi></msqrt>"))
	local limits = "<m:sub>" .. run("0") .. "</m:sub><m:sup>" .. run("n") .. "</m:sup><m:e>" .. run("i") .. "</m:e></m:nary>"
	eq(read("<m:nary><m:naryPr><m:chr m:val='∑'/></m:naryPr>" .. limits), math("<mrow><munderover><mo movablelimits=\"false\">∑</mo><mn>0</mn><mi>𝑛</mi></munderover><mi>𝑖</mi></mrow>"))
	eq(read("<m:nary>" .. limits), math("<mrow><msubsup><mo>∫</mo><mn>0</mn><mi>𝑛</mi></msubsup><mi>𝑖</mi></mrow>"))
	eq(read("<m:foo/>"), "not read: <m:foo>")
end

return M
