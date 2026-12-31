-- A text file in any encoding, as if it were in UTF-8, for a view that shows and changes it: what is read is converted, and what is written is converted back, so that nothing else has to know of it. The byte order mark and
-- the line ends stay in the content.
--
--   encoded.new({ around, language, saved }) -> Encoded. language: as unicode.encodings has it. saved: what out() has put there some time
--     read(is_again, told): told(result, read). read: what text_files.reader makes of the file; nil: it isn't a text. Long files come in parts, so that they are in memory once
--     replace(content, form, told): writes a Version of ui.text_field, long ones in parts. told(result, is_unwritable): is_unwritable: this encoding doesn't have all of its characters, so the file wasn't touched. add(name, bytes): as that of the Around, but in UTF-8
--     For who reads and writes the file otherwise (pdog.encoded_file):
--       is_known(): whether somebody has said the encoding, or it was guessed before. begins(bytes) -> whether they begin a text, and whether that is in UTF-8, as far as can be seen
--       read_in(bytes) -> the content in UTF-8. packed(content) -> what to write, and in which form it is then, for ended; or nil, that, and why it can't be written. ended(form): it was written so; nil: it wasn't
--       is_plain(): the file is UTF-8 as it is, and so is what is written next
--       reads_otherwise(): the file turned out to be something else
--     use(around): what reads and writes the file from now on, as the window of the one before can be closed
--     earlier(bytes) -> the content in UTF-8 of an earlier version of the file, or nil if it was no text
--     on(changed, is_unsaved): changed(): the same file reads otherwise now. is_unsaved(): whether there is something that isn't in the file, so that this can't be
--     top(rule) -> what is to be said and asked about it, as things of a page. rule: what texts look like
--     is_other(): whether the file isn't UTF-8. to_utf8(): what is written next is in UTF-8, and so is the file from then on if that succeeds
--     actions(add): add("change_encoding", run)
--     out(fields): puts there what it has to have again
local changes = require("object_store.change_tracking")
local controls = require("ui.control")
local encodings = require("unicode.encodings")
local fields = require("ui.text_field")
local json = require("web.json")
local looks = require("ui.style_sheets")
local pieces = require("text.piece_tree")
local results = require("results")
local text_files = require("pdog.text_files")
local texts = require("unicode.text_operations")
local things = require("ui.page_description")
local way = require("pdog.viewer")

local M = {}

--: Options = { around = way.ViewerContext, language = Optional(String), saved = Map(String, json.Json) }
--: Encoded = { use = Function({ way.ViewerContext }, {}), earlier = Function({ String }, { Optional(String) }), read = Function({ Boolean, Function({ results.Result(Boolean), Optional(text_files.Read) }, {}) }, {}), replace = Function({ pieces.PieceTree, text_files.Form, Function({ results.Result(Boolean), Boolean }, {}) }, {}), bytes = Function({ String }, { String }), is_known = Function({}, { Boolean }), begins = Function({ String }, { Boolean, Boolean }), read_in = Function({ String }, { String }), packed = Function({ String }, { Optional(String), encodings.EncodingInfo, String }), ended = Function({ Optional(encodings.EncodingInfo) }, {}), is_plain = Function({}, { Boolean }), reads_otherwise = Function({}, {}), on = Function({ Function({}, {}), Function({}, { Boolean }) }, {}), top = Function({ Optional(looks.StyleRule) }, { List(things.PageElement) }), is_other = Function({}, { Boolean }), to_utf8 = Function({}, {}), actions = Function({ Function({ String, Function({}, {}) }, {}) }, {}), out = Function({ Map(String, json.Json) }, {}) }

local EXCERPT = 40

