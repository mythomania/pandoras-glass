-- 100,000 songs: search, choose, rename and delete them, and take each of that back. It has no window of its own.
--
--   program(options) -> { root, kept, here, songs, search, out }
--     root, kept, here: for ui.window or ui.trial. songs: the thing, which knows of no UI.
--     out() -> all that the person has done and where they are, as plain data; given as `saved` to another program, that
--       one goes on from there.
local arrange = require("ui.arrange")
local behaviors = require("ui.behaviors")
local changes = require("things.changes")
local elements = require("ui.elements")
local fields = require("ui.field")
local heres = require("ui.here")
local keeping = require("ui.kept")
local lists = require("ui.list")
local sorted = require("things.sorted")

local floor = math.floor

-- The songs --------------------------------------------------------------------------------

--: Song = { id = String, title = String, artist = String, seconds = Number }
-- What was done, in words, and to which songs. before, after: titles.
--: Renamed = { kind = "rename", says = String, ids = List(String), before = String, after = String }
--: Deleted = { kind = "delete", says = String, ids = List(String) }
--: Done = OneOf(Renamed, Deleted)
--: History = { done = List(Done), undone = List(Done) }

local Songs = {}
Songs.__index = Songs

-- changes: the id of a song is written when it is another one, gone or back; "history" when something else can be undone.
local function new_songs(list)
	--: is(list, List(Song))
	local order, there, gone, done, undone = {}, {}, {}, {}, {}
	--: is(order, List(String))
	--: is(there, Map(String, Song))
	--: is(gone, Map(String, Song))
	--: is(done, List(Done))
	--: is(undone, List(Done))
	for i, song in ipairs(list) do order[i], there[song.id] = song.id, song end
	return setmetatable({ order = order, there = there, gone = gone, done = done, undone = undone, changes = changes.new() },
		Songs)
end

function Songs:get(id)
	--: is(id, String)
	self.changes:read(id)
	return self.there[id]
end

