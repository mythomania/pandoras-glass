-- The style sheets of looks that are only known in the page, such as those of the person's own settings. The server's policy allows no style in the HTML, but these.
--
--   sheets.new(browser, pictures, root) -> wear(page) -> whether the page looks different now. pictures(name): of the pictures that a look names. root: the article that the page is in
local browsers = require("web.browser")
local controls = require("ui.control")
local filling_css = require("ui.filling_css")
local looks = require("ui.looks")
local styles = require("ui.styles")
local things = require("ui.things")
local weak = require("web.weak")

local M = {}

--: Known = { name = String }
--: Shared = { all = Map(String, Known) }

-- What the style sheet depends on, besides the look: which kinds of things there are.
local function kinds(thing)
	--: is(thing, things.Thing)
	local look = thing.look
	local name = thing.kind .. " " .. (look and look.name or "")
	if thing.kind ~= "group" then return name end
	local all = {} --: is(all, List(String))
	for i, one in ipairs(thing.children) do all[i] = kinds(one) end
	return name .. "(" .. table.concat(all, ",") .. ")"
end
--: is_function(kinds, { things.Thing }, { String })

-- Those of pages that are one of several, which share them.
local shared = weak.create() --: is(shared, weak.Weak(looks.Sheet, Shared))
local count = 0

-- What is in the rows of its main table says so in its rules, and isn't asked for only to be looked at here.
local function without_rows(page)
	--: is(page, things.Page)
	local main = page.main --: is(main, things.Thing)
	if main.kind ~= "table" then return page end
	local source = main.source
	local empty = { count = function() return 0 end, key_at = function() return nil end, index_of = function() return nil, false end, name = function(id) return source.name(id) end, is_far = source.is_far } --: is(empty, controls.Source)
	local whole = { like = main.like, kind = "table", key = main.key, look = main.look, states = main.states, row_look = main.row_look, name = main.name, columns = main.columns, source = empty, shows = main.shows, row = main.row, can_drag = main.can_drag, row_states = main.row_states, list = main.list, keys = main.keys, menu = main.menu } --: is(whole, things.Table)
	return { menu = page.menu, title = page.title, look = page.look, top = page.top, main = whole, side = page.side, dialogs = page.dialogs }
end
--: is_function(without_rows, { things.Page }, { things.Page })

function M.new(browser, pictures, root)
	--: is(browser, browsers.Window); is(pictures, filling_css.Pictures); is(root, browsers.Element)
	local worn = nil --: is(worn, Optional(String))
	return function(page)
		--: is(page, things.Page)
		local names, of = { kinds(page.main) }, shared.get(page.look) or { all = {} } --: is(names, List(String)); is(of, Shared)
		local side = page.side
		if side then names[#names + 1] = kinds(side) end
		for _, one in ipairs(page.top) do names[#names + 1] = kinds(one) end
		for _, dialog in ipairs(page.dialogs or {}) do for _, one in ipairs(dialog.children) do names[#names + 1] = kinds(one) end end
		shared.set(page.look, of)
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
--: is_function(M.new, { browsers.Window, filling_css.Pictures, browsers.Element }, { Function({ things.Page }, { Boolean }) })

return M
