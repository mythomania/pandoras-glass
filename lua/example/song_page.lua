-- The songs, described for a window and a page at once: song_page(view) -> page(look) -> what there is. Looks are in
-- example.song_looks.
local looks = require("ui.looks")
local song_view = require("example.song_view")
local things = require("ui.things")

-- The rules that this description uses.
--: Look = { page = looks.Rule, top = looks.Rule, heading = looks.Rule, field = looks.Rule, button = looks.Rule, menu = looks.Rule, item = looks.Rule, actions = looks.Rule, songs = looks.Rule, song = looks.Rule, title = looks.Rule, artist = looks.Rule, time = looks.Rule, status = looks.Rule, alert = looks.Rule }

local sheets = {}
--: is(sheets, Map(Look, looks.Sheet))
local function sheet_of(look)
	--: is(look, Look)
	local sheet = sheets[look] or looks.sheet({ page = look.page, top = look.top, heading = look.heading, field = look.field, button = look.button,
		menu = look.menu, item = look.item, actions = look.actions, songs = look.songs, song = look.song, title = look.title,
		artist = look.artist, time = look.time, status = look.status, alert = look.alert })
	sheets[look] = sheet
	return sheet
end

local function time(seconds)
	--: is(seconds, Number)
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

return function(view)
	--: is(view, song_view.View)
	local choice = view.choice

	local function alert(look, why)
		--: is(look, Look)
		--: is(why, String)
		return { kind = "text", key = "alert", look = look.alert, live = "alert", text = why }
	end
	--: is_function(alert, { Look, String }, { things.Thing })

	local function song(look, id)
		--: is(look, Look)
		--: is(id, String)
		local one = view:song(id)
		local title = { look = look.title, text = one and one.title or "" }
		--: is(title, things.Cell)
		if view.renames:has(id) then
			local parts, why = { { kind = "field", key = "rename", label = "Title", field = view:title(id), done = function(how) view:close(id, how) end } }, view:problem(id)
			--: is(parts, List(things.Thing))
			if why then parts[2] = alert(look, why) end
			title = { look = look.title, thing = { kind = "group", key = "", children = parts } }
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
			{ key = "rename", text = "Rename", off = choice.count ~= 1, press = function() view:rename() end },
			{ key = "delete", text = "Delete", off = choice.count == 0, press = function() view:delete() end },
		}
	end
	--: is_function(menu, {}, { List(things.Item) })

	local function page(look)
		--: is(look, Look)
		local back, forth, is_open = view:says()
		local text, other, why = view:text(), view:form() == "list" and "tiles" or "list", view:problem()
		local done = view:progress()
		local top = {
			{ kind = "heading", key = "count", text = ("%d songs"):format((view.source.count())) },
			{ kind = "field", key = "search", label = "Search", field = view:search(), search = true },
			{ kind = "group", key = "actions", look = look.actions, label = "Actions", children = {
				-- They say what they would do.
				{ kind = "button", key = "undo", label = "Undo", text = back and "Undo " .. back or "Undo", off = not back and not is_open,
					keys = { "ctrl+z" }, press = function() view:undo(false) end },
				{ kind = "button", key = "redo", label = "Redo", text = forth and "Redo " .. forth or "Redo", off = not forth and not is_open,
					keys = { "ctrl+shift+z", "ctrl+y" }, press = function() view:undo(true) end },
				{ kind = "button", key = "form", text = other == "tiles" and "Tiles" or "List", press = function() view:show_as(other) end },
				{ kind = "button", key = "again", text = "New window", press = view.again },
				{ kind = "text", key = "status", look = look.status, live = "status", text = view:status() },
			} },
		}
		--: is(top, List(things.Thing))
		if done then
			top[#top + 1] = { kind = "text", key = "progress", look = look.status, label = "Being stored", done = done, text = ("%d %%"):format(math.floor(done * 100 + 0.5)) }
		end
		if why then top[#top + 1] = alert(look, why) end
		return { title = "Songs", look = sheet_of(look), top = top, main = { kind = "table", key = "list", name = "Songs", look = look.songs, row_look = look.song,
			columns = { { name = "Title" }, { name = "Artist" }, { name = "Length" } }, source = view.source, row = row_of(look),
			-- What was found is another list, with a place of its own; the whole one is where it was when one comes back.
			shows = text == "" and "songs" or "found " .. text,
			list = view.list, keys = { "enter", "f2", "delete" }, menu = menu } }
	end
	--: is_function(page, { Look }, { things.Page })
	return page
end
