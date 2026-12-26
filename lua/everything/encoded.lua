-- A text file in any encoding, as if it were in UTF-8, for a view that shows and changes it: what is read is converted, and what is written is converted back, so that nothing else has to know of it. The byte order mark and
-- the line ends stay in the content.
--
--   encoded.new({ around, language, saved }) -> Encoded. language: as unicode.encodings has it. saved: what out() has put there some time
--     read(told), read_again(told), replace(content, told), add(name, content): as those of the Around, but in UTF-8. What is no text comes as it is
--     For who reads and writes the file otherwise (everything.encoded_file):
--       is_known(): whether somebody has said the encoding, or it was guessed before. begins(bytes) -> whether they begin a text, and whether that is in UTF-8, as far as can be seen
--       read_in(bytes) -> the content in UTF-8. packed(content) -> what to write, and in which form it is then, for ended; or nil, that, and why it can't be written. ended(form): it was written so; nil: it wasn't
--       is_plain(): the file is UTF-8 as it is, and so is what is written next
--       reads_otherwise(): the file turned out to be something else
--     on(changed, is_unsaved): changed(): the same file reads otherwise now. is_unsaved(): whether there is something that isn't in the file, so that this can't be
--     top(rule) -> what is to be said and asked about it, as things of a page. rule: what texts look like
--     is_other(): whether the file isn't UTF-8. to_utf8(): what is written next is in UTF-8, and so is the file from then on if that succeeds
--     actions(add): add("change_encoding", run)
--     out(fields): puts there what it has to have again
local changes = require("things.changes")
local controls = require("ui.control")
local encodings = require("unicode.encodings")
local json = require("web.json")
local looks = require("ui.looks")
local results = require("results")
local text_files = require("everything.text_files")
local texts = require("unicode.texts")
local things = require("ui.things")
local way = require("everything.way")

local M = {}

--: Options = { around = way.Around, language = Optional(String), saved = Map(String, json.Json) }
--: Encoded = { read = Function({ results.Told(String) }, {}), read_again = Function({ results.Told(String) }, {}), replace = Function({ String, results.Told(Boolean) }, {}), add = Function({ String, String }, {}), is_known = Function({}, { Boolean }), begins = Function({ String }, { Boolean, Boolean }), read_in = Function({ String }, { String }), packed = Function({ String }, { Optional(String), encodings.Own, String }), ended = Function({ Optional(encodings.Own) }, {}), is_plain = Function({}, { Boolean }), reads_otherwise = Function({}, {}), on = Function({ Function({}, {}), Function({}, { Boolean }) }, {}), top = Function({ Optional(looks.Rule) }, { List(things.Thing) }), is_other = Function({}, { Boolean }), to_utf8 = Function({}, {}), actions = Function({ Function({ String, Function({}, {}) }, {}) }, {}), out = Function({ Map(String, json.Json) }, {}) }

local EXCERPT = 40

