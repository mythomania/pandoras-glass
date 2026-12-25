-- One way into the songs, for the examples: what is searched, chosen and being renamed in one window or page, and what the
-- keys do. It uses only what is handed out (example.song_handed), so the songs can be here or on another computer.
-- It knows no looks. Two looks of the same view meet only here and in the names that they give their elements: "search"
-- for the field, "list" for what is around the view of the songs.
--
--   song_view.new(options) -> view
--   view:search(), view:title(id) -> field; title: of a song that is being renamed
--   view:text() -> what the list shows: what is searched for, once that is here. view.source: the songs that have it in their title
--   view:song(id) -> as it was here last, or nil if it is gone
--   view:close(id, how): the renaming is over, as ui.behaviors' edit says. The field stays until the song has its title
--   view:delete(): what is chosen; view:undo(redo): the songs that changed are chosen afterwards and in sight, even if a search had left
--     them out; view:rename(): the chosen song, if it's only one
--   view:says() -> what undo would take back and redo do again, or nil; whether something is on its way that can still make that something else
--   view:status() -> how it's going, "" if there's nothing to say; view:problem(id) -> why that song hasn't got its new title, or
--     nil; view:problem() -> why anything else wasn't done
--   view:form() -> "list" or "tiles"; view:show_as(form): the same view, in another form
local asking = require("ui.asking")
local changes = require("things.changes")
local controls = require("ui.control")
local fields = require("ui.field")
local handed_out = require("example.song_handed")
local keeping = require("ui.kept")
local lists = require("ui.list")

local M = {}

local floor, max, min = math.floor, math.max, math.min

local PART = handed_out.PART
-- With so many keys or fewer, it's looked up here whether they are in the list. More are asked for in one go.
local FEW = 32
-- Of so many songs it is remembered where they were seen.
local REMEMBERED = 4000

-- songs: those handed to this place. kept: of this window alone. again(): opens another window. form: how it is shown at
-- first. connection(): "here", or why there is none: "broken", "not let in" or "stopped"; nil: nothing is far. It says that it has
-- changed like any other thing (things.changes).
--: Options = { songs = handed_out.Songs, kept = keeping.Kept, now_ms = Function({}, { Number }), form = String, again = Function({}, {}), connection = Optional(Function({}, { String })) }
-- Where a song was: the k-th of part n of the list for text.
--: Seen = { text = String, n = Number, k = Number, song = Optional(handed_out.Song) }
-- Why a song hasn't got the title text, or, with "" as text, why something else wasn't done. offline: there was no connection, which is
-- said only as long as that is so.
--: Problem = { why = String, text = String, offline = Boolean }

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

local function remember(self, id, text, n, k, song)
	--: is(self, View)
	--: is(id, String)
	--: is(text, String)
	--: is(n, Number)
	--: is(k, Number)
	--: is(song, Optional(handed_out.Song))
	local known = self.seen[id]
	if known and known.text == text and known.n == n and known.k == k and known.song == song then return end
	if not known then
		if self.seen_count >= REMEMBERED then
			local none = {}
			--: is(none, Map(String, Seen))
			self.seen, self.seen_count = none, 0
		end
		self.seen_count = self.seen_count + 1
	end
	local fresh = { text = text, n = n, k = k, song = song or known and known.song }
	--: is(fresh, Seen)
	self.seen[id] = fresh
end

-- The song at this index, if it is here.
local function song_at(self, i)
	--: is(self, View)
	--: is(i, Number)
	local text, n = self:text(), floor((i - 1) / PART) + 1
	local part, k = self.songs.part(text, n), i - (n - 1) * PART
	local song = part.is == "here" and part.songs[k] or nil
	if song then remember(self, song.id, text, n, k, song) end
	return song
end
--: is_function(song_at, { View, Number }, { Optional(handed_out.Song) })

-- The index of a song that was seen or whose place was told, unless it has moved out of its part since.
local function known_index(self, id)
	--: is(self, View)
	--: is(id, String)
	local seen, text = self.seen[id], self:text()
	if not seen or seen.text ~= text then return nil end
	local first = (seen.n - 1) * PART
	local part = self.songs.part(text, seen.n)
	if part.is ~= "here" then return first + seen.k end
	for k, song in ipairs(part.songs) do
		if song.id == id then return first + k end
	end
	return nil
