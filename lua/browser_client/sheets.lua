-- The style sheets of looks that are only known in the page, such as those of the person's own settings. The server's policy allows no style in the HTML, but these.
--
--   sheets.new(browser, pictures, root) -> wear(page) -> whether the page looks different now. pictures(name): of the pictures that a look names. root: the article that the page is in
local browsers = require("web.browser")
local controls = require("ui.control")
local filling_css = require("ui.object_fit_css")
local looks = require("ui.style_sheets")
local styles = require("ui.styles")
local things = require("ui.page_description")
local weak = require("web.weak_map")

local M = {}

--: Known = { name = String }
--: Shared = { all = Map(String, Known) }

-- What the style sheet depends on, besides the look: which kinds of things there are.
local function kinds(thing)
	--: is(thing, things.PageElement)
	--: returns(String)
	local look = thing.style_rule
	local name = thing.discriminator .. " " .. (look and look.name or "")
	if thing.discriminator == "heading" and (thing.heading_level or 1) > 1 then name = name .. " below" else end
	if thing.discriminator ~= "group" then return name end
	local all = {} --: is(all, List(String))
	for i, one in ipairs(thing.children) do all[i] = kinds(one) end
	return name .. "(" .. table.concat(all, ",") .. ")"
end

-- Those of pages that are one of several, which share them.
local shared = weak.create() --: is(shared, weak.WeakTable(looks.Sheet, Shared))
local count = 0

-- What is in the rows of its main table says so in its rules, and isn't asked for only to be looked at here.
local function without_rows(page)
	--: is(page, things.Page)
	--: returns(things.Page)
	local main = page.main --: is(main, things.PageElement)
	if main.discriminator ~= "table" then return page end
	local source = main.source
	local empty = { count = function() return 0 end, key_at = function() return nil end, index_of = function() return nil, false end, name = function(id) return source.name(id) end, is_partially_loaded = source.is_partially_loaded } --: is(empty, controls.Source)
	local whole = { like = main.like, discriminator = "table", key = main.key, style_rule = main.style_rule, states = main.states, row_look = main.row_look, name = main.name, columns = main.columns, source = empty, content_key = main.content_key, row = main.row, can_drag = main.can_drag, row_states = main.row_states, list = main.list, keys = main.keys, menu = main.menu } --: is(whole, things.Table)
	return { menu = page.menu, title = page.title, style_sheet = page.style_sheet, top = page.top, main = whole, sidebar = page.sidebar, dialogs = page.dialogs }
end

function M.new(browser, pictures, root)
	--: is(browser, browsers.Window); is(pictures, filling_css.Pictures); is(root, browsers.Element)
	--: returns(Function({ things.Page }, { Boolean }))
	local worn = nil --: is(worn, Optional(String))
	return function(page)
		--: is(page, things.Page)
		local names, of = { kinds(page.main) }, shared.get(page.style_sheet) or { all = {} } --: is(names, List(String)); is(of, Shared)
		local side = page.sidebar
		if side then names[#names + 1] = kinds(side) end
		for _, one in ipairs(page.top) do names[#names + 1] = kinds(one) end
		for _, dialog in ipairs(page.dialogs or {}) do for _, one in ipairs(dialog.children) do names[#names + 1] = kinds(one) end end
		shared.set(page.style_sheet, of)
		local key = table.concat(names, ",")
		local known = of.all[key]
		if not known then
			count = count + 1
			local new = { name = "look" .. count } --: is(new, Known)
			known = new
			local sheet = browser.CSSStyleSheet.new()
			sheet.replaceSync(styles.css(without_rows(page), pictures, "." .. known.name))
			of.all[key] = known
			browser.document.adoptedStyleSheets.push(sheet)
		end
		if worn == known.name then return false end
		if worn then root.classList.toggle(worn, false) end
		worn = known.name
		root.classList.toggle(worn, true)
		return true
	end
end

return M
