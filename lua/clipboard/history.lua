-- The clipboard history: reads what is copied, decides with the user's rules whether it's remembered, and finds it again. docs/clipboard.md describes all of it.
--
--   history.new(options) -> History; options:
--     disk: a Shelf that stays, or nil if there is none; then nothing is remembered on disk. memory: a Shelf for copies that are only remembered until the program ends
--     settings(): the user's current rules.Settings. unix_time, now_ms, wake: as in linux.system. hour(): the hour of the day here. log(message)
--     special: for the program's own types: given the bytes and the text, what is to be stored instead, the title, and the name; nil if it's of no use
--   History:
--     heard(source): something was copied. Remembers it if the rules say so. Never fails, only logs
--     find(words, told), one(name, told): from both shelves, newest first
--     on_shelf(told): what the person put on the shelf, newest first. put(source, how, told): puts something there, also while the history is off or paused, as it isn't a copy; told(copy), or told(nil, why)
--       How: name, title: nil: from the content. only_copies: as in clipboard.shelf. at: when it was put there, in Unix time; nil: now
--     set_on_shelf(copies, is_on, told): puts copies there, or removes them; what was only there is gone then, but can be put there again for a day
--     last(): the copy that is on the clipboard, as far as known, if it's remembered. last_from_before(told): the one that was on it when the program ended last, or told(nil) if that wasn't remembered, or something else has been copied since
--     put_back(copy): it was put on the clipboard again without anybody copying it
--     hide(copies, is_hidden, told), erase(copies, told), erase_all(told): not what is on the shelf
--     pause(seconds): remembers nothing for this long; nil: until pause(0). paused() -> until when, in Unix time; math.huge: until it's ended; nil: it isn't paused
--     follow(hear) -> stop(). hear(name): this copy is new or changed; nil: anything can have changed
--     tidy(): removes what has expired. Called at the start and then every hour
--     is_last_secret(text): whether this is the text of the last secret
--   Source: types: all that are offered. read(type, fn): fn(bytes or nil), now or later; for formats.TEXT any alias is read. keeps: the types that are enough to produce the others again; nil: all of them
--     origin: rules.THIS or rules.ANOTHER. program: its name if known, is_guess: whether it's only the one that had the focus
--     is_encrypted, is_removable: it's from a file on such a disk
local formats = require("clipboard.formats")
local hash = require("web.hash")
local property = require("finding.property")
local rule_kind = require("clipboard.rule_kind")
local rules = require("clipboard.rules")
local shelves = require("clipboard.shelf")

local M = {}

--: local Copy = shelves.Copy
--: Source = { types = List(String), read = Function({ String, Function({ Optional(String) }, {}) }, {}), keeps = Optional(List(String)), origin = String, program = Optional(String), is_guess = Boolean, is_encrypted = Boolean, is_removable = Boolean }
--: Described = { bytes = String, title = String, name = String }
--: Special = Map(String, Function({ String, Optional(String) }, { Optional(Described) }))
--: Options = { disk = Optional(shelves.Shelf), memory = shelves.Shelf, settings = Function({}, { rules.Settings }), special = Special, unix_time = Function({}, { Number }), hour = Function({}, { Number }), now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), log = Function({ String }, {}) }
--: How = { name = Optional(String), title = Optional(String), only_copies = Boolean, at = Optional(Number) }
--: History = { put = Function({ Source, How, Function({ Optional(Copy), Optional(String) }, {}) }, {}), on_shelf = Function({ Function({ List(Copy) }, {}) }, {}), set_on_shelf = Function({ List(Copy), Boolean, shelves.Ended }, {}), heard = Function({ Source }, {}), find = Function({ String, Function({ List(Copy) }, {}) }, {}), one = Function({ String, Function({ Optional(Copy) }, {}) }, {}), last = Function({}, { Optional(Copy) }), last_from_before = Function({ Function({ Optional(Copy) }, {}) }, {}), put_back = Function({ Copy }, {}),
--:   hide = Function({ List(Copy), Boolean, shelves.Ended }, {}), erase = Function({ List(Copy), shelves.Ended }, {}), erase_all = Function({ shelves.Ended }, {}), pause = Function({ Optional(Number) }, {}), paused = Function({}, { Optional(Number) }),
--:   follow = Function({ Function({ Optional(String) }, {}) }, { Function({}, {}) }), tidy = Function({}, {}), is_last_secret = Function({ String }, { Boolean }) }

-- A program that hasn't produced a format by then is skipped (ms).
local PATIENCE_MS = 10000
local HOUR_MS, DAY = 3600 * 1000, 86400
-- So much is hashed before anything else gets its turn (bytes).
local PIECE = 2 ^ 20
-- The names of what is noted on a shelf. FOREVER stands for a pause without an end, as a number has to be finite there.
local PAUSED, FOREVER = "paused until", 2 ^ 52

