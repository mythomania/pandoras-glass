-- What the tokens of HTML make: the tree, as the standard's "tree construction" has it (13.2.6), in a browser that runs no scripts. The names of the methods are those of its
-- insertion modes, and what they do is in its order.
--
--   build.page(source) -> Page, contents. contents: what is in its templates, which aren't in the tree: for a template an element that holds it
--   build.piece(source, context) -> an "html" element that holds what the source is inside of the element `context`, which stays as it is, and contents
--
-- What is not in the standard, for pages made to break whoever reads them:
--   DEEPEST: as in Chromium: an element that is deeper goes beside the one that it would be in.
--   FURTHEST: with more open elements than this, a further one closes the last. Where it goes is the same, as that is too deep anyway.
--   MOST_FORMATS, and the formats opened again in a whole page (`budget`): "<b a=1><b a=2>…<p>x<p>x…" makes each paragraph repeat all of them.
local tree = require("pages.tree")
local tokens = require("pages.html_tokens")

local M = {}

local DEEPEST, FURTHEST, MOST_FORMATS = 512, 1024, 512
M.DEEPEST = DEEPEST

--: Mode = OneOf("initial", "before html", "before head", "in head", "in head noscript", "after head", "in body", "text", "in table", "in caption", "in column group", "in table body", "in row", "in cell", "in template", "after body", "in frameset", "after frameset", "after after body", "after after frameset")
--: Language = OneOf("html", "svg", "math")
-- element: nil for a marker. key: the same for those with the same name and attributes.
--: Format = { element = Optional(tree.Element), name = String, key = String }

local function format_of(element, name, key)
	--: is(element, Optional(tree.Element)); is(name, String); is(key, String)
	return { element = element, name = name, key = key }
end
--: is_function(format_of, { Optional(tree.Element), String, String }, { Format })

local function set(text)
	--: is(text, String)
	local all = {}
	--: is(all, Set(String))
	for one in text:gmatch("%S+") do all[one] = true end
	return all
end
--: is_function(set, { String }, { Set(String) })

-- From small letters to how it's written.
local function spelled(text)
	--: is(text, String)
	local all = {}
	--: is(all, Map(String, String))
	for one in text:gmatch("%S+") do all[one:lower()] = one end
	return all
end
--: is_function(spelled, { String }, { Map(String, String) })

local SPECIAL = set("address applet area article aside base basefont bgsound blockquote body br button caption center col colgroup dd details dir div dl dt embed fieldset figcaption figure footer form frame frameset h1 h2 h3 h4 h5 h6 head header hgroup hr html iframe img input keygen li link listing main marquee menu meta nav noembed noframes noscript object ol p param plaintext pre script search section select source style summary table tbody td template textarea tfoot th thead title tr track ul wbr xmp")
local SPECIAL_FOREIGN = { html = set(""), math = set("mi mo mn ms mtext annotation-xml"), svg = set("foreignObject desc title") }
--: is(SPECIAL_FOREIGN, Map(String, Set(String)))
local IN_SCOPE = set("applet caption html table td th marquee object select template")
local IN_LIST = set("applet caption html table td th marquee object select template ol ul")
local IN_BUTTON = set("applet caption html table td th marquee object select template button")
local IN_TABLE = set("html table template")
local IMPLIED = set("dd dt li optgroup option p rb rp rt rtc")
local IMPLIED_ALL = set("dd dt li optgroup option p rb rp rt rtc caption colgroup tbody td tfoot th thead tr")
local HEADINGS = set("h1 h2 h3 h4 h5 h6")
local TABLE_PARTS = set("table tbody tfoot thead tr")
-- What the insertion modes need to stay open.
local KEPT = set("html head body frameset table tbody tfoot thead tr td th caption colgroup template select applet marquee object")

local IN_HEAD = set("base basefont bgsound link meta noframes script style template title")
local BLOCKS = set("address article aside blockquote center details dialog dir div dl fieldset figcaption figure footer header hgroup main menu nav ol p search section summary ul")
local BLOCK_ENDS = set("address article aside blockquote button center details dialog dir div dl fieldset figcaption figure footer header hgroup listing main menu nav ol pre search section select summary ul")
local FORMATS = set("a b big code em font i nobr s small strike strong tt u")
local TABLE_STARTS = set("caption col colgroup tbody td tfoot th thead tr")
local ONLY_IN_TABLES = set("caption col colgroup frame head tbody td tfoot th thead tr")

local BREAKS_OUT = set("b big blockquote body br center code dd div dl dt em embed h1 h2 h3 h4 h5 h6 head hr i img li listing menu meta nobr ol p pre ruby s small span strong strike sub sup table tt u ul var")
local SVG_NAMES = spelled("altGlyph altGlyphDef altGlyphItem animateColor animateMotion animateTransform clipPath feBlend feColorMatrix feComponentTransfer feComposite feConvolveMatrix feDiffuseLighting feDisplacementMap feDistantLight feDropShadow feFlood feFuncA feFuncB feFuncG feFuncR feGaussianBlur feImage feMerge feMergeNode feMorphology feOffset fePointLight feSpecularLighting feSpotLight feTile feTurbulence foreignObject glyphRef linearGradient radialGradient textPath")
local SVG_ATTRIBUTES = spelled("attributeName attributeType baseFrequency baseProfile calcMode clipPathUnits diffuseConstant edgeMode filterUnits glyphRef gradientTransform gradientUnits kernelMatrix kernelUnitLength keyPoints keySplines keyTimes lengthAdjust limitingConeAngle markerHeight markerUnits markerWidth maskContentUnits maskUnits numOctaves pathLength patternContentUnits patternTransform patternUnits pointsAtX pointsAtY pointsAtZ preserveAlpha preserveAspectRatio primitiveUnits refX refY repeatCount repeatDur requiredExtensions requiredFeatures specularConstant specularExponent spreadMethod startOffset stdDeviation stitchTiles surfaceScale systemLanguage tableValues targetX targetY textLength viewBox viewTarget xChannelSelector yChannelSelector zoomAndPan")
local MATH_ATTRIBUTES = spelled("definitionURL")