end
--: is_function(known_index, { View, String }, { Optional(Number) })

local function told_place(self, found)
	--: is(self, View)
	--: is(found, Optional(handed_out.Found))
	if not found then return nil end
	local n = floor((found.index - 1) / PART) + 1
	remember(self, found.id, self:text(), n, found.index - (n - 1) * PART, nil)
	-- It will be shown, so its part can come while the list goes there.
	self.songs.part(self:text(), n)
	return found.id
end
--: is_function(told_place, { View, Optional(handed_out.Found) }, { Optional(String) })

-- What is here answers by itself, so that moving to the next song takes no trip. The rest is asked.
local function answers_of(self)
	--: is(self, View)
	local songs = self.songs
	local answers = {
		step = function(from, by, f)
			local at, count = 0, self.source.count()
			--: is(at, Optional(Number))
			if from then at = known_index(self, from) end
			local song = at and count > 0 and by > -count and by < count and song_at(self, max(1, min(at + by, count))) or nil
			if song then return f(song.id) end
			songs.step(self:text(), from, max(-1e9, min(by, 1e9)), function(found) f(told_place(self, found)) end)
		end,
		between = function(a, b, f)
			local from, to = known_index(self, a), known_index(self, b)
			if from and to and math.abs(from - to) < PART then
				local keys = {}
				--: is(keys, List(String))
				for i = min(from, to), max(from, to) do
					local song = song_at(self, i)
					if song then keys[#keys + 1] = song.id end
				end
				if #keys == math.abs(from - to) + 1 then return f(keys) end
			end
			songs.between(self:text(), a, b, f)
		end,
		all = function(f) songs.all(self:text(), f) end,
		next = function(text, from, later, f)
			songs.next(self:text(), text, from, later, function(found) f(told_place(self, found)) end)
		end,
		among = function(keys, f)
			local there, at = {}, {}
			--: is(there, List(String))
			--: is(at, Map(String, Number))
			for _, key in ipairs(#keys <= FEW and keys or {}) do
				local index = known_index(self, key)
				if index then there[#there + 1], at[key] = key, index end
			end
			if #there < #keys then return songs.among(self:text(), keys, f) end
			table.sort(there, function(a, b)
				--: is(a, String)
				--: is(b, String)
				return (at[a] or 0) < (at[b] or 0)
			end)
			f(there)
		end,
	}
	--: is(answers, asking.Answers)
	return answers
end
--: is_function(answers_of, { View }, { asking.Answers })

function M.new(o)
	--: is(o, Options)
	local view_changes, seen, problems, sent = changes.new(), {}, {}, {}
	--: is(seen, Map(String, Seen))
	--: is(problems, Map(String, Problem))
	--: is(sent, Map(String, String))
	-- Set below, as the list is part of the view that its keys act on.
	local self = nil
	--: is(self, Optional(View))
	local function view() return self or error("the view isn't made yet", 0) end
	--: is_function(view, {}, { View })
	local source = {
		count = function()
			local count = o.songs.count(view():text())
			return type(count) == "number" and count or 0
		end,
		key_at = function(i)
			local song = song_at(view(), i)
			return song and song.id
		end,
		index_of = function(id)
			local index = known_index(view(), id)
			if index then return index, true end
			local where = o.songs.where(view():text(), id)
			if where.is == "here" then return where.index, where.there end
			return nil, false
		end,
		name = function(id)
			local song = view():song(id)
			return song and song.title .. ", " .. song.artist or ""
		end,
		is_far = o.connection ~= nil,
	}
	--: is(source, controls.Source)
	local choice, search = o.kept:choice("songs"), search_field(o.kept, o.now_ms, view_changes)
	local answers = {
		step = function(from, by, f) answers_of(view()).step(from, by, f) end,
		between = function(a, b, f) answers_of(view()).between(a, b, f) end,
		all = function(f) answers_of(view()).all(f) end,
		next = function(text, from, later, f) answers_of(view()).next(text, from, later, f) end,
		among = function(keys, f) answers_of(view()).among(keys, f) end,
	}
	--: is(answers, asking.Answers)
	local asked = o.kept:asking():asked(answers)
	local list = lists.new({ name = "Songs", source = source, asked = asked, choice = choice,
		open = function(ids) view():open(ids) end, key = function(e)
			if e.key == "f2" then view():rename()
			elseif e.key == "delete" then view():delete()
			else return false end
			return true
		end })
	-- shown: what the list shows is searched for, which isn't what is typed until that is here. sent: titles that wait for their end.
	-- said: what was taken back last. problem: why something else wasn't done.
	local made = setmetatable({ songs = o.songs, kept = o.kept, source = source, choice = choice, asked = asked,
		renames = o.kept:choice("renames"), list = list, again = o.again, now_ms = o.now_ms, as = o.form, connection = o.connection,
		changes = view_changes, shown = search.on.text, seen = seen, seen_count = 0, problems = problems, sent = sent, said = "", wrong = nil }, View)
	--: is(made.wrong, Optional(Problem))
	self = made
	return made
end

function View:search() return search_field(self.kept, self.now_ms, self.changes) end

function View:text()
	self.changes:read("search")
	local typed = self:search().on.text
	if typed ~= self.shown then
		local count = self.songs.count(typed)
		if type(count) == "number" and self.songs.part(typed, 1).is == "here" then self.shown = typed end
	end
	return self.shown
end
--: is_function(View.text, { View }, { String })

function View:song(id)
	--: is(id, String)
	local seen = self.seen[id]
	if seen then
		local part = self.songs.part(seen.text, seen.n)
		local song = part.is == "here" and part.songs[seen.k] or nil
		if song and song.id == id then return song end
	end
	local got = self.songs.get(id)
	if got.is == "here" then return got.song end
	return got.is == "waiting" and seen and seen.song or nil
end
--: is_function(View.song, { View, String }, { Optional(handed_out.Song) })

function View:title(id)
	--: is(id, String)
	local song = self:song(id)
	local options = { now_ms = self.now_ms, text = song and song.title or "" }
	--: is(options, fields.Options)
	return self.kept:field("rename/" .. id, options)
end

-- Only one at a time.
function View:open(ids)
	--: is(ids, List(String))
	local id = ids[1]
	if not id or #ids > 1 or self.renames.keys[id] or not self:song(id) then return end
	local field = self:title(id)
	field.on:select_all()
	field:ask()
	self.renames:set(id, true)
	self.choice:activate(id)
end

local function all_chosen(self)
	--: is(self, View)
	local ids = {}
	--: is(ids, List(String))
	for id in pairs(self.choice:all()) do ids[#ids + 1] = id end
	return ids
end
--: is_function(all_chosen, { View }, { List(String) })

function View:rename()
	self.asked.turn(function()
		self.asked.among(all_chosen(self), function(ids) self:open(ids) end)
	end)
end

local function is_offline(self)
	--: is(self, View)
	return self.connection ~= nil and self.connection() ~= "here"
end
--: is_function(is_offline, { View }, { Boolean })

-- What the person is told if a change wasn't done, or nil.
local function why_not(self, ended, text)
	--: is(self, View)
	--: is(ended, handed_out.Ended)
	--: is(text, String)
	local why = nil
	--: is(why, Optional(String))
	if ended.is == "refused" then why = ended.why ~= "" and ended.why or "It didn't work."
	elseif ended.is == "unknown" then why = "The connection was lost, so it isn't known whether this was done."
	else return nil end
	return { why = why or "", text = text, offline = ended.is == "refused" and is_offline(self) }
end
--: is_function(why_not, { View, handed_out.Ended, String }, { Optional(Problem) })

local function no_more(self, id)
	--: is(self, View)
	--: is(id, String)
	self.renames:set(id, false)
	self.kept:forget("rename/" .. id)
	self.problems[id], self.sent[id] = nil, nil
	self.changes:wrote("problem")
end

function View:close(id, how)
	--: is(id, String)
	--: is(how, String)
	local text, song, problem = self:title(id).on.text, self:song(id), self.problems[id]
	--: is(text, String)
	if how == "escape" or text:find("%S") == nil or song and song.title == text then return no_more(self, id) end
	-- It was refused, and the person only went elsewhere.
	if how == "left" and problem and problem.text == text then return end
	self.asked.act(function(done)
		--: is(done, Function({}, {}))
		-- It is on its way already, or was given up meanwhile.
		if self.sent[id] == text or not self.renames.keys[id] then return done() end
		self.sent[id], self.problems[id], self.wrong = text, nil, nil
		self.changes:wrote("problem")
		self.songs.rename(id, text, function(ended)
			--: is(ended, handed_out.Ended)
			if self.sent[id] == text then self.sent[id] = nil end
			local new = why_not(self, ended, text)
			if new then
				self.problems[id] = new
				self.changes:wrote("problem")
			elseif self.renames.keys[id] and self:title(id).on.text == text then no_more(self, id) end
			done()
		end)
	end)
end

-- Something else is being done, so what went wrong before is no longer said.
local function begin(self)
	--: is(self, View)
	self.wrong, self.said = nil, ""
	self.changes:wrote("problem")
	self.changes:wrote("status")
end

local function ended_with(self, ended)
	--: is(self, View)
	--: is(ended, handed_out.Ended)
	self.wrong = why_not(self, ended, "")
	self.changes:wrote("problem")
end

function View:delete()
	self.asked.act(function(done)
		--: is(done, Function({}, {}))
		local ids = all_chosen(self)
		if #ids == 0 then return done() end
		begin(self)
		self.songs.delete(self:text(), ids, function(ended)
			ended_with(self, ended)
			done()
		end)
	end)
end

local function took(self, one, redo)
	--: is(self, View)
	--: is(one, handed_out.Took)
	--: is(redo, Boolean)
	self.said = (redo and "Done again: " or "Taken back: ") .. one.says .. (one.left > 0
		and (". %d of these have been changed since and stay as they are"):format(one.left) or "")
	self.changes:wrote("status")
	local first = one.ids[1]
	if not first then return end
	if one.there then
		told_place(self, { id = first, index = one.index })
	elseif not one.gone then
		local search = self:search()
		search.on:set_text("")
		search:touched()
	end
	self.choice:only(one.ids)
end

function View:undo(redo)
	--: is(redo, Boolean)
	self.asked.act(function(done)
		--: is(done, Function({}, {}))
		begin(self)
		-- Asked in the same message, so what was changed is known as soon as it is.
		local is_done, is_answered, what = false, false, nil
		--: is(what, Optional(handed_out.Took))
		self.songs.undo(redo, function(ended)
			--: is(ended, handed_out.Ended)
			ended_with(self, ended)
			is_done = ended.is == "done"
			if is_done and what then took(self, what, redo) end
			if not is_done or is_answered then done() end
		end)
		self.songs.took(self:text(), function(one)
			--: is(one, Optional(handed_out.Took))
			-- Nothing, if another window of this place has tried to undo something since.
			is_answered, what = true, one
			if not is_done then return end
			if one then took(self, one, redo) end
			done()
		end)
	end)
end

function View:says()
	local says, is_open = self.songs.says(), self.kept:asking():is_busy()
	if says.is == "here" then return says.back, says.forth, is_open end
	return nil, nil, is_open
end
--: is_function(View.says, { View }, { Optional(String), Optional(String), Boolean })

function View:status()
	self.changes:read("status")
	local connection = self.connection and self.connection() or "here"
	if connection == "here" then return self.said
	elseif connection == "broken" then return "No connection. What you see may have changed."
	elseif connection == "not let in" then return "This device is no longer let in. What you see may have changed." end
	return "No connection. Load the page again."
end
--: is_function(View.status, { View }, { String })

function View:problem(id)
	--: is(id, Optional(String))
	self.changes:read("problem")
	local function said(problem)
		--: is(problem, Optional(Problem))
		return problem and (not problem.offline or is_offline(self)) and problem.why or nil
	end
	--: is_function(said, { Optional(Problem) }, { Optional(String) })
	if id then return said(self.problems[id]) end
	-- One of a song that is gone has no other place.
	for other, problem in pairs(self.problems) do
		if said(problem) and self.songs.get(other).is == "gone" then return problem.why end
	end
	return said(self.wrong)
end
--: is_function(View.problem, { View, Optional(String) }, { Optional(String) })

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
