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
--     While a large change made here is under way, and says so, neither does anything: what was pressed again out of impatience must not take back
--     more, or delete something else. The other keys work, on the list as it still is
--   view:status() -> how it's going, "" if there's nothing to say; view:progress() -> how far a large change is, from 0 to 1, or nil; view:problem(id) -> why that song hasn't got its new title, or
--     nil; view:problem() -> why anything else wasn't done
--   view:form() -> "list" or "tiles"; view:show_as(form): the same view, in another form
local asking = require("ui.asking")
local changes = require("things.changes")
local choices = require("ui.choice")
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
-- Who has typed something else into the search while a step was taken back for longer than this has gone on with something else (ms).
local LONG = 300

-- songs: those handed to this place. kept: of this window alone. again(): opens another window. form: how it is shown at
-- first. connection(): "here", or why there is none: "broken", "not let in" or "stopped"; nil: nothing is far. It says that it has
-- changed like any other thing (things.changes).
--: Options = { songs = handed_out.Songs, kept = keeping.Kept, now_ms = Function({}, { Number }), form = String, again = Function({}, {}), connection = Optional(Function({}, { String })) }
-- Where a song was: the k-th of part n of the list for text.
--: Seen = { text = String, n = Number, k = Number, song = Optional(handed_out.Song) }
-- Why a song hasn't got the title text, or, with "" as text, why something else wasn't done. offline: there was no connection, which is
-- said only as long as that is so.
--: Problem = { why = String, text = String, offline = Boolean }
-- A delete or a step of undo that hasn't ended. says: what is being done. since: when it was begun. choice: which version of what is chosen
-- it is about, nil until its turn comes. search: what was searched for then. is_large: the person was told that it takes a while.
-- let_go: has what is pressed next no longer wait for it, nil if it doesn't. is_gone: whether nobody will end it, as the keys were let go before its
-- turn came or while an answer was missing
--: Going = { is_gone = Function({}, { Boolean }), says = String, since = Number, choice = Optional(Number), search = String, is_large = Boolean, let_go = Optional(Function({}, {})) }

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

-- Whether the song is in a set that is chosen. As the song is shown, that part of the list is here. What isn't known yet is taken to be in it.
local function is_in(self, name, id)
	--: is(self, View)
	--: is(name, String)
	--: is(id, String)
	local index = known_index(self, id)
	if not index then return true end
	local n = floor((index - 1) / PART) + 1
	local which = self.songs.which(name, self:text(), n)
	if which.is ~= "here" then return true end
	for _, k in ipairs(which.out) do
		if (n - 1) * PART + k == index then return false end
	end
	return true
end
--: is_function(is_in, { View, String, String }, { Boolean })

-- What is under way here, once it's known to be large. What was pressed after it waits for it for a while; from then on it needn't.
local function large(self)
	--: is(self, View)
	for i = #self.going, 1, -1 do
		local one = self.going[i]
		if one and one.is_gone() then table.remove(self.going, i) end
	end
	local first = self.going[1]
	if not first then return nil end
	local storing = self.songs.storing()
	local is_large = storing.is == "here" and storing.done ~= nil
	for _, one in ipairs(self.going) do one.is_large = one.is_large or is_large end
	return first.is_large and first or nil
end
--: is_function(large, { View }, { Optional(Going) })

-- A function that says whether all that was asked until now was let go, as after a break of the line.
local function broken(self)
	--: is(self, View)
	local asking = self.kept:asking()
	local round = asking.round
	return function() return asking.round ~= round end
end
--: is_function(broken, { View }, { Function({}, { Boolean }) })

local function let_go(self)
	--: is(self, View)
	local going = large(self)
	local f = going and going.let_go
	if not going or not f then return end
	going.let_go = nil
	f()
end

-- The same questions, but what is pressed doesn't wait for a large change.
local function impatient(asked, view)
	--: is(asked, asking.Asked)
	--: is(view, Function({}, { View }))
	return { step = asked.step, between = asked.between, next = asked.next, among = asked.among, all = function(f)
		let_go(view())
		asked.all(f)
	end, turn = function(f)
		let_go(view())
		asked.turn(f)
	end, act = function(f)
		let_go(view())
		asked.act(f)
	end }
end
--: is_function(impatient, { asking.Asked, Function({}, { View }) }, { asking.Asked })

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
	local asked = impatient(o.kept:asking():asked(answers), view)
	choice.is_in = function(name, id) return is_in(view(), name, id) end
	local list = lists.new({ name = "Songs", source = source, asked = asked, choice = choice,
		open = function(ids) view():open(ids) end, key = function(e)
			if e.key == "f2" then view():rename()
			elseif e.key == "delete" then view():delete()
			else return false end
			return true
		end })
	-- shown: what the list shows is searched for, which isn't what is typed until that is here. sent: titles that wait for their end.
	-- said: what was done last. wrong: why something else wasn't done. going: what was pressed of delete and undo, each until it has ended.
	local going = {}
	--: is(going, List(Going))
	local made = setmetatable({ songs = o.songs, kept = o.kept, source = source, choice = choice, asked = asked,
		renames = o.kept:choice("renames"), list = list, again = o.again, now_ms = o.now_ms, as = o.form, connection = o.connection,
		changes = view_changes, shown = search.on:text(), seen = seen, seen_count = 0, problems = problems, sent = sent, said = "", wrong = nil, going = going }, View)
	--: is(made.wrong, Optional(Problem))
	self = made
	return made
