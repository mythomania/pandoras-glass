-- The songs, described for a window and a page at once: song_page(view) -> page(look) -> what there is. Looks are in
-- example.song_looks.
local looks = require("ui.looks")
local song_view = require("example.song_view")
local things = require("ui.things")

-- The rules that this description uses.
--: Look = { page = looks.Rule, top = looks.Rule, heading = looks.Rule, field = looks.Rule, button = looks.Rule, menu = looks.Rule, item = looks.Rule, actions = looks.Rule, songs = looks.Rule, song = looks.Rule, title = looks.Rule, artist = looks.Rule, time = looks.Rule }

local sheets = {}
--: is(sheets, Map(Look, looks.Sheet))
local function sheet_of(look)
	--: is(look, Look)
	local sheet = sheets[look] or looks.sheet({ page = look.page, top = look.top, heading = look.heading, field = look.field, button = look.button,
		menu = look.menu, item = look.item, actions = look.actions, songs = look.songs, song = look.song, title = look.title,
		artist = look.artist, time = look.time })
	sheets[look] = sheet
	return sheet
end

local function time(seconds)
	--: is(seconds, Number)
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

return function(view)
	--: is(view, song_view.View)
	local songs, choice = view.songs, view.choice

	local function song(look, id)
		--: is(look, Look)
		--: is(id, String)
		local one = songs:get(id)
		local title = { look = look.title, text = one and one.title or "" }
		--: is(title, things.Cell)
		if view.renames:has(id) then
			title = { look = look.title, field = { kind = "field", key = "rename", label = "Title", field = view:title(id),
				done = function(how) view:close(id, how) end } }
		end
		return { title, { look = look.artist, text = one and one.artist or "" }, { look = look.time, text = time(one and one.seconds or 0) } }
	end
	--: is_function(song, { Look, String }, { List(things.Cell) })
	-- Always the same function for a look, as another one means that the rows have to be made again.
	local rows = {}
	--: is(rows, Map(Look, Function({ String }, { List(things.Cell) })))
	local function row_of(look)
		--: is(look, Look)
		local row = rows[look] or function(id) return song(look, id) end
		rows[look] = row
		return row
	end
	--: is_function(row_of, { Look }, { Function({ String }, { List(things.Cell) }) })

	local function menu()
		return {
			{ kind = "button", key = "rename", text = "Rename", off = choice.count ~= 1, press = function() view:open(view.list:chosen()) end },
			{ kind = "button", key = "delete", text = "Delete", off = choice.count == 0, press = function() songs:delete(view.list:chosen()) end },
		}
	end
	--: is_function(menu, {}, { List(things.Button) })

	local function page(look)
		--: is(look, Look)
		local back, forth = songs:says()
		local text, other = view.shown:looks_for(), view:form() == "list" and "tiles" or "list"
		return { title = "Songs", look = sheet_of(look), top = {
			{ kind = "heading", key = "count", text = view.source.count() .. " songs" },
			{ kind = "field", key = "search", label = "Search", field = view:search(), search = true },
			{ kind = "group", key = "actions", look = look.actions, label = "Actions", children = {
				-- They say what they would do.
				{ kind = "button", key = "undo", label = "Undo", text = back and "Undo " .. back or "Undo", off = not back,
					keys = { "ctrl+z" }, press = function() view:undo(false) end },
				{ kind = "button", key = "redo", label = "Redo", text = forth and "Redo " .. forth or "Redo", off = not forth,
					keys = { "ctrl+shift+z", "ctrl+y" }, press = function() view:undo(true) end },
				{ kind = "button", key = "form", text = other == "tiles" and "Tiles" or "List", press = function() view:show_as(other) end },
				{ kind = "button", key = "again", text = "New window", press = view.again },
			} },
		}, main = { kind = "table", key = "list", name = "Songs", look = look.songs, row_look = look.song,
			columns = { { name = "Title" }, { name = "Artist" }, { name = "Length" } }, source = view.source, row = row_of(look),
			-- What was found is another list, with a place of its own; the whole one is where it was when one comes back.
			shows = text == "" and "songs" or "found " .. text,
			list = view.list, keys = { "enter", "f2", "delete" }, menu = menu } }
	end
	--: is_function(page, { Look }, { things.Page })
	return page
end
