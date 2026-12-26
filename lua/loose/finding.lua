-- All things, those that are shown and those that were put away, the newest first; what has the focus when nothing else is there, so that something
-- can be pasted.
--
--   finding(options) -> { page, pictures, menu, over, chosen, item_at }; options:
--     find(words) -> a source of ids; item(id) -> what there is to say of one; small(item) -> its small picture, or nil until it's there
--     show(ids), delete(ids); undoing: { says, step }
--     said() -> what went wrong last, or ""
--   item_at(paths) -> the id of the one that lies on one of these paths of the tree (ui.input's Dragged), and that path
local changes = require("things.changes")
local controls = require("ui.control")
local elements = require("ui.elements")
local holding = require("loose.holding")
local keeping = require("ui.kept")
local lists = require("ui.list")
local look = require("loose.look").finding
local looks = require("ui.looks")
local paints = require("draw.paint")
local things = require("ui.things")

--: Options = { person = elements.Person, kept = keeping.Kept, now_ms = Function({}, { Number }), find = Function({ String }, { controls.Source }), item = Function({ String }, { Optional(holding.Item) }), small = Function({ holding.Item }, { Optional(paints.Image) }), blank = paints.Image, show = Function({ List(String) }, {}), delete = Function({ List(String) }, {}), undoing = holding.Undoing, said = Function({}, { String }) }

local NAME = "Things"
-- So many letters of a text are seen at most.
local LETTERS = 160

local function rule(name)
	--: is(name, String)
	return look[name] or error("it has no " .. name, 0)
end
--: is_function(rule, { String }, { looks.Rule })
local SMALL, TITLE = rule("small"), rule("title")

return function(o)
	--: is(o, Options)
	local kept, noted, is_over, words, source = o.kept, changes.new(), false, "", o.find("")
	--: is(source, controls.Source)
	local search = kept:field("search", { now_ms = o.now_ms, changed = function(text)
		words = text()
		source = o.find(words)
		noted:wrote("words")
	end })
	-- The list stays the same one when something else is searched for.
	local all = { count = function() return source.count() end, key_at = function(i) return source.key_at(i) end, index_of = function(key) return source.index_of(key) end,
		name = function(key) return source.name(key) end }
	--: is(all, controls.Source)
	local choice = kept:choice("all")
	local list = nil
	--: is(list, Optional(lists.ListBox))
	local function chosen() return list and list:chosen() or {} end
	--: is_function(chosen, {}, { List(String) })
	local made = lists.new({ name = NAME, source = all, asked = kept:asking():of(all), choice = choice, open = o.show, key = function(e)
		if e.key ~= "delete" or e.shift or e.ctrl then return false end
		o.delete(chosen())
		return true
	end })
	list = made
	-- Where Ctrl+V means the things, and not what is searched for.
	made:ask()

	local function row(key)
		--: is(key, String)
		local item = o.item(key)
		if not item then return { { look = SMALL, text = "" }, { look = TITLE, text = "" } } end
		local seen = nil
		--: is(seen, Optional(things.Cell))
		if item.shows == "picture" or item.shows == "film" and item.width > 1 then
			seen = { look = SMALL, thing = { kind = "group", key = "middle", look = look.middle, children = {
				{ kind = "picture", key = "picture", look = look.seen, picture = key, label = item.shows == "film" and "Film" or "Picture" } } } }
		elseif item.shows == "text" then
			local text = item.text or ""
			seen = { look = rule("words"), text = #text > LETTERS and text:sub(1, LETTERS):gsub("[\192-\255]?[\128-\191]*$", "") .. "…" or text }
		elseif item.shows == "tool" then
			seen = { look = rule("tool"), text = "Tool: drag it over something" }
		else
			seen = { look = rule("card"), text = item.shows == "sound" and "♪ Sound" .. (item.when_done and "\nDeleted when done" or "") or item.shows == "film" and "Film" or "File" }
		end
		return { seen, { look = TITLE, text = item.title or " " } }
	end
	--: is_function(row, { String }, { List(things.Cell) })

	local function step(key, name, says, forth, keys)
		--: is(key, String); is(name, String)
		--: is(says, Optional(String))
		--: is(forth, Boolean)
		--: is(keys, List(String))
		return { kind = "button", key = key, text = says and name .. " " .. says or name, off = not says, press = function() o.undoing.step(forth) end, keys = keys }
	end
	--: is_function(step, { String, String, Optional(String), Boolean, List(String) }, { things.Thing })
	local function page()
		noted:read("words")
		noted:read("over")
		local back, forth = o.undoing.says()
		local said = o.said()
		-- Tools are there from the start.
		local is_empty = all.count() < 8
		for i = 1, is_empty and all.count() or 0 do
			local key = all.key_at(i)
			local item = key and o.item(key)
			if item and item.shows ~= "tool" then is_empty = false end
		end
		if said == "" and is_empty and (words == "" or all.count() == 0) then
			said = words == "" and "There is nothing yet. Paste something with Ctrl+V, or drop it here." or "Nothing has these words."
		end
		return { title = NAME, look = look, top = {
			{ kind = "group", key = "line", look = look.line, children = {
				{ kind = "field", key = "search", look = look.search, label = "Search", search = true, field = search },
				{ kind = "group", key = "actions", look = look.actions, children = { step("undo", "Undo", back, false, { "ctrl+z" }),
					step("redo", "Redo", forth, true, { "ctrl+shift+z", "ctrl+y" }) } } } },
			{ kind = "text", key = "said", look = look.said, text = said, live = "status" } },
			main = { kind = "table", key = "all", look = look.table, row_look = look.row, states = { is_over and "over" or nil }, name = NAME, columns = { { name = "What it is" }, { name = "Name" } },
				source = all, shows = words, row = row, list = made, keys = { "delete" }, menu = function()
					local ids = chosen()
					return { { key = "show", text = "Show", press = function() o.show(ids) end, off = #ids == 0 }, { key = "delete", text = "Delete", press = function() o.delete(ids) end, off = #ids == 0 } }
				end } }
	end
	--: is_function(page, {}, { things.Page })
	return { page = page, chosen = chosen, over = function(now)
			--: is(now, Boolean)
			if now ~= is_over then
				is_over = now
				noted:wrote("over")
			end
		end, pictures = function(name)
			--: is(name, String)
			local item = o.item(name)
			return item and o.small(item) or o.blank
		end, item_at = function(paths)
			--: is(paths, List(String))
			for _, path in ipairs(paths) do
				-- The line itself is around what was pressed in it.
				local at = path
				while at ~= "" do
					local around, id = at:match("^(.*)/([^/]*)$")
					if id and o.item(id) then return id, at end
					at = around or ""
				end
			end
			return nil, nil
		end }
end
