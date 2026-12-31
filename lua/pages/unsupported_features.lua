-- What of a page is outside of what we show like a browser, said before anything is laid out: found by the same code that shows it, so there is no second list that could miss something.
--
--   outside.of(page, sheets, options) -> Report. sheets: pages.styles'. options.setting: where it is to be shown; options.is_any_width: for every width that the page asks about, not only for this;
--     options.is_any_look: in the light and in the dark look
--   report.items: what isn't shown as it is meant to be, the most frequent first. report.pointed: what only counts while somebody points at something or has it chosen
--   report.wanted: the addresses that it asks for: { address, what: "picture", "style", "font", "frame" or "media" }. report.has_scripts: it has some, which nothing here runs
--   outside.said(report) -> a line for people, or nil if all of it is inside
local casing = require("pages.text_transform")
local boxes = require("pages.box_tree")
local formulas = require("pages.formulas")
local media = require("pages.media")
local styles = require("pages.styles")
local tree = require("pages.dom_tree")

local M = {}

--: local Element = tree.Element
-- why: "" if it's outside by itself, else what it depends on that isn't known. sheet, line, from_byte: where the first of them is written (pages.styles). count: how many elements it's about.
--: Item = { what = String, why = String, sheet = String, line = Number, from_byte = Number, count = Number }
--: Wanted = { address = String, what = OneOf("picture", "style", "font", "frame", "media") }
--: Report = { items = List(Item), pointed = List(Item), wanted = List(Wanted), has_scripts = Boolean }
--: Options = { setting = media.Setting, is_any_width = Boolean, is_any_look = Boolean }

-- Elements that show something which we don't draw, whatever their style is.
local SPECIAL = { iframe = "frame", frame = "frame", frameset = "", object = "media", embed = "media", video = "media", audio = "media", canvas = "", svg = "", marquee = "", select = "", textarea = "", button = "", progress = "", meter = "", fieldset = "",
	legend = "", applet = "", portal = "frame", keygen = "", bgsound = "" }
--: is(SPECIAL, Map(String, String))
local TICKED = { checkbox = true, radio = true, hidden = true, image = true }
--: is(TICKED, Set(String))
local SCRIPTS = { [""] = true, module = true, ["text/javascript"] = true, ["application/javascript"] = true, ["text/ecmascript"] = true, ["application/ecmascript"] = true }
--: is(SCRIPTS, Set(String))