function M.new(o)
	--: is(o, Options)
	local memory, latest, secret, hearing, count = o.memory, nil, nil, {}, 0
	--: is(latest, Optional(Copy)); is(secret, Optional(String)); is(hearing, Map(Number, Function({ Optional(String) }, {}))); is(count, Number)
	local disk = o.disk
	local lasting = disk or memory
	-- Counts what was copied, so that something slow doesn't replace what was copied after it.
	local copied = 0 --: is(copied, Number)
	local function tell(name)
		--: is(name, Optional(String))
		local all = {} --: is(all, List(Function({ Optional(String) }, {})))
		for _, one in pairs(hearing) do all[#all + 1] = one end
		for _, one in ipairs(all) do one(name) end
	end
	--: is_function(tell, { Optional(String) }, {})

	local function paused()
		local till = lasting.noted(PAUSED)
		if not till then return nil end
		if till >= FOREVER then return math.huge end
		return till > o.unix_time() and till or nil
	end
	--: is_function(paused, {}, { Optional(Number) })

	local function hash_of(bytes, told)
		--: is(bytes, String); is(told, Function({ String }, {}))
		if #bytes <= PIECE then return told(hash.hex(hash.sha256(bytes))) end
		local hashing, at = hash.sha256_in_pieces(), 0
		local function go_on()
			hashing.add(bytes:sub(at + 1, at + PIECE))
			at = at + PIECE
			if at < #bytes then return o.wake(go_on, o.now_ms()) end
			told(hash.hex(hashing.finish()))
		end
		go_on()
	end
	--: is_function(hash_of, { String, Function({ String }, {}) }, {})

	-- told: what was read, and what wasn't and why.
	local function read_all(source, types, most_bytes, told)
		--: is(source, Source); is(types, List(String)); is(most_bytes, Number)
		--: is(told, Function({ List(shelves.NewFormat), List(String) }, {}))
		local out, left_out = {}, {} --: is(out, List(shelves.NewFormat)); is(left_out, List(String))
		local function go_on(i)
			--: is(i, Number)
			local type_, is_over = types[i], false
			if not type_ then return told(out, left_out) end
			local function came(bytes, why)
				--: is(bytes, Optional(String)); is(why, String)
				if is_over then return end
				is_over = true
				if not bytes then left_out[#left_out + 1] = type_ .. ": " .. why
				elseif #bytes > most_bytes then left_out[#left_out + 1] = ("%s: larger than %.0f MiB"):format(type_, most_bytes / 2 ^ 20)
				elseif #bytes > 0 then out[#out + 1] = { type = type_, bytes = bytes } end
				o.wake(function() go_on(i + 1) end, o.now_ms())
			end
			--: is_function(came, { Optional(String), String }, {})
			o.wake(function() came(nil, "the app didn't provide it in time") end, o.now_ms() + PATIENCE_MS)
			source.read(type_, function(bytes) came(bytes, "the app didn't provide it") end)
		end
		--: is_function(go_on, { Number }, {})
		go_on(1)
	end
	--: is_function(read_all, { Source, List(String), Number, Function({ List(shelves.NewFormat), List(String) }, {}) }, {})

	-- how: it's put on the shelf; nil: it was copied. days: until it expires
	local function new_of(source, all, left_out, days, how, told)
		--: is(source, Source); is(all, List(shelves.NewFormat)); is(left_out, List(String)); is(days, Optional(Number)); is(how, Optional(How))
		--: is(told, Function({ shelves.New }, {}))
		local text, kept = nil, {}
		--: is(text, Optional(String)); is(kept, List(shelves.NewFormat))
		for _, one in ipairs(all) do if one.type == formats.TEXT then text = one.bytes end end
		local first = all[1]
		if not first then return end
		local describe = o.special[first.type]
		local described = describe and describe(first.bytes, text)
		local best = { type = first.type, bytes = described and described.bytes or first.bytes } --: is(best, shelves.NewFormat)
		for i, one in ipairs(all) do
			-- A short text is a field of the copy, where search finds it.
			if i == 1 and best.type ~= formats.TEXT then kept[#kept + 1] = best elseif one.type ~= formats.TEXT or #one.bytes > shelves.MOST_TEXT then kept[#kept + 1] = one end
		end
		local now, title, name = how and how.at or o.unix_time(), nil, nil --: is(title, Optional(String)); is(name, Optional(String))
		if described then title, name = described.title, described.name
		elseif best.type == formats.TEXT or text and not formats.is_picture(best.type) then
			title = formats.line(text or "", 200)
			name = formats.file_name(text or "", ".txt")
		end
		if how then title, name = how.title or title, how.name or name end
		local label = formats.label(best.type)
		local short = text and text:sub(1, shelves.MOST_TEXT)
		if short and #short < #(text or "") then short = short:gsub("[\192-\255][\128-\191]*$", "") end
		hash_of(best.bytes, function(key)
			told({ key = best.type .. " " .. key, name = name or formats.file_name(label and label:gsub(" %(.*$", "") or "Clipboard item", formats.ending(best.type)), title = title or label or best.type, text = short, formats = kept, copied = now,
				is_on_shelf = how ~= nil, only_copies = how ~= nil and how.only_copies, expires = days and now + days * DAY or nil, program = source.program, is_guess = source.is_guess, origin = source.origin, left_out = #left_out > 0 and table.concat(left_out, "\n") or nil })
		end)
	end
	--: is_function(new_of, { Source, List(shelves.NewFormat), List(String), Optional(Number), Optional(How), Function({ shelves.New }, {}) }, {})

	-- The settings can change at any time, and the rules are only prepared again when they have.
	local decided_for, decide = nil, nil --: is(decided_for, Optional(rules.Settings)); is(decide, Optional(Function({ List(property.Property) }, { Optional(rule_kind.Rule) })))
	local function rule_for(source, is_secret)
		--: is(source, Source); is(is_secret, Boolean)
		local settings = o.settings()
		local own = decide
		if not own or settings ~= decided_for then
			own = rules.decide(settings)
			decide, decided_for = own, settings
		end
		return own(rules.properties({ types = source.types, origin = source.origin, program = source.program, is_secret = is_secret, is_encrypted = source.is_encrypted, is_removable = source.is_removable, hour = o.hour() })), settings
	end
	--: is_function(rule_for, { Source, Boolean }, { Optional(rule_kind.Rule), rules.Settings })

	local function tidy()
		local most = o.settings().most_bytes
		for _, shelf in ipairs({ memory, disk or memory }) do
			shelf.tidy(o.unix_time(), most, function(why)
				if why then return o.log("Can't remove old copies: " .. why) end
				tell(nil)
			end)
		end
	end
	--: is_function(tidy, {}, {})

	-- Whether the settings allow copies like this one at all.
	local function is_wanted(source)
		--: is(source, Source)
		local settings = o.settings()
		return settings.is_on and (settings.other_programs or source.origin ~= rules.ANOTHER)
	end
	--: is_function(is_wanted, { Source }, { Boolean })
	local function heard(source)
		--: is(source, Source)
		copied = copied + 1
		local mine, is_secret = copied, formats.is_secret(source.types)
		latest = nil
		lasting.note("last", nil)
		-- Not even read, to be recognized as a secret or for anything else.
		if not is_wanted(source) then return end
		if is_secret then
			-- GNOME forgets the mark when the program that copied it ends, and then it looks like any other text. So the hash is kept, but only here.
			return source.read(formats.TEXT, function(bytes) secret = bytes and hash.sha256(bytes) or secret end)
		end
		if paused() then return end
		local rule, settings = rule_for(source, false)
		if not rule or rule.remember == "no" then return end
		local own_rule = rule
		read_all(source, formats.chosen(source.keeps or source.types), settings.most_format_bytes, function(all, left_out)
			-- It may have been turned off meanwhile.
			if not is_wanted(source) then return end
			for _, one in ipairs(all) do if one.type == formats.TEXT and secret == hash.sha256(one.bytes) then return end end
			new_of(source, all, left_out, own_rule.days, nil, function(new)
				local shelf = own_rule.remember == "on disk" and disk or memory
				shelf.keep(new, function(copy, why)
					if not copy then return o.log("A copy couldn't be remembered: " .. (why or "")) end
					if mine == copied then
						latest = copy
						if shelf == lasting then lasting.note("last", copy.copied) end
					end
					tell(copy.name)
					if shelf.bytes() > settings.most_bytes then tidy() end
				end)
			end)
		end)
	end
	--: is_function(heard, { Source }, {})

	-- Each shelf only knows its own.
	local function split(copies)
		--: is(copies, List(Copy))
		local here, there = {}, {} --: is(here, List(Copy)); is(there, List(Copy))
		for _, one in ipairs(copies) do if one.id:find("^memory ") then here[#here + 1] = one else there[#there + 1] = one end end
		return here, there
	end
	--: is_function(split, { List(Copy) }, { List(Copy), List(Copy) })
	local function on_both(copies, f, told)
		--: is(copies, List(Copy)); is(f, Function({ shelves.Shelf, List(Copy), shelves.Ended }, {})); is(told, shelves.Ended)
		local here, there = split(copies)
		f(memory, here, function(why)
			if why or not disk then
				tell(nil)
				return told(why)
			end
			f(disk, there, function(trouble)
				tell(nil)
				told(trouble)
			end)
		end)
	end
	--: is_function(on_both, { List(Copy), Function({ shelves.Shelf, List(Copy), shelves.Ended }, {}), shelves.Ended }, {})
	local function forget(copies)
		--: is(copies, List(Copy))
		local own = latest
		for _, one in ipairs(copies) do if own and one.id == own.id then latest = nil lasting.note("last", nil) end end
	end
	--: is_function(forget, { List(Copy) }, {})
	local function find(words, told)
		--: is(words, String); is(told, Function({ List(Copy) }, {}))
		memory.find(words, function(here)
			if not disk then return told(here) end
			disk.find(words, function(there)
				local all = {} --: is(all, List(Copy))
				for _, one in ipairs(here) do all[#all + 1] = one end
				for _, one in ipairs(there) do all[#all + 1] = one end
				table.sort(all, function(a, b) return a.copied > b.copied end)
				told(all)
			end)
		end)
	end
	--: is_function(find, { String, Function({ List(Copy) }, {}) }, {})

	local function each_hour()
		tidy()
		o.wake(each_hour, o.now_ms() + HOUR_MS)
	end
	local before = lasting.noted("last")
	o.wake(each_hour, o.now_ms())
	local function on_shelf(told)
		--: is(told, Function({ List(Copy) }, {}))
		memory.on_shelf(function(here)
			if not disk then return told(here) end
			disk.on_shelf(function(there)
				local all = {} --: is(all, List(Copy))
				for _, one in ipairs(here) do all[#all + 1] = one end
				for _, one in ipairs(there) do all[#all + 1] = one end
				table.sort(all, function(a, b) return a.copied > b.copied end)
				told(all)
			end)
		end)
	end
	local function put(source, how, told)
		--: is(source, Source); is(how, How); is(told, Function({ Optional(Copy), Optional(String) }, {}))
		read_all(source, formats.chosen(source.keeps or source.types), o.settings().most_format_bytes, function(all, left_out)
			if #all == 0 then return told(nil, left_out[1] or "there is nothing to keep") end
			new_of(source, all, left_out, nil, how, function(new)
				-- What may not stay on this disk is only there until the program ends.
				local rule, is_secret = rule_for(source, formats.is_secret(source.types)), formats.is_secret(source.types)
				local shelf = (is_secret or source.is_encrypted or source.is_removable) and (not rule or rule.remember ~= "on disk") and memory or lasting
				shelf.keep(new, function(copy, why)
					if copy then tell(copy.name) end
					told(copy, why)
				end)
			end)
		end)
	end
	return { on_shelf = on_shelf, put = put, set_on_shelf = function(copies, is_on, told)
		on_both(copies, function(shelf, own, ended) shelf.put_on_shelf(own, is_on, o.unix_time() + DAY, ended) end, told)
	end, heard = heard, find = find, one = function(name, told)
		memory.one(name, function(here) if here or not disk then told(here) else disk.one(name, told) end end)
	end, last = function() return latest end, last_from_before = function(told)
		if not before or copied > 0 then return told(nil) end
		find("", function(all)
			local first = all[1]
			told(first and first.copied == before and copied == 0 and first or nil)
		end)
	end, put_back = function(copy)
		latest = copy
		lasting.note("last", (not disk or split({ copy })[1] == nil) and copy.copied or nil)
	end, hide = function(copies, is_hidden, told)
		if is_hidden then forget(copies) end
		on_both(copies, function(shelf, own, ended) shelf.hide(own, is_hidden, ended) end, told)
	end, erase = function(copies, told)
		forget(copies)
		on_both(copies, function(shelf, own, ended) shelf.erase(own, ended) end, told)
	end, erase_all = function(told)
		latest = nil
		lasting.note("last", nil)
		on_both({}, function(shelf, _, ended) shelf.erase_all(ended) end, told)
	end, pause = function(seconds)
		local till = seconds and o.unix_time() + seconds or FOREVER
		lasting.note(PAUSED, seconds ~= 0 and till or nil)
		tell(nil)
	end, paused = paused, follow = function(hear)
		count = count + 1
		local mine = count
		hearing[mine] = hear
		return function() hearing[mine] = nil end
	end, tidy = tidy, is_last_secret = function(text) return secret ~= nil and secret == hash.sha256(text) end }
end
--: is_function(M.new, { Options }, { History })

return M