-- 13.2.6.4.1, in small letters.
local QUIRKY = { "+//silmaril//dtd html pro v0r11 19970101//", "-//as//dtd html 3.0 aswedit + extensions//", "-//advasoft ltd//dtd html 3.0 aswedit + extensions//", "-//ietf//dtd html 2.0 level 1//",
	"-//ietf//dtd html 2.0 level 2//", "-//ietf//dtd html 2.0 strict level 1//", "-//ietf//dtd html 2.0 strict level 2//", "-//ietf//dtd html 2.0 strict//", "-//ietf//dtd html 2.0//",
	"-//ietf//dtd html 2.1e//", "-//ietf//dtd html 3.0//", "-//ietf//dtd html 3.2 final//", "-//ietf//dtd html 3.2//", "-//ietf//dtd html 3//", "-//ietf//dtd html level 0//",
	"-//ietf//dtd html level 1//", "-//ietf//dtd html level 2//", "-//ietf//dtd html level 3//", "-//ietf//dtd html strict level 0//", "-//ietf//dtd html strict level 1//",
	"-//ietf//dtd html strict level 2//", "-//ietf//dtd html strict level 3//", "-//ietf//dtd html strict//", "-//ietf//dtd html//", "-//metrius//dtd metrius presentational//",
	"-//microsoft//dtd internet explorer 2.0 html strict//", "-//microsoft//dtd internet explorer 2.0 html//", "-//microsoft//dtd internet explorer 2.0 tables//",
	"-//microsoft//dtd internet explorer 3.0 html strict//", "-//microsoft//dtd internet explorer 3.0 html//", "-//microsoft//dtd internet explorer 3.0 tables//",
	"-//netscape comm. corp.//dtd html//", "-//netscape comm. corp.//dtd strict html//", "-//o'reilly and associates//dtd html 2.0//", "-//o'reilly and associates//dtd html extended 1.0//",
	"-//o'reilly and associates//dtd html extended relaxed 1.0//", "-//sq//dtd html 2.0 hotmetal + extensions//", "-//softquad software//dtd hotmetal pro 6.0::19990601::extensions to html 4.0//",
	"-//softquad//dtd hotmetal pro 4.0::19971010::extensions to html 4.0//", "-//spyglass//dtd html 2.0 extended//", "-//sun microsystems corp.//dtd hotjava html//",
	"-//sun microsystems corp.//dtd hotjava strict html//", "-//w3c//dtd html 3 1995-03-24//", "-//w3c//dtd html 3.2 draft//", "-//w3c//dtd html 3.2 final//", "-//w3c//dtd html 3.2//",
	"-//w3c//dtd html 3.2s draft//", "-//w3c//dtd html 4.0 frameset//", "-//w3c//dtd html 4.0 transitional//", "-//w3c//dtd html experimental 19960712//",
	"-//w3c//dtd html experimental 970421//", "-//w3c//dtd w3 html//", "-//w3o//dtd w3 html 3.0//", "-//webtechs//dtd mozilla html 2.0//", "-//webtechs//dtd mozilla html//" }