function Songs:ids()
	local ids = {}
	--: is(ids, List(String))
	for _, id in ipairs(self.order) do
		if self.there[id] then ids[#ids + 1] = id end
	end
	return ids
end

-- Does what is described, or takes it back.
local function apply(self, what, back)
	--: is(self, Songs)
	--: is(what, Done)
	--: is(back, Boolean)
	for _, id in ipairs(what.ids) do
		local song = self.there[id]
		if what.kind == "rename" then
			if song then
				local new = { id = id, title = back and what.before or what.after, artist = song.artist, seconds = song.seconds }
				--: is(new, Song)
				self.there[id] = new
			end
		elseif back then
			self.there[id], self.gone[id] = self.gone[id], nil
		else
			self.gone[id], self.there[id] = song, nil
		end
		self.changes:wrote(id)
	end
	self.changes:wrote("history")
end

local function do_it(self, what)
	--: is(self, Songs)
	--: is(what, Done)
	self.done[#self.done + 1] = what
	self.undone = {}
	apply(self, what, false)
end

function Songs:rename(id, title)
	--: is(id, String)
	--: is(title, String)
	local song = self.there[id]
	if not song or song.title == title then return end
	local what = { kind = "rename", says = "rename " .. fields.quote(song.title) .. " to " .. fields.quote(title), ids = { id },
		before = song.title, after = title }
	--: is(what, Renamed)
	do_it(self, what)
end

function Songs:delete(ids)
	--: is(ids, List(String))
	local first = self.there[ids[1] or ""]
	if not first then return end
	local what = { kind = "delete", says = "delete " .. (#ids == 1 and fields.quote(first.title) or #ids .. " songs"), ids = ids }
	--: is(what, Deleted)
	do_it(self, what)
end

-- What undo would take back and redo would do again, in words, or nil.
function Songs:says()
	self.changes:read("history")
	local done, undone = self.done[#self.done], self.undone[#self.undone]
	return done and done.says, undone and undone.says
end

-- Returns the ids of the songs that are different now.
function Songs:undo(redo)
	--: is(redo, Boolean)
	local from, to = self.done, self.undone
	if redo then from, to = to, from end
	local what = table.remove(from)
	if not what then return {} end
	to[#to + 1] = what
	apply(self, what, not redo)
	return what.ids
end
--: is_function(Songs.undo, { Songs, Boolean }, { List(String) })

-- The songs are the same at each start, so what was done to them says what they are now.
local function restore(self, history)
	--: is(self, Songs)
	--: is(history, History)
	for _, what in ipairs(history.done) do
		self.done[#self.done + 1] = what
		apply(self, what, false)
	end
	for _, what in ipairs(history.undone) do self.undone[#self.undone + 1] = what end
end

local FIRST = { "Blue", "Night", "Slow", "Paper", "Glass", "Winter", "Golden", "Lost", "Silent", "Electric", "Salt", "Northern" }
local SECOND = { "River", "Train", "Garden", "Letters", "Machine", "Harbor", "Mirrors", "Sunday", "Orchard", "Signal", "Lanterns" }
local ARTISTS = { "Mara Lind", "The Oaks", "Yuki Arai", "Tomas Reyes", "Field & Wire", "Ada Moss", "Low Tide", "Ines Okafor" }

local function invented(count)
	--: is(count, Number)
	local list = {}
	--: is(list, List(Song))
	for i = 1, count do
		local k = i * 7919
		list[i] = { id = "s" .. i, seconds = 90 + k % 300, artist = ARTISTS[floor(k / 5) % #ARTISTS + 1] or "",
			title = (FIRST[k % #FIRST + 1] or "") .. " " .. (SECOND[floor(k / 12) % #SECOND + 1] or "") .. " " .. i }
	end
	return list
end

-- The look ---------------------------------------------------------------------------------

local INK, PALE, SOFT, CARET, LINE = 0xff20242b, 0xff6b7280, 0xffb9d3ff, 0xffd0402b, 0xffc3c9d4
local ACCENT = 0xff2f6fde

-- args: color, corner radius, width of the border
local function plate(list, w, h, args)
	list:round_rect(0, 0, w, h, args[2] or 0, args[1] or 0, args[3] or 0, LINE)
end
--: is(plate, elements.Draw)

-- args: 1 if the button does nothing
local function button_plate(list, w, h, args, status)
	local off = args[1] == 1
	local color = off and 0xfff4f5f8 or status.pressed and 0xffd3d9e4 or status.hovered and 0xffeef1f6 or 0xffffffff
	local ring = status.focused and status.by_key
	list:round_rect(0, 0, w, h, 8, color, ring and 2 or 1, ring and ACCENT or LINE)
end
--: is(button_plate, elements.Draw)

-- Behind a song; args: 1 if it is chosen, 1 if the keys act on it.
local function mark(list, w, h, args)
	if args[1] == 1 then list:fill(0, 0, w, h, 0xffdbe7ff) end
	if args[2] == 1 then list:fill(0, 0, 3, h, ACCENT) end
end
--: is(mark, elements.Draw)

local function time(seconds)
	--: is(seconds, Number)
	return ("%d:%02d"):format(floor(seconds / 60), seconds % 60)
end

local PAGE, BOX, ROW = arrange.behind(16, 16), arrange.behind(10, 6), arrange.behind(12, 6)
local PARTS, SIDE = arrange.column(12, { 0, 0, 0, 1 }), arrange.row(12, { 1 })

local function on(color, radius, border, margin, el)
	--: is(color, Number)
	--: is(radius, Number)
	--: is(border, Number)
	--: is(margin, elements.Arrange)
	--: is(el, elements.Element)
	return { kind = "group", arrange = margin, children = {
		{ kind = "drawing", draw = plate, args = { color, radius, border }, w = 0, h = 0 }, el } }
end
--: is_function(on, { Number, Number, Number, elements.Arrange, elements.Element }, { elements.Element })

-- The program ------------------------------------------------------------------------------

--: Saved = { songs = History, ui = keeping.Saved }
--: Options = { person = elements.Person, now_ms = Function({}, { Number }), count = Number, saved = Optional(Saved) }

return function(o)
	--: is(o, Options)
	local person, part, saved = o.person, elements.part, o.saved
	local songs, kept, here = new_songs(invented(o.count)), keeping.new(saved and saved.ui), heres.new()
	local body, small, large = person.style(16), person.style(13), person.style(22)

	local shown = sorted.new(songs.changes, function() return songs:ids() end, function(id)
		local song = songs.there[id]
		return song and song.title
	end)
	local search = kept:field("search", { style = body, now_ms = o.now_ms, changed = function(text) shown:find(text) end })
	shown:find(search.editor.text)
	-- Only now, so that shown knows where the songs were that are deleted.
	if saved then restore(songs, saved.songs) end
	if not saved then search:ask() end

	local source = {
		count = function() return shown:count() end,
		key_at = function(i) return shown:key_at(i) end,
		index_of = function(id) return shown:index_of(id) end,
		name = function(id)
			local song = songs:get(id)
			return song and song.title .. ", " .. song.artist or ""
		end,
	}
	--: is(source, elements.Source)
	local choice = kept:choice("songs")

	-- Which songs are being renamed. Their half-typed titles are kept under "rename/" and the song.
	local renames = kept:choice("renames")
	local function title_field(id)
		--: is(id, String)
		return kept:field("rename/" .. id, { style = body, now_ms = o.now_ms, text = (songs.there[id] or { title = "" }).title })
	end
	local function open(id)
		--: is(id, String)
		if renames.keys[id] or not songs.there[id] then return end
		local field = title_field(id)
		field.editor:select_all()
		field:ask()
		renames:set(id, true)
	end
	local function close(id, save)
		--: is(id, String)
		--: is(save, Boolean)
		local text = title_field(id).editor.text
		renames:set(id, false)
		kept:forget("rename/" .. id)
		if save and text:find("%S") then songs:rename(id, text) end
	end

	-- Afterwards one sees what has changed, even if a search had left it out.
	local function undo(redo)
		--: is(redo, Boolean)
		local ids = songs:undo(redo)
		local first = ids[1]
		if not first then return end
		local _, there = shown:index_of(first)
		if not there and songs.there[first] then
			search.editor:set_text("")
			search:touched()
		end
		choice:only(ids)
	end
	local function song_undo()
		local back, forth = songs:says()
		return { back = back, forth = forth, run = undo }
	end
	--: is_function(song_undo, {}, { heres.Undo })

	local list = lists.new({ name = "Songs", source = source, choice = choice, open = open,
		remove = function(ids) songs:delete(ids) end })

	local function title(id)
		local song = songs:get(id)
		if renames:has(id) then
			local field = title_field(id)
			return { kind = "text", key = "rename", text = field.editor.text, style = body, color = INK, editor = field.editor,
				stamp = field:shown(), selection = SOFT, caret = CARET, is = behaviors.edit({ name = "Title", field = field,
				undo = behaviors.typing(field), done = function(save) close(id, save) end }) }
		end
		return { kind = "text", text = song and song.title or "", style = body, color = INK }
	end
	--: is_function(title, { String }, { elements.Element })

	local function song_row(id)
		local song = songs:get(id)
		return { kind = "group", arrange = ROW, is = list:option(id), children = {
			{ kind = "drawing", w = 0, h = 0, draw = mark, args = { choice:has(id) and 1 or 0, list:active(id) and 1 or 0 } },
			{ kind = "group", arrange = SIDE, children = {
				part("title", title, id),
				{ kind = "text", text = song and song.artist or "", style = small, color = PALE },
				{ kind = "text", text = time(song and song.seconds or 0), style = small, color = PALE },
			} },
		} }
	end
	--: is_function(song_row, { String }, { elements.Element })

	local function search_field()
		return on(0xffffffff, 8, 1, BOX, { kind = "text", key = "field", text = search.editor.text, style = body, color = INK,
			editor = search.editor, stamp = search:shown(), selection = SOFT, caret = CARET,
			is = behaviors.edit({ name = "Search", field = search, undo = behaviors.typing(search) }) })
	end
	--: is_function(search_field, { String }, { elements.Element })

	local function how_many()
		return { kind = "text", text = source.count() .. " songs", style = large, color = INK }
	end
	--: is_function(how_many, { String }, { elements.Element })

	-- Says what it would do; name: "Undo" or "Redo".
	local function button(name)
		local redo = name == "Redo"
		local says = here:says(redo)
		return { kind = "group", key = "button", arrange = BOX, children = {
			{ kind = "drawing", w = 0, h = 0, draw = button_plate, args = { says and 0 or 1 } },
			{ kind = "text", text = name .. (says and " " .. says or ""), style = small, color = says and INK or PALE },
		}, is = behaviors.button({ name = name, disabled = not says, stays = true, press = function() here:run(redo) end }) }
	end
	--: is_function(button, { String }, { elements.Element })

	local function songs_list()
		-- What was found is another list, with a place of its own; the whole one is where it was when one comes back.
		local text = shown:looks_for()
		return { kind = "view", key = text == "" and "songs" or "found " .. text, source = source,
			item = song_row, fill = arrange.lines, is = list:is() }
	end
	--: is_function(songs_list, { String }, { elements.Element })

	local function root()
		return on(0xfff4f5f8, 0, 0, PAGE, { kind = "group", arrange = PARTS,
			is = { role = "application", name = "Songs", undo = song_undo() },
			children = {
				part("how many", how_many),
				part("search", search_field),
				-- Far apart, so that whoever presses one again and again never meets the other as their words change.
				{ kind = "group", arrange = SIDE, children = { part("undo", button, "Undo"), part("redo", button, "Redo") } },
				part("list", songs_list),
			} })
	end
	--: is_function(root, { String }, { elements.Element })

	return { root = root, kept = kept, here = here, songs = songs, search = search, shown = shown, choice = choice, open = open,
		out = function()
			local out = { songs = { done = songs.done, undone = songs.undone }, ui = kept:out() }
			--: is(out, Saved)
			return out
		end }
end