function M.new(o)
	--: is(o, Options)
	--: returns(Encoded)
	local around, saved, noted = o.around, o.saved, changes.create_change_log()
	-- id: the encoding of what was read last. is_guess: nobody has said it. chosen: the person has. is_asked: the choice is seen, also if it isn't a guess.
	local id, is_guess, chosen, is_asked = "utf-8", false, nil, false --: is(chosen, Optional(String))
	local written, next_written = text_files.unwritten("utf-8"), nil --: is(next_written, Optional(encodings.EncodingInfo))
	-- next_sample: what sample is once what was packed is in the file.
	local sample, next_sample = "", ""
	local said = saved.encoding
	if type(said) == "string" then if saved.encoding_is_guess == true then id, is_guess = said, true else chosen = said end end
	local changed, is_unsaved = nil, nil --: is(changed, Optional(Function({}, {}))); is(is_unsaved, Optional(Function({}, { Boolean })))

	local function read_in(bytes)
		--: is(bytes, String)
		--: returns(String)
		local now, is_only_guess = chosen, false --: is(now, Optional(String))
		if not now then
			now, is_only_guess = text_files.recognized(bytes, o.language, nil)
			-- Nothing better is known by now than what the person has seen so far.
			if now and is_only_guess and is_guess then now = id end
		end
		if not now then return bytes end
		local content, own = text_files.decoded(bytes, now)
		id, is_guess, written, sample = now, is_only_guess, own, text_files.sample(bytes)
		noted:record_change("encoding")
		return content
	end
	local function earlier(bytes)
		--: is(bytes, String)
		--: returns(Optional(String))
		local own, is_only_guess = text_files.recognized(bytes, o.language, nil)
		if not own then return nil end
		return (text_files.decoded(bytes, is_only_guess and id or own))
	end
	-- take(bytes, is_last) -> whether to go on.
	local function in_parts(is_again, take, told)
		--: is(is_again, Boolean); is(take, Function({ String, Boolean }, { Boolean })); is(told, results.ResultCallback(Boolean))
		--: returns()
		local read_parts = around.read_parts
		if read_parts then return read_parts(is_again, take, told) end
		local function hear(read)
			--: is(read, results.Result(String))
			if read.discriminator ~= "done" then return told(read) end
			take(read.value, true)
			told(results.success(true))
		end
		--: is(hear, results.ResultCallback(String))
		if is_again then around.read_again(hear) else around.read(hear) end
	end
	local function read_text(is_again, told)
		--: is(is_again, Boolean); is(told, Function({ results.Result(Boolean), Optional(text_files.Read) }, {}))
		--: returns()
		-- found: the encoding, if it was only seen in the middle of the file that it's another one than its beginning looks like.
		local function start(found)
			--: is(found, Optional(String))
			--: returns()
			local to_read = { id = found or chosen or is_guess and id or nil, is_guess = not found and not chosen and is_guess, language = o.language } --: is(to_read, text_files.ToRead)
			local reader, state = text_files.reader(to_read), "more" --: is(state, text_files.Added)
			in_parts(is_again or found ~= nil, function(bytes, is_last)
				state = reader.add(bytes, is_last)
				return state == "more"
			end, function(result)
				if result.discriminator ~= "done" then return told(result, nil) end
				if state == "none" then return told(result, nil) end
				if state == "again" then return start(reader.next_id()) end
				local read = reader.finish()
				id, is_guess, written, sample = read.id, read.is_guess or found ~= nil, read.written, read.sample
				noted:record_change("encoding")
				told(result, read)
			end)
		end
		start(nil)
	end

	-- letter: the character that can't be written, or nil if it's about bytes that mean nothing.
	local function why_not(to, letter, line)
		--: is(to, encodings.EncodingInfo); is(letter, Optional(String)); is(line, Optional(Number))
		--: returns(String)
		local name = text_files.label(to.encoding_id)
		if not letter or letter == "" or not line then return "Can't save text typed next to bytes that are invalid in " .. name .. ". Remove those bytes, or save as UTF-8." end
		return ("“%s” in line %d can't be encoded in %s. Save as UTF-8 to keep it."):format(letter, line, name)
	end
	-- What goes into the file, and in which form it is then; or nil and why not.
	local function packed(content)
		--: is(content, String)
		--: returns(Optional(String), encodings.EncodingInfo, String)
		local to = next_written or written
		local bytes, letter, line = text_files.encoded(content, to)
		if bytes then
			next_sample = text_files.sample(bytes)
			return bytes, to, ""
		end
		return nil, to, why_not(to, letter, line)
	end
	local function ended(form)
		--: is(form, Optional(encodings.EncodingInfo))
		--: returns()
		local is_now_utf8 = form ~= nil and next_written ~= nil
		next_written = nil
		if not form then return end
		written, sample = form, next_sample
		if not is_now_utf8 then return end
		id, chosen, is_guess, is_asked = form.encoding_id, form.encoding_id, false, false
		noted:record_change("encoding")
	end

	-- What the person sees and does -------------------------------------------------------------------------------------

	local function choose(new)
		--: is(new, String)
		--: returns()
		if new == id and not is_guess then return end
		if new ~= id and is_unsaved and is_unsaved() then return around.show_message("Save or discard your changes first.") end
		local is_other = new ~= id
		chosen, id, is_guess, is_asked = new, new, false, true
		noted:record_change("encoding")
		around.on_state_changed()
		if not is_other then return end
		if changed then changed() end
	end
	-- What each encoding makes of the same bytes: that's how people can tell which one it is.
	local function name_of(one)
		--: is(one, String)
		--: returns(String)
		local text, own = text_files.decoded(sample, one)
		if own.invalid_code_unit_count > 0 then return text_files.label(one) .. " · doesn't fit" end
		local short = texts.first_code_points((text:gsub("[%c ]+", " "):gsub("^ ", "")), EXCERPT)
		return text_files.label(one) .. (short == "" and "" or " · " .. short)
	end
	local source = { count_items = function() return #text_files.encodings end, find_key_at = function(i)
		local one = text_files.encodings[i]
		return one and one.id
	end, find_index_of = function(key)
		for i, one in ipairs(text_files.encodings) do if one.id == key then return i, true end end
		return 1, false
	end, get_name = name_of } --: is(source, controls.ItemSource)

	return { use = function(now) around = now end, read = read_text, replace = function(content, ends, told)
			local replace_parts = around.replace_parts
			if replace_parts and text_files.is_long(content) then
				local to = next_written or written
				local next_bytes, is_first, is_unwritable = text_files.writer(content, ends, to), true, false
				return replace_parts(function()
					local bytes, wrong = next_bytes()
					if wrong then
						is_unwritable = true
						return nil, why_not(to, wrong.letter, wrong.line)
					end
					if bytes and is_first then next_sample, is_first = text_files.sample(bytes), false end
					return bytes, nil
				end, function(result)
					ended(result.discriminator == "done" and to or nil)
					told(result, is_unwritable)
				end)
			end
			local bytes, form, why = packed(text_files.write(fields.get_version_text(content), ends))
			if not bytes then
				ended(nil)
				return told(results.failed(why), true)
			end
			around.replace(bytes, function(result)
				if result.discriminator == "done" then ended(form) else ended(nil) end
				told(result, false)
			end)
		end, earlier = earlier, is_known = function() return chosen ~= nil or is_guess end, begins = function(bytes)
			local now, is_only_guess = text_files.recognized(bytes, o.language, way.BEGINS)
			return now ~= nil, now == "utf-8" and not is_only_guess
		end, read_in = read_in, packed = packed, ended = ended, is_plain = function() return id == "utf-8" and written.invalid_code_unit_count == 0 and not next_written end, reads_otherwise = function() if changed then changed() end end,
		bytes = function(content)
			local bytes = packed(content)
			if not bytes then around.show_message("Saved as UTF-8: " .. text_files.label(written.encoding_id) .. " can't encode all of its characters.") end
			return bytes or content
		end, on = function(changed_, is_unsaved_) changed, is_unsaved = changed_, is_unsaved_ end, top = function(rule)
			noted:record_read("encoding")
			local out = {} --: is(out, List(things.PageElement))
			if not is_guess and not is_asked and written.invalid_code_unit_count == 0 then return out end
			local count = written.invalid_code_unit_count
			if is_guess then out[1] = { discriminator = "text", key = "encoding_said", style_rule = rule, text = "Encoding guessed. If characters look wrong, choose another." } end
			if count > 0 then
				out[#out + 1] = { discriminator = "text", key = "encoding_broken", style_rule = rule, text = (count == 1 and "1 byte isn't" or count .. " bytes aren't") .. " valid in " .. text_files.label(id) .. ". Saving keeps " .. (count == 1 and "it" or "them") .. " as in the file." }
			end
			out[#out + 1] = { discriminator = "one_of", key = "encoding", accessible_name = "Encoding", item_source = source, selected_key = id, set_selected_key = choose }
			return out
		end, is_other = function()
			noted:record_read("encoding")
			return id ~= "utf-8" or written.invalid_code_unit_count > 0
		end, to_utf8 = function() next_written = text_files.unwritten("utf-8") end, actions = function(add)
			add("change_encoding", function()
				is_asked = true
				noted:record_change("encoding")
			end)
		end, out = function(fields)
			local now = chosen or is_guess and id
			if now then fields.encoding = now end
			if now and not chosen then fields.encoding_is_guess = true end
		end }
end

return M
