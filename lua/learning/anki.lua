-- One deck of a running Anki (https://apps.ankiweb.net), by its add-on AnkiConnect (https://git.sr.ht/~foosoft/anki-connect), which has to be installed. With all decks that are inside of it, as Anki does.
-- Without it running, everything is "not now". When a card comes back is what Anki decides, with whatever rules are chosen there.
--
--   anki.open({ tools, connection, secret, name, note_type }) -> a deck.Deck
--     connection: of lua/services/anki_connect. secret: "apiKey" of the add-on, or nil if it has none. note_type: how Anki calls what new cards are made of; it has "Front" and "Back"
--
-- When it comes back is told to about a day, as Anki counts whole days from a certain hour. Cards of notes with other fields than "Front" and "Back" can be learned and removed, but not changed.
-- Anki can't be told to change something only if nobody else did: it's looked at right before.
local anki_connect = require("services.anki_connect")
local decks = require("learning.deck")
local documents = require("documents.document")
local html = require("documents.html")
local json = require("web.json")
local outcomes = require("services.outcomes")
local property = require("finding.property")
local results = require("results")
local schema = require("net.schema")
local services = require("net.service")
local source = require("documents.source")

local M = {}

--: local Running = results.Running
--: local Json = json.Json
--: local Card = decks.Card
--: Options = { tools = results.Tools, connection = services.Connection, secret = Optional(String), name = String, note_type = String }
--: Entry = { info = Json, tags = List(String), is_due = Boolean, back = Optional(Number) }

local VERSION = 6
local FRONT, BACK = "Front", "Back"
local GRADES = { forgotten = 1, hard = 2, good = 3, easy = 4 } --: is(GRADES, Map(String, Number))
local DAY = 86400

local function field(value, name)
	--: is(value, Optional(Json)); is(name, String)
	local fields = schema.fields(value)
	return fields and fields[name]
end
--: is_function(field, { Optional(Json), String }, { Optional(Json) })
local function numbers(all)
	--: is(all, List(Number))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(all) do items[i] = one end
	return { is = "list", items = items }
end
--: is_function(numbers, { List(Number) }, { Json })
local function object(fields)
	--: is(fields, schema.Fields)
	return { is = "object", fields = fields }
end
--: is_function(object, { schema.Fields }, { Json })
local function numbers_in(value)
	--: is(value, Optional(Json))
	local all = {}
	--: is(all, List(Number))
	for _, one in ipairs(schema.items(value) or {}) do all[#all + 1] = schema.number(one) end
	return all
end
--: is_function(numbers_in, { Optional(Json) }, { List(Number) })

local function blocks_of(text)
	--: is(text, String)
	local reading = source.reading()
	html.collect(reading, 1, text, false)
	return reading.blocks
end
--: is_function(blocks_of, { String }, { List(documents.Block) })
local function written(blocks)
	--: is(blocks, List(documents.Block))
	local why = nil
	--: is(why, Optional(String))
	local text = html.written(blocks, function(what, reason) why = why or what .. ": " .. reason end, 1)
	return (text:gsub("%s+$", "")), why
end
--: is_function(written, { List(documents.Block) }, { String, Optional(String) })
local function in_quotes(text) return '"' .. text:gsub('[\\"*_]', "\\%0") .. '"' end
--: is_function(in_quotes, { String }, { String })

function M.open(options)
	--: is(options, Options)
	local tools, connection = options.tools, options.connection

	local function ask(steps, action, params, is_change, fail, next_)
		--: is(steps, results.Steps); is(action, String); is(params, schema.Fields); is(is_change, Boolean); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Optional(Json) }, {}))
		if steps.is_stopped() then return fail({ is = "stopped" }) end
		steps.now(anki_connect.ask(connection, { body = { action = action, version = VERSION, key = options.secret, params = params } }, outcomes.expect(is_change, fail, function(answer)
			if answer.error then return fail(results.failed(answer.error)) end
			next_(answer.result)
		end)))
	end
	--: is_function(ask, { results.Steps, String, schema.Fields, Boolean, Function({ results.Trouble }, {}), Function({ Optional(Json) }, {}) }, {})

	-- What there is to say about these, in this order. Those that are gone meanwhile aren't in it.
	local function look_at(steps, ids, fail, next_)
		--: is(steps, results.Steps); is(ids, List(Number)); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ List(Entry) }, {}))
		if #ids == 0 then return next_({}) end
		ask(steps, "cardsInfo", { cards = numbers(ids) }, false, fail, function(infos)
			local all, notes = {}, {}
			--: is(all, List(Entry)); is(notes, List(Number))
			for _, one in ipairs(schema.items(infos) or {}) do
				local note = schema.number(field(one, "note"))
				if note then all[#all + 1], notes[#notes + 1] = { info = one, tags = {}, is_due = false, back = nil }, note end
			end
			ask(steps, "notesInfo", { notes = numbers(notes) }, false, fail, function(found)
				local tags = {}
				--: is(tags, Map(Number, List(String)))
				for _, one in ipairs(schema.items(found) or {}) do
					local id, own = schema.number(field(one, "noteId")), {}
					--: is(own, List(String))
					for i, tag in ipairs(schema.items(field(one, "tags")) or {}) do own[i] = schema.text(tag) or "" end
					if id then tags[id] = own end
				end
				ask(steps, "findCards", { query = "deck:" .. in_quotes(options.name) .. " (is:due OR is:new) -is:suspended -is:buried" }, false, fail, function(waiting)
					local due = {}
					--: is(due, Set(Number))
					for _, id in ipairs(numbers_in(waiting)) do due[id] = true end
					ask(steps, "getReviewsOfCards", { cards = numbers(ids) }, false, fail, function(reviews)
						for i, one in ipairs(all) do
							local id = schema.number(field(one.info, "cardId")) or 0
							one.tags, one.is_due = tags[notes[i] or 0] or {}, due[id] or false
							local list = schema.items(field(reviews, ("%d"):format(id))) or {}
							local last = list[#list]
							local at, length = schema.number(field(last, "id")), schema.number(field(last, "ivl"))
							-- Days, or seconds as a negative number.
							if at and length then one.back = math.floor(at / 1000) + (length < 0 and -length or length * DAY) end
						end
						next_(all)
					end)
				end)
			end)
		end)
	end
	--: is_function(look_at, { results.Steps, List(Number), Function({ results.Trouble }, {}), Function({ List(Entry) }, {}) }, {})

	-- Another one if anybody has done something to it.
	local function state_of(entry)
		--: is(entry, Entry)
		local all = {}
		--: is(all, List(String))
		for i, name in ipairs({ "fields", "due", "reps", "queue", "mod" }) do
			local own = field(entry.info, name)
			all[i] = own ~= nil and json.write(own) or ""
		end
		return table.concat(all, "\n") .. "\n" .. table.concat(entry.tags, " ")
	end
	--: is_function(state_of, { Entry }, { String })

	local ids = weak_map()
	--: is(ids, Map(Card, Number))
	local function make(entry)
		--: is(entry, Entry)
		local info, state = entry.info, state_of(entry)
		local id, note = schema.number(field(info, "cardId")) or 0, schema.number(field(info, "note")) or 0
		local own_properties = {}
		--: is(own_properties, List(property.Property))
		for i, tag in ipairs(entry.tags) do own_properties[i] = property.tag(tag) end
		local answer = schema.text(field(info, "answer")) or ""
		-- Anki shows the question once more above it.
		answer = answer:match("<hr id=[\"']?answer[\"']?>(.*)$") or answer
		-- next_: once it's sure that it's still as it was told.
		local function unless_changed(steps, told, next_)
			--: is(steps, results.Steps); is(told, results.Told(T)); is(next_, Function({}, {}))
			look_at(steps, { id }, told, function(now)
				local there = now[1]
				if not there then return told(results.failed("it no longer exists")) end
				if state_of(there) ~= state then return told(results.failed("it has changed since it was loaded")) end
				next_()
			end)
		end
		--: is_function(unless_changed, { results.Steps, results.Told(T), Function({}, {}) }, {})
		local function tell_now(steps, told)
			--: is(steps, results.Steps); is(told, results.Told(Card))
			look_at(steps, { id }, function(trouble) told({ is = "unclear", why = "it was done, but then an error occurred: " .. results.why(trouble) }) end, function(now)
				local there = now[1]
				if there then told(results.done(make(there))) else told({ is = "unclear", why = "it was done, but it no longer exists" }) end
			end)
		end
		--: is_function(tell_now, { results.Steps, results.Told(Card) }, {})
		local own = { question = blocks_of(schema.text(field(info, "question")) or ""), answer = blocks_of(answer), properties = own_properties, comes_back_at_unix_seconds = entry.back, is_due = entry.is_due, is_same_as = function(other) return ids[other] == id end, read_note = nil, change = nil,
		grade = function(how, told)
			local steps = results.steps()
			unless_changed(steps, told, function()
				ask(steps, "answerCards", { answers = { is = "list", items = { object({ cardId = id, ease = GRADES[how] or 1 }) } } }, true, told, function(done)
					if (schema.items(done) or {})[1] ~= true then return told(results.failed("it no longer exists")) end
					tell_now(steps, told)
				end)
			end)
			return steps.running
		end, remove = function(told)
			local steps = results.steps()
			unless_changed(steps, told, function() ask(steps, "deleteNotes", { notes = numbers({ note }) }, true, told, function() told(results.nothing) end) end)
			return steps.running
		end } --: is(own, Card)
		local fields = field(info, "fields")
		if field(fields, FRONT) and field(fields, BACK) then
			own.change = function(text, told)
				local steps = results.steps()
				local front, why = written(text.question)
				local back, reason = written(text.answer)
				if why or reason then return results.later(tools, told, results.failed(why or reason or "")) end
				-- The second card of a note asks for the front.
				if schema.number(field(info, "ord")) == 1 then front, back = back, front end
				unless_changed(steps, told, function()
					ask(steps, "updateNoteFields", { note = object({ id = note, fields = object({ [FRONT] = front, [BACK] = back }) }) }, true, told, function() tell_now(steps, told) end)
				end)
				return steps.running
			end
		end
		ids[own] = id
		return own
	end
	--: is_function(make, { Entry }, { Card })

	local function list(query, told)
		--: is(query, String); is(told, results.Told(List(Card)))
		local steps = results.steps()
		ask(steps, "findCards", { query = "deck:" .. in_quotes(options.name) .. query }, false, told, function(found)
			look_at(steps, numbers_in(found), told, function(entries)
				local all = {}
				--: is(all, List(Card))
				for i, one in ipairs(entries) do all[i] = make(one) end
				told(results.done(all))
			end)
		end)
		return steps.running
	end
	--: is_function(list, { String, results.Told(List(Card)) }, { Running })

	return { name = options.name, find = function(wanted, told)
		return list("", function(listed)
			--: is(listed, results.Result(List(Card)))
			if listed.is ~= "done" then return told(listed) end
			local all = {}
			--: is(all, List(Card))
			for _, one in ipairs(listed.value) do
				local known = { { is = "text", name = "question", text = documents.plain(one.question) }, { is = "text", name = "answer", text = documents.plain(one.answer) } }
				--: is(known, List(property.Property))
				for _, own in ipairs(one.properties) do known[#known + 1] = own end
				if property.fits(known, wanted) then all[#all + 1] = one end
			end
			told(results.part(all, nil))
		end)
	end, list_due = function(told)
		return list(" (is:due OR is:new) -is:suspended -is:buried", function(listed)
			--: is(listed, results.Result(List(Card)))
			if listed.is ~= "done" then return told(listed) end
			-- Those that wait come before new ones, the longest first.
			local all = listed.value
			local at = {}
			--: is(at, Map(Card, Number))
			for i, one in ipairs(all) do at[one] = (one.comes_back_at_unix_seconds or math.huge) == math.huge and 1e15 + i or one.comes_back_at_unix_seconds end
			table.sort(all, function(a, b) return (at[a] or 0) < (at[b] or 0) end)
			told(results.done(all))
		end)
	end, add_card = function(card, told)
		local steps, tags = results.steps(), {}
		--: is(tags, List(Json))
		for _, one in ipairs(card.properties) do
			if one.name ~= property.names.tag or one.is ~= "text" then return results.later(tools, told, results.failed("cards in Anki can only have tags, not the property " .. one.name)) end
			if one.text:find("%s") or one.text == "" then return results.later(tools, told, results.failed(("%q can't be a tag in Anki: it has a space"):format(one.text))) end
			tags[#tags + 1] = one.text
		end
		local front, why = written(card.question)
		local back, reason = written(card.answer)
		if why or reason then return results.later(tools, told, results.failed(why or reason or "")) end
		local wanted = object({ deckName = options.name, modelName = options.note_type, fields = object({ [FRONT] = front, [BACK] = back }), tags = { is = "list", items = tags } })
		ask(steps, "createDeck", { deck = options.name }, true, told, function()
			ask(steps, "addNote", { note = wanted }, true, told, function(added)
				local note = schema.number(added)
				if not note then return told({ is = "unclear", why = "Anki didn't confirm the change" }) end
				local function lost(trouble)
					--: is(trouble, results.Trouble)
					told({ is = "unclear", why = "it was added, but then an error occurred: " .. results.why(trouble) })
				end
				ask(steps, "findCards", { query = ("nid:%d"):format(note) }, false, lost, function(found)
					look_at(steps, { numbers_in(found)[1] }, lost, function(entries)
						local first = entries[1]
						if first then told(results.done(make(first))) else told({ is = "unclear", why = "it was added, but no longer exists" }) end
					end)
				end)
			end)
		end)
		return steps.running
	end }
end
--: is_function(M.open, { Options }, { decks.Deck })

return M