end

function View:search() return search_field(self.kept, self.now_ms, self.changes) end

function View:text()
	self.changes:read("search")
	local typed = self:search().on:text()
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

function View:rename()
	self.asked.turn(function()
		local some = self.choice:some()
		if not some.many then self.asked.among(some.keys, function(ids) self:open(ids) end) end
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
	local text, song, problem = self:title(id).on:text(), self:song(id), self.problems[id]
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
			elseif self.renames.keys[id] and self:title(id).on:text() == text then no_more(self, id) end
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

-- f(going, before, finish) is run when its turn comes, unless this was pressed again while a large one was under way. before: the one that
-- hadn't ended when this was pressed. finish: to be called once it has ended.
local function go(self, f)
	--: is(self, View)
	--: is(f, Function({ Going, Optional(Going), Function({}, {}) }, {}))
	local storing = self.songs.storing()
	-- While it's under way. Once it's stored, what is pressed counts, though it can take a while until its end is told.
	local is_large = large(self) ~= nil
	if is_large and not (storing.is == "here" and not storing.done) then return end
	local before = self.going[#self.going]
	local going = { is_gone = broken(self), says = "", since = self.now_ms(), choice = nil, search = "", is_large = false, let_go = nil }
	--: is(going, Going)
	self.going[#self.going + 1] = going
	self.asked.act(function(done)
		--: is(done, Function({}, {}))
		local function finish()
			for i = #self.going, 1, -1 do
				if self.going[i] == going then table.remove(self.going, i) end
			end
			self.changes:wrote("status")
			done()
		end
		-- Pressed before that was known.
		if before and before.is_large and not is_large then return finish() end
		going.is_gone = function() return false end
		going.since, going.search, going.let_go = self.now_ms(), self:search().on:text(), done
		f(going, before, finish)
	end)
end

function View:delete()
	go(self, function(going, before, finish)
		local some, version = self.choice:some(), self.choice.changes.version
		-- Pressed twice for the same songs.
		if self.choice.count == 0 or before and before.choice == version then return finish() end
		begin(self)
		going.says, going.choice = "Deleting what is chosen", version
		self.songs.delete(self:text(), some, function(ended)
			ended_with(self, ended)
			local is_done = ended.is == "done"
			if not is_done then going.choice = nil end
			if is_done and going.is_large then self.said = "What was chosen is deleted" end
			finish()
		end)
	end)
end

local function took(self, one, redo, going)
	--: is(self, View)
	--: is(one, handed_out.Took)
	--: is(redo, Boolean)
	--: is(going, Going)
	self.said = (redo and "Done again: " or "Taken back: ") .. one.says .. (one.left and ". But " .. one.left or "")
	self.changes:wrote("status")
	local first = one.first
	if not first then return end
	-- The person has gone on with something else meanwhile.
	if self.choice.changes.version ~= going.choice or self.now_ms() - going.since > LONG and self:search().on:text() ~= going.search then return end
	if one.there then
		told_place(self, { id = first, index = one.index })
	elseif not one.gone then
		local search = self:search()
		search.on:set_text("")
		search:touched()
	end
	self.choice:take(one.some)
	self.choice.from = first
	self.choice:activate(first)
end

function View:undo(redo)
	--: is(redo, Boolean)
	go(self, function(going, _, ended_now)
		-- What is chosen was noted for `took`. Left there, a Delete that comes next would take this for a first press of the same.
		local function finish()
			going.choice = nil
			ended_now()
		end
		begin(self)
		local back, forth = self:says()
		going.says, going.choice = (redo and "Doing again: " or "Taking back: ") .. (redo and forth or not redo and back or "the last step"), self.choice.changes.version
		-- Asked in the same message, so what was changed is known as soon as it is.
		local is_done, is_answered, what, is_broken = false, false, nil, broken(self)
		--: is(what, Optional(handed_out.Took))
		-- After a break of the line no answer comes.
		going.is_gone = function() return is_done and is_broken() end
		self.songs.undo(redo, function(ended)
			--: is(ended, handed_out.Ended)
			ended_with(self, ended)
			is_done = ended.is == "done"
			if is_done and what then took(self, what, redo, going) end
			if not is_done or is_answered or is_broken() then finish() end
		end)
		self.songs.took(self:text(), function(one)
			--: is(one, Optional(handed_out.Took))
			-- Nothing, if another window of this place has tried to undo something since.
			is_answered, what = true, one
			if not is_done then return end
			if one then took(self, one, redo, going) end
			finish()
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
	if connection == "here" then
		local storing, going = self.songs.storing(), large(self)
		if storing.is ~= "here" or not storing.why then return self.said end
		if going and storing.done and storing.mine and going.says ~= "" then return going.says .. ". Until that's done, everything stays as it was." end
		return storing.why or ""
	elseif connection == "broken" then return "No connection. What you see may have changed."
	elseif connection == "not let in" then return "This device is no longer let in. What you see may have changed." end
	return "No connection. Load the page again."
end
--: is_function(View.status, { View }, { String })

function View:progress()
	local storing = self.songs.storing()
	if storing.is ~= "here" or self.connection and self.connection() ~= "here" then return nil end
	return storing.done
end
--: is_function(View.progress, { View }, { Optional(Number) })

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
