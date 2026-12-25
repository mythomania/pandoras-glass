-- One way into the songs, for the examples: what is searched, chosen and being renamed in one window, and what the keys do.
-- It knows no looks. Two looks of the same view meet only here and in the names that they give their elements: "search"
-- for the field, "list" for what is around the view of the songs.
--
--   song_view.new(options) -> view
--   view:search(), view:title(id) -> field; title: of a song that is being renamed
--   view:looks_for() -> what is searched for; view.source: the songs that have it in their title
--   view:close(id, how): the renaming is over, as ui.behaviors' edit says
--   view:undo(redo): the songs that changed are chosen afterwards and in sight, even if a search had left them out
--   view:form() -> "list" or "tiles"; view:show_as(form): the same view, in another form
local changes = require("things.changes")
local controls = require("ui.control")
local fields = require("ui.field")
local keeping = require("ui.kept")
local lists = require("ui.list")
local songs_of = require("example.songs")
local sorted = require("things.sorted")

local M = {}

-- kept: of this window alone. again(): opens another window. form: how it is shown at first.
--: Options = { songs = songs_of.Songs, kept = keeping.Kept, now_ms = Function({}, { Number }), form = String, again = Function({}, {}) }

local View = {}
View.__index = View

-- Whoever shows it asks for it anew each time, as another form of the view may have been shown in between.
local function search_field(kept, now_ms, noted)
	--: is(kept, keeping.Kept)
	--: is(now_ms, Function({}, { Number }))
	--: is(noted, changes.Changes)
	local options = { now_ms = now_ms, changed = function() noted:wrote("search") end }
	--: is(options, fields.Options)
	return kept:field("search", options)
end
--: is_function(search_field, { keeping.Kept, Function({}, { Number }), changes.Changes }, { fields.Field })

function M.new(o)
	--: is(o, Options)
	local songs = o.songs
	local shown = sorted.new(songs.changes, function() return songs:ids() end, function(id)
		local song = songs:get(id)
		return song and song.title
	end)
	local view_changes = changes.new()
	local search = search_field(o.kept, o.now_ms, view_changes)
	local function wanted()
		view_changes:read("search")
		return search.on.text
	end
	local source = {
		count = function() return shown:count(wanted()) end,
		key_at = function(i) return shown:key_at(wanted(), i) end,
		index_of = function(id) return shown:index_of(wanted(), id) end,
		name = function(id)
			local song = songs:get(id)
			return song and song.title .. ", " .. song.artist or ""
		end,
	}
	--: is(source, controls.Source)
	local choice = o.kept:choice("songs")
	-- Set below, as the list is part of the view that its keys act on.
	local open, key = nil, nil
	--: is(open, Optional(Function({ List(String) }, {})))
	--: is(key, Optional(Function({ controls.Key }, { Boolean })))
	local list = lists.new({ name = "Songs", source = source, asked = o.kept:asking():of(source), choice = choice,
		open = function(ids) if open then open(ids) end end, key = function(e) return key ~= nil and key(e) end })
	local view = setmetatable({ songs = songs, kept = o.kept, source = source, choice = choice,
		renames = o.kept:choice("renames"), list = list, again = o.again, now_ms = o.now_ms, as = o.form,
		changes = view_changes }, View)
	open = function(ids) view:open(ids) end
	key = function(e)
		if e.key == "f2" then view:open(list:chosen())
		elseif e.key == "delete" then songs:delete(list:chosen())
		else return false end
		return true
	end
	return view
end

function View:search() return search_field(self.kept, self.now_ms, self.changes) end

-- The text that is searched for, "" for none.
function View:looks_for()
	self.changes:read("search")
	return self:search().on.text
end

function View:title(id)
	--: is(id, String)
	local song = self.songs:get(id)
	local options = { now_ms = self.now_ms, text = song and song.title or "" }
	--: is(options, fields.Options)
	return self.kept:field("rename/" .. id, options)
end

-- Only one at a time.
function View:open(ids)
	--: is(ids, List(String))
	local id = ids[1]
	if not id or #ids > 1 or self.renames.keys[id] or not self.songs:get(id) then return end
	local field = self:title(id)
	field.on:select_all()
	field:ask()
	self.renames:set(id, true)
	self.choice:activate(id)
end

function View:close(id, how)
	--: is(id, String)
	--: is(how, String)
	local text = self:title(id).on.text
	--: is(text, String)
	self.renames:set(id, false)
	self.kept:forget("rename/" .. id)
	if how ~= "escape" and text:find("%S") then self.songs:rename(id, text) end
end

function View:undo(redo)
	--: is(redo, Boolean)
	local ids = self.songs:undo(redo)
	local first, search = ids[1], self:search()
	if not first then return end
	local _, there = self.source.index_of(first)
	if not there and self.songs:get(first) then
		search.on:set_text("")
		search:touched()
	end
	self.choice:only(ids)
end

function View:form()
	self.changes:read("")
	return self.as
end

function View:show_as(form)
	--: is(form, String)
	self.as = form
	self.changes:wrote("")
end

M.View = View

return M