function M.find(page, sheets, options)
	--: is(page, tree.Page); is(sheets, styles.Sheets); is(options, Options)
	--: returns(Report)
	local found, order, pointed_order, wanted, has_scripts = {}, {}, {}, {}, false
	--: is(found, Map(String, Item)); is(order, List(Item)); is(pointed_order, List(Item)); is(wanted, List(Wanted))
	-- Which elements each is about, so that an element counts once, however many widths there are.
	local counted = {}
	--: is(counted, Map(Item, Set(Element)))
	local function add(what, why, place, element, is_pointed)
		--: is(what, String); is(why, String); is(place, styles.Place); is(element, Element); is(is_pointed, Boolean)
		--: returns()
		local key = what .. "\0" .. why .. (is_pointed and "\1" or "\0") .. place.sheet .. (place.sheet == "" and "" or "\0" .. place.from_byte)
		local known = found[key]
		local item = known or { what = what, why = why, sheet = place.sheet, line = place.line, from_byte = place.from_byte, count = 0 }
		--: is(item, Item)
		local seen = counted[item] or {}
		if not seen[element] then
			seen[element] = true
			item.count = item.count + 1
		end
		counted[item] = seen
		if not known then
			found[key] = item
			if is_pointed then pointed_order[#pointed_order + 1] = item else order[#order + 1] = item end
		end
	end
	local function add_marks(marks, element)
		--: is(marks, List(styles.Mark)); is(element, Element)
		--: returns()
		for _, mark in ipairs(marks) do add(mark.what, mark.why, mark.place, element, mark.is_pointed) end
	end
	local function here(element)
		--: is(element, Element)
		--: returns(styles.Place)
		return { sheet = "", line = 0, from_byte = element.start_byte }
	end
	local asked = {}
	--: is(asked, Set(String))
	local function want(address, what)
		--: is(address, Optional(String)); is(what, OneOf("picture", "style", "font", "frame", "media"))
		--: returns()
		if address and address ~= "" and not address:find("^[dD][aA][tT][aA]:") and not asked[what .. address] then
			asked[what .. address] = true
			wanted[#wanted + 1] = { address = address, what = what }
		end
	end

	-- What an element is by itself, whatever the width.
	local function look_at(element)
		--: is(element, Element)
		--: returns()
		local own, name = element.attributes, element.name
		if element.element_namespace == "svg" then
			if name == "svg" then add("<svg>", "", here(element), element, false) end
		elseif element.element_namespace == "math" then
			if name == "math" then for _, one in ipairs(formulas.find_unsupported_features(element)) do add(one.what, "", here(one.element), one.element, false) end end
		else
			local special = SPECIAL[name]
			if name == "script" then
				if SCRIPTS[(own.type or ""):lower()] then has_scripts = true end
			elseif special then
				add("<" .. name .. ">", "", here(element), element, false)
				if special == "frame" then want(own.src, "frame") elseif special == "media" then want(own.src or own.data, "media") end
			elseif name == "input" then
				local kind = (own.type or "text"):lower()
				if not TICKED[kind] then add('<input type="' .. kind .. '">', "", here(element), element, false) end
				if kind == "image" then want(own.src, "picture") end
			elseif name == "img" then
				want(own.src, "picture")
				if own.srcset then add("srcset", "", here(element), element, false) end
				if own.usemap then add("usemap", "", here(element), element, false) end
			elseif name == "table" then
				if own.rules then add('<table rules="' .. own.rules .. '">', "", here(element), element, false) end
				if own.frame then add('<table frame="' .. own.frame .. '">', "", here(element), element, false) end
			elseif name == "picture" then
				for _, node in ipairs(element.child_nodes) do
					if node.discriminator == "element" and node.name == "source" then add("<source> in <picture>", "", here(node), node, false) else end
				end
			elseif name == "link" and (own.rel or ""):lower():find("stylesheet", 1, true) then want(own.href, "style") end
		end
	end

	local elements = { page.root }
	--: is(elements, List(Element))
	for _, element in ipairs(tree.list_descendant_elements(page.root)) do elements[#elements + 1] = element end
	local widths = { options.setting.w }
	--: is(widths, List(Number))
	if options.is_any_width then
		-- One of each stretch between two widths that the page names.
		local all = styles.list_width_breakpoints(sheets, options.setting)
		if #all > 0 then
			widths = { math.max(1, (all[1] or 1) - 1) }
			for i, one in ipairs(all) do
				widths[#widths + 1] = one
				-- What begins only after it.
				local after = all[i + 1]
				if not after or after - one > 1 then widths[#widths + 1] = one + 1 end
			end
		end
	end
	local looks = { options.setting.is_dark }
	--: is(looks, List(Boolean))
	if options.is_any_look then looks = { false, true } end
	local families = {}
	--: is(families, Set(String))
	for _, w in ipairs(widths) do
		for _, is_dark in ipairs(looks) do
			local styling = styles.create_styling(sheets, { w = w, h = options.setting.h, screen_w = math.max(w, options.setting.screen_w), screen_h = options.setting.screen_h, density = options.setting.density, is_dark = is_dark, text_px = options.setting.text_px, zero = options.setting.zero })
			local hidden = {}
			--: is(hidden, Set(Element))
			for _, element in ipairs(elements) do
				local parent = element.parent
				if parent and hidden[parent] then hidden[element] = true
				else
					local one = styling.of(element)
					local style = one.style
					add_marks(one.marks, element)
					if element.name == "script" or element.name == "link" then look_at(element)
					elseif style.display ~= "none" then
						look_at(element)
						for _, family in ipairs(style.families) do families[family:lower()] = true end
						if style.transform ~= "none" and not casing.is_known(boxes.language(element)) then add("text-transform: " .. style.transform, 'lang="' .. (boxes.language(element) or "") .. '"', here(element), element, false) end
						for _, which in ipairs({ "before", "after" }) do
							local beside = styling.beside(element, which == "before" and "before" or "after")
							if beside then add_marks(beside.marks, element) end
						end
						-- What the page says of parts of a formula isn't seen by the formula.
						local said = element.element_namespace == "math" and element.name ~= "math" and #one.marks == 0 and styling.said_of(element) or nil
						if said then add(said, "<" .. element.name .. ">", here(element), element, false) end
					end
					if style.display == "none" then hidden[element] = true end
				end
			end
		end
	end
	for _, face in ipairs(sheets.faces) do
		if families[face.family:lower()] then
			local is_here = false
			for _, address in ipairs(face.addresses) do
				is_here = is_here or address:find("^[dD][aA][tT][aA]:") ~= nil
				want(address, "font")
			end
			-- One that isn't loaded is missing like a picture, and that is said there.
			if is_here then add(face.mark.what, "", face.mark.place, page.root, false) end
		end
	end
	for _, mark in ipairs(sheets.marks) do add(mark.what, mark.why, mark.place, page.root, mark.is_pointed) end
	for _, address in ipairs(sheets.missing) do want(address, "style") end
	local function sorted(list)
		--: is(list, List(Item))
		--: returns(List(Item))
		local places = {}
		--: is(places, Map(Item, Number))
		for i, one in ipairs(list) do places[one] = i end
		table.sort(list, function(a, b)
			--: is(a, Item); is(b, Item)
			if a.count ~= b.count then return a.count > b.count end
			return (places[a] or 0) < (places[b] or 0)
		end)
		return list
	end
	return { items = sorted(order), pointed = sorted(pointed_order), wanted = wanted, has_scripts = has_scripts }
end

function M.summarize(report)
	--: is(report, Report)
	--: returns(Optional(String))
	if #report.items == 0 then return nil end
	local names, seen = {}, {}
	--: is(names, List(String)); is(seen, Set(String))
	for _, one in ipairs(report.items) do
		local text = one.what:gsub("%s+", " ")
		if #text > 40 then text = text:sub(1, 37):gsub("[\192-\255]?[\128-\191]*$", "") .. "…" end
		if not seen[text] then
			seen[text] = true
			names[#names + 1] = text
		end
	end
	local shown = math.min(3, #names)
	return "Not fully supported on this page: " .. table.concat(names, ", ", 1, shown) .. (#names > shown and " and " .. #names - shown .. " more" or "")
end

return M