function M.new(o)
	--: is(o, Options)
	local around, saved, noted = o.around, o.saved, changes.new()
	-- id: the encoding of what was read last. is_guess: nobody has said it. chosen: the person has. is_asked: the choice is seen, also if it isn't a guess.
	local id, is_guess, chosen, is_asked = "utf-8", false, nil, false --: is(chosen, Optional(String))
	local written, next_written = text_files.unwritten("utf-8"), nil --: is(next_written, Optional(encodings.Own))
	-- next_sample: what sample is once what was packed is in the file.
	local sample, next_sample = "", ""
	local said = saved.encoding
	if type(said) == "string" then if saved.encoding_is_guess == true then id, is_guess = said, true else chosen = said end end
	local changed, is_unsaved = nil, nil --: is(changed, Optional(Function({}, {}))); is(is_unsaved, Optional(Function({}, { Boolean })))

	local function read_in(bytes)
		--: is(bytes, String)
		local now, is_only_guess = chosen, false --: is(now, Optional(String))
		if not now then
			now, is_only_guess = text_files.recognized(bytes, o.language, nil)
			-- Nothing better is known by now than what the person has seen so far.
			if now and is_only_guess and is_guess then now = id end
		end
		if not now then return bytes end
		local content, own = text_files.decoded(bytes, now)
		id, is_guess, written, sample = now, is_only_guess, own, text_files.sample(bytes)
		noted:wrote("encoding")
		return content
	end
	--: is_function(read_in, { String }, { String })
	local function converted(told)
		--: is(told, results.Told(String))
		local function hear(read)
			--: is(read, results.Result(String))
			told(read.is == "done" and results.done(read_in(read.value)) or read)
		end
		--: is(hear, results.Told(String))
		return hear
	end
	--: is_function(converted, { results.Told(String) }, { results.Told(String) })

	-- What goes into the file, and in which form it is then; or nil and why not.
	local function packed(content)
		--: is(content, String)
		local to = next_written or written
		local bytes, letter, line = text_files.encoded(content, to)
		if bytes then
			next_sample = text_files.sample(bytes)
			return bytes, to, ""
		end
		local name = text_files.label(to.id)
		if not letter or not line then return nil, to, "What was typed next to the bytes that " .. name .. " doesn't have can't be read again. Remove them, or save as UTF-8." end
		return nil, to, ("“%s” in line %d can't be written in %s. Save as UTF-8 to keep it."):format(letter, line, name)
	end
	--: is_function(packed, { String }, { Optional(String), encodings.Own, String })
	local function ended(form)
		--: is(form, Optional(encodings.Own))
		local is_now_utf8 = form ~= nil and next_written ~= nil
		next_written = nil
		if not form then return end
		written, sample = form, next_sample
		if not is_now_utf8 then return end
		id, chosen, is_guess, is_asked = form.id, form.id, false, false
		noted:wrote("encoding")
	end
	--: is_function(ended, { Optional(encodings.Own) }, {})

	-- What the person sees and does -------------------------------------------------------------------------------------

	local function choose(new)
		--: is(new, String)
		if new == id and not is_guess then return end
		if new ~= id and is_unsaved and is_unsaved() then return around.say("Save or discard your changes first.") end
		local is_other = new ~= id
		chosen, id, is_guess, is_asked = new, new, false, true
		noted:wrote("encoding")
		around.keep()
		if not is_other then return end
		if changed then changed() end
	end
	--: is_function(choose, { String }, {})
	-- What each encoding makes of the same bytes: that's how people can tell which one it is.
	local function name_of(one)
		--: is(one, String)
		local text, own = text_files.decoded(sample, one)
		if own.broken > 0 then return text_files.label(one) .. " · doesn't fit" end
		local short = texts.first((text:gsub("[%c ]+", " "):gsub("^ ", "")), EXCERPT)
		return text_files.label(one) .. (short == "" and "" or " · " .. short)
	end
	--: is_function(name_of, { String }, { String })
	local source = { count = function() return #text_files.encodings end, key_at = function(i)
		local one = text_files.encodings[i]
		return one and one.id
	end, index_of = function(key)
		for i, one in ipairs(text_files.encodings) do if one.id == key then return i, true end end
		return 1, false
	end, name = name_of } --: is(source, controls.Source)

	return { read = function(told) around.read(converted(told)) end, read_again = function(told) around.read_again(converted(told)) end, replace = function(content, told)
			local bytes, form, why = packed(content)
			if not bytes then
				ended(nil)
				return told(results.failed(why))
			end
			around.replace(bytes, function(result)
				if result.is == "done" then ended(form) else ended(nil) end
				told(result)
			end)
		end, is_known = function() return chosen ~= nil or is_guess end, begins = function(bytes)
			local now, is_only_guess = text_files.recognized(bytes, o.language, way.BEGINS)
			return now ~= nil, now == "utf-8" and not is_only_guess
		end, read_in = read_in, packed = packed, ended = ended, is_plain = function() return id == "utf-8" and written.broken == 0 and not next_written end, reads_otherwise = function() if changed then changed() end end,
		add = function(name, content)
			local bytes = packed(content)
			if not bytes then around.say("Copied as UTF-8, because " .. text_files.label(written.id) .. " doesn't have all of its characters.") end
			around.add(name, bytes or content)
		end, on = function(changed_, is_unsaved_) changed, is_unsaved = changed_, is_unsaved_ end, top = function(rule)
			noted:read("encoding")
			local out = {} --: is(out, List(things.Thing))
			if not is_guess and not is_asked and written.broken == 0 then return out end
			local count = written.broken
			if is_guess then out[1] = { kind = "text", key = "encoding_said", look = rule, text = "Encoding guessed. If characters look wrong, choose another." } end
			if count > 0 then
				out[#out + 1] = { kind = "text", key = "encoding_broken", look = rule, text = (count == 1 and "1 byte isn't" or count .. " bytes aren't") .. " valid in " .. text_files.label(id) .. ". Saving keeps " .. (count == 1 and "it" or "them") .. " as in the file." }
			end
			out[#out + 1] = { kind = "one_of", key = "encoding", label = "Encoding", source = source, value = id, set = choose }
			return out
		end, is_other = function()
			noted:read("encoding")
			return id ~= "utf-8" or written.broken > 0
		end, to_utf8 = function() next_written = text_files.unwritten("utf-8") end, actions = function(add)
			add("change_encoding", function()
				is_asked = true
				noted:wrote("encoding")
			end)
		end, out = function(fields)
			local now = chosen or is_guess and id
			if now then fields.encoding = now end
			if now and not chosen then fields.encoding_is_guess = true end
		end }
end
--: is_function(M.new, { Options }, { Encoded })

return M