local function begins_with_any(text, all)
	--: is(text, String); is(all, List(String))
	for _, beginning in ipairs(all) do
		if text:sub(1, #beginning) == beginning then return true end
	end
	return false
end
--: is_function(begins_with_any, { String, List(String) }, { Boolean })

local function quirks_of(name, public, system, has_system, is_broken)
	--: is(name, String); is(public, String); is(system, String); is(has_system, Boolean); is(is_broken, Boolean)
	public, system = public:lower(), system:lower()
	if is_broken or name ~= "html" or public == "-//w3o//dtd w3 html strict 3.0//en//" or public == "-/w3c/dtd html 4.0 transitional/en" or public == "html"
		or system == "http://www.ibm.com/data/dtd/v11/ibmxhtml1-transitional.dtd" or begins_with_any(public, QUIRKY) then return "quirks" end
	if begins_with_any(public, { "-//w3c//dtd html 4.01 frameset//", "-//w3c//dtd html 4.01 transitional//" }) then return has_system and system ~= "" and "limited" or "quirks" end
	if begins_with_any(public, { "-//w3c//dtd xhtml 1.0 frameset//", "-//w3c//dtd xhtml 1.0 transitional//" }) then return "limited" end
	return "no"
end
--: is_function(quirks_of, { String, String, String, Boolean, Boolean }, { OneOf("no", "limited", "quirks") })

local function nothing()
	local none = {}
	--: is(none, Map(String, String))
	return none
end

local function copied(attributes)
	--: is(attributes, Map(String, String))
	local all = nothing()
	for name, value in pairs(attributes) do all[name] = value end
	return all
end
--: is_function(copied, { Map(String, String) }, { Map(String, String) })

local Builder = {}
Builder.__index = Builder

local function builder(source)
	--: is(source, String)
	local self = setmetatable({ tokens = tokens.new(source), mode = "initial", after_text = "in body", stack = {}, open = {}, open_foreign = {}, is_open = {}, formats = {}, is_format = {}, modes = {}, contents = {},
		parts = {}, head = nil, form = nil, context = nil, quirks = "quirks", is_frameset_ok = true, is_fostering = false, skips_newline = false, budget = 100000 + #source / 4 }, Builder)
	--: is(self.mode, Mode)
	--: is(self.after_text, Mode)
	--: is(self.stack, List(tree.Element))
	-- How many are open with a name, of HTML and of the others; those of the others in small letters.
	--: is(self.open, Map(String, Number)); is(self.open_foreign, Map(String, Number))
	--: is(self.is_open, Map(tree.Element, Boolean))
	--: is(self.formats, List(Format))
	--: is(self.is_format, Map(tree.Element, Boolean))
	--: is(self.modes, List(Mode))
	--: is(self.contents, Map(tree.Element, tree.Element))
	-- Texts that were added to, until the end.
	--: is(self.parts, Map(tree.Text, List(String)))
	--: is(self.head, Optional(tree.Element))
	--: is(self.form, Optional(tree.Element))
	--: is(self.context, Optional(tree.Element))
	--: is(self.quirks, OneOf("no", "limited", "quirks"))
	return self
end

-- The open elements.

function Builder:current()
	local last = self.stack[#self.stack]
	return last or error("html: nothing is open")
end
--: is_function(Builder.current, { Builder }, { tree.Element })

function Builder:is_at(name)
	--: is(name, String)
	local current = self:current()
	return current.kind == "html" and current.name == name
end
--: is_function(Builder.is_at, { Builder, String }, { Boolean })

function Builder:count(element, change)
	--: is(element, tree.Element); is(change, Number)
	if element.kind == "html" then self.open[element.name] = (self.open[element.name] or 0) + change else
		local name = element.name:lower()
		self.open_foreign[name] = (self.open_foreign[name] or 0) + change
	end
	self.is_open[element] = change > 0 or nil
end

function Builder:push(element)
	--: is(element, tree.Element)
	self.stack[#self.stack + 1] = element
	self:count(element, 1)
end

function Builder:pop()
	local last = table.remove(self.stack)
	if last then self:count(last, -1) end
end

-- Whether what is read is in a template.
function Builder:is_in_template()
	return self:is_there("template") or self.context ~= nil and self.context.kind == "html" and self.context.name == "template"
end
--: is_function(Builder.is_in_template, { Builder }, { Boolean })

-- Where it is among the open ones; 0 if it isn't.
function Builder:position(element)
	--: is(element, tree.Element)
	if not self.is_open[element] then return 0 end
	for i = #self.stack, 1, -1 do
		if self.stack[i] == element then return i end
	end
	return 0
end
--: is_function(Builder.position, { Builder, tree.Element }, { Number })

function Builder:drop(element)
	--: is(element, tree.Element)
	local at = self:position(element)
	if at > 0 then
		table.remove(self.stack, at)
		self:count(element, -1)
	end
end

function Builder:is_there(name)
	--: is(name, String)
	return (self.open[name] or 0) > 0
end
--: is_function(Builder.is_there, { Builder, String }, { Boolean })

-- Up to an element with this name, or one of the headings for "h".
function Builder:pop_to(name)
	--: is(name, String)
	while #self.stack > 1 do
		local current = self:current()
		self:pop()
		if current.kind == "html" and (current.name == name or name == "h" and HEADINGS[current.name]) then return end
	end
end

local function is_special(element)
	--: is(element, tree.Element)
	if element.kind == "html" then return SPECIAL[element.name] == true end
	local foreign = SPECIAL_FOREIGN[element.kind]
	return foreign ~= nil and foreign[element.name] == true
end
--: is_function(is_special, { tree.Element }, { Boolean })

-- Whether one is open with nothing around it that is in `bounds`. name: "h" for any heading. which: only this one.
function Builder:has(name, bounds, which)
	--: is(name, String); is(bounds, Set(String)); is(which, Optional(tree.Element))
	if name ~= "h" and not self:is_there(name) then return false end
	for i = #self.stack, 1, -1 do
		local one = self.stack[i]
		if not one then return false end
		if one.kind == "html" then
			if which and one == which or not which and (one.name == name or name == "h" and HEADINGS[one.name]) then return true end
			if bounds[one.name] then return false end
		elseif bounds ~= IN_TABLE and is_special(one) then return false end
	end
	return false
end
--: is_function(Builder.has, { Builder, String, Set(String), Optional(tree.Element) }, { Boolean })

function Builder:imply(all, but)
	--: is(all, Set(String)); is(but, String)
	while true do
		local current = self:current()
		if current.kind ~= "html" or not all[current.name] or current.name == but then return end
		self:pop()
	end
end

function Builder:close_p()
	if self:has("p", IN_BUTTON, nil) then
		self:imply(IMPLIED, "p")
		self:pop_to("p")
	end
end

function Builder:clear_to(names)
	--: is(names, Set(String))
	while true do
		local current = self:current()
		if current.kind == "html" and (names[current.name] or current.name == "template" or current.name == "html") then return end
		self:pop()
	end
end

-- Putting nodes into the tree.

-- Where the next node goes: into which element, and before which of its nodes. `target`: into what, if not into the current one.
function Builder:place(target)
	--: is(target, Optional(tree.Element))
	local parent = target or self:current()
	if self.is_fostering and parent.kind == "html" and TABLE_PARTS[parent.name] then
		for i = #self.stack, 1, -1 do
			local one = self.stack[i]
			if one and one.kind == "html" and (one.name == "template" or one.name == "table") then
				if one.name == "template" then return self.contents[one] or one, nil end
				if one.parent then return one.parent, one end
				return self.stack[i - 1] or one, nil
			end
		end
		return self.stack[1] or parent, nil
	end
	return self.contents[parent] or parent, nil
end
--: is_function(Builder.place, { Builder, Optional(tree.Element) }, { tree.Element, Optional(tree.Element) })

function Builder:write(text)
	--: is(text, String)
	if text == "" then return end
	local parent, before = self:place(nil)
	local last = parent.nodes[(before and before.index or #parent.nodes + 1) - 1]
	if last and last.is == "text" then
		local parts = self.parts[last]
		if parts then parts[#parts + 1] = text else self.parts[last] = { last.text, text } end
	else tree.insert(parent, tree.text(text), before) end
end

function Builder:insert(name, attributes, from_byte, kind)
	--: is(name, String); is(attributes, Map(String, String)); is(from_byte, Number); is(kind, Language)
	if #self.stack > FURTHEST then
		local current = self:current()
		if current.kind ~= "html" and not is_special(current) or current.kind == "html" and not KEPT[current.name] then self:pop() end
	end
	local element = tree.element(name, attributes, from_byte, kind)
	local parent, before = self:place(nil)
	if #self.stack > DEEPEST and not before and parent.parent then parent = parent.parent end
	tree.insert(parent, element, before)
	self:push(element)
	return element
end
--: is_function(Builder.insert, { Builder, String, Map(String, String), Number, Language }, { tree.Element })

-- What the token says.
function Builder:insert_it()
	return self:insert(self.tokens.name, self.tokens.attributes, self.tokens.from_byte, "html")
end
--: is_function(Builder.insert_it, { Builder }, { tree.Element })

function Builder:insert_empty()
	self:insert_it()
	self:pop()
end

function Builder:insert_implied(name)
	--: is(name, String)
	return self:insert(name, nothing(), -1, "html")
end
--: is_function(Builder.insert_implied, { Builder, String }, { tree.Element })

function Builder:insert_text_only(within)
	--: is(within, tokens.Within)
	self:insert_it()
	self.tokens.within, self.tokens.until_name = within, self.tokens.name
	self.after_text, self.mode = self.mode, "text"
end

-- 13.2.4.3: the active formatting elements.

function Builder:mark()
	self.formats[#self.formats + 1] = format_of(nil, "", "")
end

function Builder:forget(at)
	--: is(at, Number)
	local format = table.remove(self.formats, at)
	if format and format.element then self.is_format[format.element] = nil end
end

function Builder:clear_to_mark()
	while true do
		local last = self.formats[#self.formats]
		if not last then return end
		self:forget(#self.formats)
		if not last.element then return end
	end
end

function Builder:format_position(element)
	--: is(element, tree.Element)
	if not self.is_format[element] then return 0 end
	for i = #self.formats, 1, -1 do
		local format = self.formats[i]
		if format and format.element == element then return i end
	end
	return 0
end
--: is_function(Builder.format_position, { Builder, tree.Element }, { Number })

-- The last one with this name after the last marker.
function Builder:format_named(name)
	--: is(name, String)
	for i = #self.formats, 1, -1 do
		local format = self.formats[i]
		if not format or not format.element then return nil end
		if format.name == name then return format.element end
	end
	return nil
end
--: is_function(Builder.format_named, { Builder, String }, { Optional(tree.Element) })

function Builder:insert_format()
	local element = self:insert_it()
	local names, parts = {}, { element.name }
	--: is(names, List(String))
	for name in pairs(element.attributes) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do
		parts[#parts + 1] = name
		parts[#parts + 1] = element.attributes[name] or ""
	end
	local key = table.concat(parts, "\0")
	local same, first, count = 0, 0, 0
	for i = #self.formats, 1, -1 do
		local format = self.formats[i]
		if not format or not format.element then break end
		count = count + 1
		if format.key == key then same, first = same + 1, i end
		if count == MOST_FORMATS and same < 3 then
			same, first = 3, i
			break
		end
	end
	if same >= 3 then self:forget(first) end
	self.formats[#self.formats + 1] = format_of(element, element.name, key)
	self.is_format[element] = true
end

function Builder:reopen()
	local first = #self.formats + 1
	while first > 1 do
		local format = self.formats[first - 1]
		if not format or not format.element or self.is_open[format.element] then break end
		first = first - 1
	end
	for i = first, #self.formats do
		local format = self.formats[i]
		if format and format.element then
			self.budget = self.budget - 1
			if self.budget < 0 then
				while #self.formats >= i do self:forget(#self.formats) end
				return
			end
			local old = format.element
			local new = self:insert(old.name, copied(old.attributes), old.from_byte, "html")
			self.is_format[old], self.is_format[new] = nil, true
			self.formats[i] = format_of(new, format.name, format.key)
		end
	end
end

function Builder:end_any(name)
	--: is(name, String)
	if not self:is_there(name) then return end
	for i = #self.stack, 1, -1 do
		local one = self.stack[i]
		if not one then return end
		if one.kind == "html" and one.name == name then
			self:imply(IMPLIED, name)
			while #self.stack >= i do self:pop() end
			return
		end
		if is_special(one) then return end
	end
end

-- The "adoption agency": the end of a formatting element, or a start that ends it.
function Builder:end_format(name)
	--: is(name, String)
	local current = self:current()
	if current.kind == "html" and current.name == name and not self.is_format[current] then return self:pop() end
	for _ = 1, 8 do
		local old = self:format_named(name)
		if not old then return self:end_any(name) end
		local at = self:position(old)
		if at == 0 then return self:forget(self:format_position(old)) end
		if not self:has(name, IN_SCOPE, old) then return end
		local lowest = 0
		for i = at + 1, #self.stack do
			local one = self.stack[i]
			if one and is_special(one) then
				lowest = i
				break
			end
		end
		local block = self.stack[lowest]
		if not block then
			while #self.stack >= at do self:pop() end
			return self:forget(self:format_position(old))
		end
		local ancestor = self.stack[at - 1] or old
		local bookmark, last = self:format_position(old), block
		local rounds = 0
		for i = lowest - 1, at + 1, -1 do
			rounds = rounds + 1
			local node = self.stack[i]
			if not node then break end
			local listed = self:format_position(node)
			if rounds > 3 and listed > 0 then
				self:forget(listed)
				if listed < bookmark then bookmark = bookmark - 1 end
				listed = 0
			end
			local format = self.formats[listed]
			if not format then self:drop(node) else
				local new = tree.element(node.name, copied(node.attributes), node.from_byte, "html")
				self:count(node, -1)
				self:count(new, 1)
				self.stack[i] = new
				self.is_format[node], self.is_format[new] = nil, true
				self.formats[listed] = format_of(new, format.name, format.key)
				if last == block then bookmark = listed + 1 end
				tree.add(new, last)
				last = new
			end
		end
		tree.remove(last)
		local parent, before = self:place(ancestor)
		tree.insert(parent, last, before)
		local new = tree.element(old.name, copied(old.attributes), old.from_byte, "html")
		local holder = self.contents[block] or block
		new.nodes, holder.nodes = holder.nodes, {}
		for _, node in ipairs(new.nodes) do node.parent = new end
		tree.add(holder, new)
		local was = self:format_position(old)
		local format = self.formats[was]
		self:forget(was)
		if was < bookmark then bookmark = bookmark - 1 end
		table.insert(self.formats, bookmark, format_of(new, name, format and format.key or name))
		self.is_format[new] = true
		self:drop(old)
		table.insert(self.stack, self:position(block) + 1, new)
		self:count(new, 1)
	end
end

-- 13.2.4.1
function Builder:reset_mode()
	for i = #self.stack, 1, -1 do
		local node = self.stack[i]
		local is_last = i == 1
		if is_last and self.context then node = self.context end
		if node and node.kind == "html" then
			local name = node.name
			local mode = nil
			--: is(mode, Optional(Mode))
			if (name == "td" or name == "th") and not is_last then mode = "in cell"
			elseif name == "tr" then mode = "in row"
			elseif name == "tbody" or name == "thead" or name == "tfoot" then mode = "in table body"
			elseif name == "caption" then mode = "in caption"
			elseif name == "colgroup" then mode = "in column group"
			elseif name == "table" then mode = "in table"
			elseif name == "template" then mode = self.modes[#self.modes]
			elseif name == "head" and not is_last then mode = "in head"
			elseif name == "body" then mode = "in body"
			elseif name == "frameset" then mode = "in frameset"
			elseif name == "html" then mode = self.head and "after head" or "before head" end
			if mode then
				self.mode = mode
				return
			end
		end
	end
	self.mode = "in body"
end

-- Tags, by the insertion mode. `self.tokens` has the one that is read.

function Builder:is_input_hidden()
	return (self.tokens.attributes.type or ""):lower() == "hidden"
end
--: is_function(Builder.is_input_hidden, { Builder }, { Boolean })

function Builder:start_html()
	local root = self.stack[1]
	if not root or self:is_there("template") then return end
	for name, value in pairs(self.tokens.attributes) do
		if not root.attributes[name] then root.attributes[name] = value end
	end
end

-- Only what is in IN_HEAD, or "head" and "noscript" -> whether it was one of them.
function Builder:start_in_head()
	local name = self.tokens.name
	if name == "base" or name == "basefont" or name == "bgsound" or name == "link" or name == "meta" then self:insert_empty()
	elseif name == "title" then self:insert_text_only("words")
	elseif name == "noframes" or name == "style" then self:insert_text_only("raw")
	elseif name == "script" then self:insert_text_only("script")
	elseif name == "template" then
		local template = self:insert_it()
		self.contents[template] = tree.element("template", nothing(), -1, "html")
		self:mark()
		self.is_frameset_ok, self.mode = false, "in template"
		self.modes[#self.modes + 1] = "in template"
	else return false end
	return true
end
--: is_function(Builder.start_in_head, { Builder }, { Boolean })

function Builder:end_template()
	if not self:is_there("template") then return end
	self:imply(IMPLIED_ALL, "")
	self:pop_to("template")
	self:clear_to_mark()
	table.remove(self.modes)
	self:reset_mode()
end

function Builder:close_item(name, other)
	--: is(name, String); is(other, String)
	self.is_frameset_ok = false
	for i = #self.stack, 1, -1 do
		local one = self.stack[i]
		if not one then break end
		if one.kind == "html" and (one.name == name or one.name == other) then
			self:imply(IMPLIED, one.name)
			self:pop_to(one.name)
			break
		end
		if is_special(one) and not (one.kind == "html" and (one.name == "address" or one.name == "div" or one.name == "p")) then break end
	end
	self:close_p()
end

function Builder:start_in_body()
	local all = self.tokens
	local name = all.name
	if name == "html" then self:start_html()
	elseif IN_HEAD[name] then self:start_in_head()
	elseif name == "body" then
		local body = self.stack[2]
		if not body or body.kind ~= "html" or body.name ~= "body" or self:is_there("template") then return end
		self.is_frameset_ok = false
		for attribute, value in pairs(all.attributes) do
			if not body.attributes[attribute] then body.attributes[attribute] = value end
		end
	elseif name == "frameset" then
		local body = self.stack[2]
		if not body or body.kind ~= "html" or body.name ~= "body" or not self.is_frameset_ok then return end
		tree.remove(body)
		while #self.stack > 1 do self:pop() end
		self:insert_it()
		self.mode = "in frameset"
	elseif BLOCKS[name] then
		self:close_p()
		self:insert_it()
	elseif HEADINGS[name] then
		self:close_p()
		local current = self:current()
		if current.kind == "html" and HEADINGS[current.name] then self:pop() end
		self:insert_it()
	elseif name == "pre" or name == "listing" then
		self:close_p()
		self:insert_it()
		self.skips_newline, self.is_frameset_ok = true, false
	elseif name == "form" then
		local is_in_template = self:is_in_template()
		if self.form and not is_in_template then return end
		self:close_p()
		local form = self:insert_it()
		if not is_in_template then self.form = form end
	elseif name == "li" then
		self:close_item("li", "li")
		self:insert_it()
	elseif name == "dd" or name == "dt" then
		self:close_item("dd", "dt")
		self:insert_it()
	elseif name == "plaintext" then
		self:close_p()
		self:insert_it()
		all.within = "plain"
	elseif name == "button" then
		if self:has("button", IN_SCOPE, nil) then
			self:imply(IMPLIED, "")
			self:pop_to("button")
		end
		self:reopen()
		self:insert_it()
		self.is_frameset_ok = false
	elseif name == "a" then
		local old = self:format_named("a")
		if old then
			self:end_format("a")
			local at = self:format_position(old)
			if at > 0 then self:forget(at) end
			self:drop(old)
		end
		self:reopen()
		self:insert_format()
	elseif name == "nobr" then
		self:reopen()
		if self:has("nobr", IN_SCOPE, nil) then
			self:end_format("nobr")
			self:reopen()
		end
		self:insert_format()
	elseif FORMATS[name] then
		self:reopen()
		self:insert_format()
	elseif name == "applet" or name == "marquee" or name == "object" then
		self:reopen()
		self:insert_it()
		self:mark()
		self.is_frameset_ok = false
	elseif name == "table" then
		if self.quirks ~= "quirks" then self:close_p() end
		self:insert_it()
		self.is_frameset_ok, self.mode = false, "in table"
	elseif name == "area" or name == "br" or name == "embed" or name == "img" or name == "keygen" or name == "wbr" then
		self:reopen()
		self:insert_empty()
		self.is_frameset_ok = false
	elseif name == "input" then
		if self.context and self.context.kind == "html" and self.context.name == "select" then return end
		if self:has("select", IN_SCOPE, nil) then self:pop_to("select") end
		self:reopen()
		self:insert_empty()
		if not self:is_input_hidden() then self.is_frameset_ok = false end
	elseif name == "param" or name == "source" or name == "track" then self:insert_empty()
	elseif name == "hr" then
		self:close_p()
		if self:has("select", IN_SCOPE, nil) then self:imply(IMPLIED, "") end
		self:insert_empty()
		self.is_frameset_ok = false
	elseif name == "image" then
		all.name = "img"
		self:start()
	elseif name == "textarea" then
		self:insert_text_only("words")
		self.skips_newline, self.is_frameset_ok = true, false
	elseif name == "xmp" then
		self:close_p()
		self:reopen()
		self.is_frameset_ok = false
		self:insert_text_only("raw")
	elseif name == "iframe" then
		self.is_frameset_ok = false
		self:insert_text_only("raw")
	elseif name == "noembed" then self:insert_text_only("raw")
	elseif name == "select" then
		if self.context and self.context.kind == "html" and self.context.name == "select" then return end
		if self:has("select", IN_SCOPE, nil) then return self:pop_to("select") end
		self:reopen()
		self:insert_it()
		self.is_frameset_ok = false
	elseif name == "option" or name == "optgroup" then
		if self:has("select", IN_SCOPE, nil) then self:imply(IMPLIED, name == "option" and "optgroup" or "")
		elseif self:is_at("option") then self:pop() end
		self:reopen()
		self:insert_it()
	elseif name == "rb" or name == "rtc" then
		if self:has("ruby", IN_SCOPE, nil) then self:imply(IMPLIED, "") end
		self:insert_it()
	elseif name == "rp" or name == "rt" then
		if self:has("ruby", IN_SCOPE, nil) then self:imply(IMPLIED, "rtc") end
		self:insert_it()
	elseif name == "math" then
		self:reopen()
		self:insert_foreign("math")
	elseif name == "svg" then
		self:reopen()
		self:insert_foreign("svg")
	elseif not ONLY_IN_TABLES[name] then
		self:reopen()
		self:insert_it()
	end
end

function Builder:end_in_body()
	local name = self.tokens.name
	if name == "template" then self:end_template()
	elseif name == "body" then
		if self:has("body", IN_SCOPE, nil) then self.mode = "after body" end
	elseif name == "html" then
		if self:has("body", IN_SCOPE, nil) then
			self.mode = "after body"
			self:finish()
		end
	elseif BLOCK_ENDS[name] then
		if self:has(name, IN_SCOPE, nil) then
			self:imply(IMPLIED, "")
			self:pop_to(name)
		end
	elseif name == "form" then
		if self:is_in_template() then
			if self:has("form", IN_SCOPE, nil) then
				self:imply(IMPLIED, "")
				self:pop_to("form")
			end
		else
			local form = self.form
			self.form = nil
			if form and self:has("form", IN_SCOPE, form) then
				self:imply(IMPLIED, "")
				self:drop(form)
			end
		end
	elseif name == "p" then
		if not self:has("p", IN_BUTTON, nil) then self:insert_implied("p") end
		self:close_p()
	elseif name == "li" then
		if self:has("li", IN_LIST, nil) then
			self:imply(IMPLIED, "li")
			self:pop_to("li")
		end
	elseif name == "dd" or name == "dt" then
		if self:has(name, IN_SCOPE, nil) then
			self:imply(IMPLIED, name)
			self:pop_to(name)
		end
	elseif HEADINGS[name] then
		if self:has("h", IN_SCOPE, nil) then
			self:imply(IMPLIED, "")
			self:pop_to("h")
		end
	elseif FORMATS[name] then self:end_format(name)
	elseif name == "applet" or name == "marquee" or name == "object" then
		if self:has(name, IN_SCOPE, nil) then
			self:imply(IMPLIED, "")
			self:pop_to(name)
			self:clear_to_mark()
		end
	elseif name == "br" then
		self:reopen()
		self:insert_implied("br")
		self:pop()
		self.is_frameset_ok = false
	else self:end_any(name) end
end

function Builder:close_caption()
	if not self:has("caption", IN_TABLE, nil) then return false end
	self:imply(IMPLIED, "")
	self:pop_to("caption")
	self:clear_to_mark()
	self.mode = "in table"
	return true
end
--: is_function(Builder.close_caption, { Builder }, { Boolean })

function Builder:close_cell()
	self:imply(IMPLIED, "")
	while #self.stack > 1 and not self:is_at("td") and not self:is_at("th") do self:pop() end
	if #self.stack > 1 then self:pop() end
	self:clear_to_mark()
	self.mode = "in row"
end

function Builder:foster_start()
	self.is_fostering = true
	self:start_in_body()
	self.is_fostering = false
end

function Builder:start_in_table()
	local name = self.tokens.name
	if name == "caption" then
		self:clear_to(IN_TABLE)
		self:mark()
		self:insert_it()
		self.mode = "in caption"
	elseif name == "colgroup" then
		self:clear_to(IN_TABLE)
		self:insert_it()
		self.mode = "in column group"
	elseif name == "col" then
		self:clear_to(IN_TABLE)
		self:insert_implied("colgroup")
		self.mode = "in column group"
		self:start()
	elseif name == "tbody" or name == "tfoot" or name == "thead" then
		self:clear_to(IN_TABLE)
		self:insert_it()
		self.mode = "in table body"
	elseif name == "td" or name == "th" or name == "tr" then
		self:clear_to(IN_TABLE)
		self:insert_implied("tbody")
		self.mode = "in table body"
		self:start()
	elseif name == "table" then
		if not self:has("table", IN_TABLE, nil) then return end
		self:pop_to("table")
		self:reset_mode()
		self:start()
	elseif name == "style" or name == "script" or name == "template" then self:start_in_head()
	elseif name == "input" and self:is_input_hidden() then self:insert_empty()
	elseif name == "form" then
		local is_in_template = self:is_in_template()
		if self.form and not is_in_template then return end
		local form = self:insert_it()
		if not is_in_template then self.form = form end
		self:pop()
	else self:foster_start() end
end

function Builder:end_in_table()
	local name = self.tokens.name
	if name == "table" then
		if not self:has("table", IN_TABLE, nil) then return end
		self:pop_to("table")
		self:reset_mode()
	elseif name == "body" or name == "html" or TABLE_STARTS[name] then return
	elseif name == "template" then self:end_template()
	else
		self.is_fostering = true
		self:end_in_body()
		self.is_fostering = false
	end
end

local ROWS, ROW = set("tbody tfoot thead"), set("tr")

-- What ends the rows that are open, if any are -> whether there were.
function Builder:close_rows()
	if not self:has("tbody", IN_TABLE, nil) and not self:has("thead", IN_TABLE, nil) and not self:has("tfoot", IN_TABLE, nil) then return false end
	self:clear_to(ROWS)
	self:pop()
	self.mode = "in table"
	return true
end
--: is_function(Builder.close_rows, { Builder }, { Boolean })

function Builder:close_row()
	if not self:has("tr", IN_TABLE, nil) then return false end
	self:clear_to(ROW)
	self:pop()
	self.mode = "in table body"
	return true
end
--: is_function(Builder.close_row, { Builder }, { Boolean })

-- The end of what there is of a page before <body>, up to the mode in which the token has a meaning. nothing has to be open for "initial".
function Builder:leave()
	if self.mode == "initial" then self.mode = "before html"
	elseif self.mode == "before html" then
		self:push(tree.element("html", nothing(), -1, "html"))
		self.mode = "before head"
	elseif self.mode == "before head" then
		self.head = self:insert_implied("head")
		self.mode = "in head"
	elseif self.mode == "in head" then
		self:pop()
		self.mode = "after head"
	elseif self.mode == "in head noscript" then
		self:pop()
		self.mode = "in head"
	else
		self:insert_implied("body")
		self.is_frameset_ok, self.mode = true, "in body"
	end
end

function Builder:leave_all()
	while self.mode == "initial" or self.mode == "before html" or self.mode == "before head" or self.mode == "in head" or self.mode == "in head noscript" or self.mode == "after head" do self:leave() end
end

function Builder:start_by_mode()
	local mode, name = self.mode, self.tokens.name
	if mode == "in body" or mode == "text" then self:start_in_body()
	elseif mode == "initial" then
		self:leave()
		self:start()
	elseif mode == "before html" then
		if name == "html" then
			self:push(tree.element("html", self.tokens.attributes, self.tokens.from_byte, "html"))
			self.mode = "before head"
		else
			self:leave()
			self:start()
		end
	elseif name == "html" and mode ~= "in template" then self:start_html()
	elseif mode == "before head" then
		if name == "head" then
			self.head = self:insert_it()
			self.mode = "in head"
		else
			self:leave()
			self:start()
		end
	elseif mode == "in head" then
		if name == "noscript" then
			self:insert_it()
			self.mode = "in head noscript"
		elseif name ~= "head" and not self:start_in_head() then
			self:leave()
			self:start()
		end
	elseif mode == "in head noscript" then
		if name == "basefont" or name == "bgsound" or name == "link" or name == "meta" or name == "noframes" or name == "style" then self:start_in_head()
		elseif name ~= "head" and name ~= "noscript" then
			self:leave()
			self:start()
		end
	elseif mode == "after head" then
		if name == "body" then
			self:insert_it()
			self.is_frameset_ok, self.mode = false, "in body"
		elseif name == "frameset" then
			self:insert_it()
			self.mode = "in frameset"
		elseif IN_HEAD[name] and self.head then
			local head = self.head
			self:push(head)
			self:start_in_head()
			self:drop(head)
		elseif name ~= "head" then
			self:leave()
			self:start()
		end
	elseif mode == "in table" then self:start_in_table()
	elseif mode == "in caption" then
		if not TABLE_STARTS[name] then self:start_in_body() elseif self:close_caption() then self:start() end
	elseif mode == "in column group" then
		if name == "col" then self:insert_empty()
		elseif name == "template" then self:start_in_head()
		elseif self:is_at("colgroup") then
			self:pop()
			self.mode = "in table"
			self:start()
		end
	elseif mode == "in table body" then
		if name == "tr" then
			self:clear_to(ROWS)
			self:insert_it()
			self.mode = "in row"
		elseif name == "th" or name == "td" then
			self:clear_to(ROWS)
			self:insert_implied("tr")
			self.mode = "in row"
			self:start()
		elseif TABLE_STARTS[name] then
			if self:close_rows() then self:start() end
		else self:start_in_table() end
	elseif mode == "in row" then
		if name == "th" or name == "td" then
			self:clear_to(ROW)
			self:insert_it()
			self.mode = "in cell"
			self:mark()
		elseif TABLE_STARTS[name] then
			if self:close_row() then self:start() end
		else self:start_in_table() end
	elseif mode == "in cell" then
		if TABLE_STARTS[name] then
			if self:has("td", IN_TABLE, nil) or self:has("th", IN_TABLE, nil) then
				self:close_cell()
				self:start()
			end
		else self:start_in_body() end
	elseif mode == "in template" then
		if IN_HEAD[name] then self:start_in_head() else
			local next_mode = "in body"
			--: is(next_mode, Mode)
			if name == "caption" or name == "colgroup" or name == "tbody" or name == "tfoot" or name == "thead" then next_mode = "in table"
			elseif name == "col" then next_mode = "in column group"
			elseif name == "tr" then next_mode = "in table body"
			elseif name == "td" or name == "th" then next_mode = "in row" end
			self.modes[math.max(#self.modes, 1)], self.mode = next_mode, next_mode
			self:start()
		end
	elseif mode == "after body" or mode == "after after body" then
		self.mode = "in body"
		self:start()
	elseif name == "noframes" then self:start_in_head()
	elseif mode == "in frameset" then
		if name == "frameset" then self:insert_it() elseif name == "frame" then self:insert_empty() end
	end
end

function Builder:end_by_mode()
	local mode, name = self.mode, self.tokens.name
	if mode == "in body" then self:end_in_body()
	elseif mode == "text" then
		self:pop()
		self.mode, self.tokens.within = self.after_text, "data"
	elseif mode == "initial" or mode == "before html" or mode == "before head" then
		if mode == "initial" or name == "head" or name == "body" or name == "html" or name == "br" then
			self:leave()
			self:finish()
		end
	elseif mode == "in head" then
		if name == "head" then self:leave()
		elseif name == "template" then self:end_template()
		elseif name == "body" or name == "html" or name == "br" then
			self:leave()
			self:finish()
		end
	elseif mode == "in head noscript" then
		if name == "noscript" then self:leave() elseif name == "br" then
			self:leave()
			self:finish()
		end
	elseif mode == "after head" then
		if name == "template" then self:end_template() elseif name == "body" or name == "html" or name == "br" then
			self:leave()
			self:finish()
		end
	elseif mode == "in table" then self:end_in_table()
	elseif mode == "in caption" then
		if name == "caption" then self:close_caption()
		elseif name == "table" then
			if self:close_caption() then self:finish() end
		elseif name ~= "body" and name ~= "html" and not TABLE_STARTS[name] then self:end_in_body() end
	elseif mode == "in column group" then
		if name == "template" then self:end_template()
		elseif name ~= "col" and self:is_at("colgroup") then
			self:pop()
			self.mode = "in table"
			if name ~= "colgroup" then self:finish() end
		end
	elseif mode == "in table body" then
		if ROWS[name] then
			if self:has(name, IN_TABLE, nil) then self:close_rows() end
		elseif name == "table" then
			if self:close_rows() then self:finish() end
		elseif name ~= "body" and name ~= "html" and not TABLE_STARTS[name] then self:end_in_table() end
	elseif mode == "in row" then
		if name == "tr" then self:close_row()
		elseif name == "table" then
			if self:close_row() then self:finish() end
		elseif ROWS[name] then
			if self:has(name, IN_TABLE, nil) and self:close_row() then self:finish() end
		elseif name ~= "body" and name ~= "html" and not TABLE_STARTS[name] then self:end_in_table() end
	elseif mode == "in cell" then
		if name == "td" or name == "th" then
			if self:has(name, IN_TABLE, nil) then
				self:imply(IMPLIED, "")
				self:pop_to(name)
				self:clear_to_mark()
				self.mode = "in row"
			end
		elseif name == "table" or name == "tr" or ROWS[name] then
			if self:has(name, IN_TABLE, nil) then
				self:close_cell()
				self:finish()
			end
		elseif name ~= "body" and name ~= "html" and not TABLE_STARTS[name] then self:end_in_body() end
	elseif mode == "in template" then
		if name == "template" then self:end_template() end
	elseif mode == "after body" or mode == "after after body" then
		if mode == "after body" and name == "html" then
			if not self.context then self.mode = "after after body" end
		else
			self.mode = "in body"
			self:finish()
		end
	elseif mode == "in frameset" then
		if name == "frameset" and #self.stack > 1 then
			self:pop()
			if not self.context and not self:is_at("frameset") then self.mode = "after frameset" end
		end
	elseif mode == "after frameset" and name == "html" then self.mode = "after after frameset" end
end

-- Texts, by the insertion mode.

function Builder:text_in_body(text)
	--: is(text, String)
	if text:find("%z") then text = text:gsub("%z", "") end
	if text == "" then return end
	self:reopen()
	self:write(text)
	if text:find("[^\t\n\f\r ]") then self.is_frameset_ok = false end
end

function Builder:text_by_mode(text)
	--: is(text, String)
	while text ~= "" do
		local mode = self.mode
		if mode == "text" then return self:write(text)
		elseif mode == "in body" or mode == "in caption" or mode == "in cell" or mode == "in template" then return self:text_in_body(text)
		elseif mode == "in table" or mode == "in table body" or mode == "in row" then
			local current = self:current()
			if current.kind == "html" and (TABLE_PARTS[current.name] or current.name == "template") then
				text = text:gsub("%z", "")
				if not text:find("[^\t\n\f\r ]") then return self:write(text) end
			end
			self.is_fostering = true
			self:text_in_body(text)
			self.is_fostering = false
			return
		elseif mode == "after body" or mode == "after after body" then
			if not text:find("[^\t\n\f\r ]") then return self:text_in_body(text) end
			self.mode = "in body"
		elseif mode == "in frameset" or mode == "after frameset" then return self:write((text:gsub("[^\t\n\f\r ]", "")))
		elseif mode == "after after frameset" then return self:text_in_body((text:gsub("[^\t\n\f\r ]", "")))
		else
			local space = text:match("^[\t\n\f\r ]*") or ""
			if mode ~= "initial" and mode ~= "before html" and mode ~= "before head" then self:write(space) end
			text = text:sub(#space + 1)
			if text == "" then return end
			if mode ~= "in column group" then self:leave()
			elseif self:is_at("colgroup") then
				self:pop()
				self.mode = "in table"
			else text = text:gsub("^[^\t\n\f\r ]+", "") end
		end
	end
end

-- 13.2.6.5: SVG and MathML.

-- Whether text in it is as in HTML.
local function is_html_inside(element)
	--: is(element, tree.Element)
	if element.kind == "svg" then return is_special(element) end
	if element.kind == "math" and element.name == "annotation-xml" then
		local encoding = (element.attributes.encoding or ""):lower()
		return encoding == "text/html" or encoding == "application/xhtml+xml"
	end
	return false
end
--: is_function(is_html_inside, { tree.Element }, { Boolean })

local function is_math_text(element)
	--: is(element, tree.Element)
	return element.kind == "math" and element.name ~= "annotation-xml" and is_special(element)
end
--: is_function(is_math_text, { tree.Element }, { Boolean })

function Builder:adjusted()
	if #self.stack == 1 and self.context then return self.context end
	return self.stack[#self.stack]
end
--: is_function(Builder.adjusted, { Builder }, { Optional(tree.Element) })

function Builder:is_foreign(kind)
	--: is(kind, OneOf("start", "end", "text"))
	local at = self:adjusted()
	if not at or at.kind == "html" then return false end
	if kind == "end" then return true end
	if is_html_inside(at) then return false end
	local name = self.tokens.name
	if is_math_text(at) then return kind == "start" and (name == "mglyph" or name == "malignmark") end
	return not (kind == "start" and name == "svg" and at.kind == "math" and at.name == "annotation-xml")
end
--: is_function(Builder.is_foreign, { Builder, OneOf("start", "end", "text") }, { Boolean })

function Builder:insert_foreign(kind)
	--: is(kind, Language)
	local all = self.tokens
	local name, known = all.name, MATH_ATTRIBUTES
	if kind == "svg" then name, known = SVG_NAMES[name] or name, SVG_ATTRIBUTES end
	local attributes = nothing()
	for attribute, value in pairs(all.attributes) do attributes[known[attribute] or attribute] = value end
	self:insert(name, attributes, all.from_byte, kind)
	if all.is_closed then self:pop() end
end

function Builder:break_out()
	while #self.stack > 1 do
		local current = self:current()
		if current.kind == "html" or is_html_inside(current) or is_math_text(current) then return end
		self:pop()
	end
end

function Builder:start()
	if not self:is_foreign("start") then return self:start_by_mode() end
	local all = self.tokens
	if BREAKS_OUT[all.name] or all.name == "font" and (all.attributes.color or all.attributes.face or all.attributes.size) then
		self:break_out()
		return self:start_by_mode()
	end
	local at = self:adjusted()
	self:insert_foreign(at and at.kind or "html")
end
--: is_function(Builder.start, { Builder }, {})

-- An end tag.
function Builder:finish()
	if not self:is_foreign("end") then return self:end_by_mode() end
	local name = self.tokens.name
	if name == "br" or name == "p" then
		self:break_out()
		return self:end_by_mode()
	end
	local is_open = (self.open_foreign[name] or 0) > 0
	for i = #self.stack, 2, -1 do
		local one = self.stack[i]
		if not one then return end
		if one.kind == "html" then return self:end_by_mode() end
		if is_open and one.name:lower() == name then
			while #self.stack >= i do self:pop() end
			return
		end
	end
end
--: is_function(Builder.finish, { Builder }, {})

function Builder:text(text)
	--: is(text, String)
	if not self:is_foreign("text") then return self:text_by_mode(text) end
	if text:find("[^%z\t\n\f\r ]") then self.is_frameset_ok = false end
	self:write((text:gsub("%z", "\239\191\189")))
end

function Builder:run()
	local all = self.tokens
	while true do
		local at = self:adjusted()
		all.has_cdata = at ~= nil and at.kind ~= "html"
		local kind = all:next()
		local skips = self.skips_newline
		self.skips_newline = false
		if kind == "text" and all.text == "" then self.skips_newline = skips
		elseif kind == "text" then
			self:text(skips and all.text:sub(1, 1) == "\n" and all.text:sub(2) or all.text)
		elseif kind == "start" then self:start()
		elseif kind == "end" then self:finish()
		elseif kind == "doctype" then
			if self.mode == "initial" then
				self.quirks, self.mode = quirks_of(all.name, all.public, all.system, all.has_system, all.is_broken), "before html"
			end
		elseif kind == "over" then break end
	end
end

-- Puts together the texts that were added to and those that came to be next to each other, and what is too deep beside, as elements that moved took theirs with them.
function Builder:tidy(root)
	--: is(root, tree.Element)
	local todo, depths = { root }, { 1 }
	--: is(todo, List(tree.Element)); is(depths, List(Number))
	while #todo > 0 do
		local element, depth = table.remove(todo), table.remove(depths) or 1
		if not element then break end
		local nodes = {}
		--: is(nodes, List(tree.Node))
		local last, parts = nil, {}
		--: is(last, Optional(tree.Text)); is(parts, List(String))
		local function add(node)
			--: is(node, tree.Node)
			if node.is == "text" then
				if not last then
					last, parts = node, {}
					nodes[#nodes + 1] = node
				end
				local own = self.parts[node]
				if own then
					for _, part in ipairs(own) do parts[#parts + 1] = part end
				else parts[#parts + 1] = node.text end
			else
				if last then last.text = table.concat(parts) end
				last = nil
				nodes[#nodes + 1] = node
			end
		end
		--: is_function(add, { tree.Node }, {})
		local waiting = {}
		--: is(waiting, List(tree.Node))
		for i = #element.nodes, 1, -1 do
			local node = element.nodes[i]
			if node then waiting[#waiting + 1] = node end
		end
		while #waiting > 0 do
			local node = table.remove(waiting)
			if not node then break end
			add(node)
			if node.is == "element" and depth >= DEEPEST then
				local own, others = {}, {}
				--: is(own, List(tree.Node)); is(others, List(tree.Node))
				for _, inner in ipairs(node.nodes) do
					if inner.is == "text" then own[#own + 1] = inner else others[#others + 1] = inner end
				end
				node.nodes = own
				for i = #others, 1, -1 do
					local inner = others[i]
					if inner then waiting[#waiting + 1] = inner end
				end
			else continue end
		end
		if last then last.text = table.concat(parts) end
		element.nodes = nodes
		for i, node in ipairs(nodes) do
			node.parent, node.index = element, i
			if node.is == "element" and #node.nodes > 0 then
				todo[#todo + 1] = node
				depths[#depths + 1] = depth + 1
			else continue end
		end
	end
end

function M.page(source)
	--: is(source, String)
	local self = builder(source)
	self:run()
	if self.mode == "text" then
		self:pop()
		self.mode = self.after_text
	end
	-- What a page has even if nothing says so.
	while self:is_there("template") do
		self:pop_to("template")
		self:clear_to_mark()
		table.remove(self.modes)
		self:reset_mode()
	end
	self:leave_all()
	local root = self.stack[1] or tree.element("html", nothing(), -1, "html")
	self:tidy(root)
	for _, content in pairs(self.contents) do self:tidy(content) end
	return { root = root, quirks = self.quirks }, self.contents
end
--: is_function(M.page, { String }, { tree.Page, Map(tree.Element, tree.Element) })

-- How the text of an element begins to be read; for "script" and "plain" these are all that is.
local WITHIN = { title = "words", textarea = "words", style = "raw", xmp = "raw", iframe = "raw", noembed = "raw", noframes = "raw", script = "script", plaintext = "plain" }
--: is(WITHIN, Map(String, tokens.Within))

function M.piece(source, context)
	--: is(source, String); is(context, tree.Element)
	local self = builder(source)
	self.context, self.quirks = context, "no"
	local root = tree.element("html", nothing(), -1, "html")
	self:push(root)
	if context.kind == "html" then
		-- No end tag has this name, as they are in small letters: here none ends the text.
		self.tokens.within, self.tokens.until_name = WITHIN[context.name] or "data", "NONE"
		if context.name == "template" then self.modes[1] = "in template" end
	end
	self:reset_mode()
	local around = context
	--: is(around, Optional(tree.Element))
	while around and not self.form do
		if around.kind == "html" and around.name == "form" then self.form = around end
		around = around.parent
	end
	self:run()
	self:leave_all()
	self:tidy(root)
	for _, content in pairs(self.contents) do self:tidy(content) end
	return root, self.contents
end
--: is_function(M.piece, { String, tree.Element }, { tree.Element, Map(tree.Element, tree.Element) })

return M
