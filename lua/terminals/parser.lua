-- Takes what a program writes to a terminal apart: text, control characters and sequences (ECMA-48, in the states of DEC's terminals as Paul Williams
-- has written them down, https://vt100.net/emu/dec_ansi_parser).
--
--   parser.new(heard) -> read(bytes): calls one of heard's functions for each thing, in order. What is cut off goes on with the next bytes
--   heard:
--     text(bytes, from, to): characters in UTF-8, or what isn't valid, without control characters. A character can be cut at the end: it comes as a whole
--       later
--     control(byte): below 32
--     escape(final): of ESC, with what is between, such as "(B"
--     sequence(kind, numbers): of CSI: kind has what is before and after the numbers, such as "?h", ">u", "$r". numbers: as text
--     string(is, content): is: "device" (DCS), "system" (OSC), "program" (APC). One that is longer than LONGEST of its kind is left out
--   The C1 characters U+0080 to U+009F do nothing: in UTF-8 nothing needs them, and terminals don't agree on them
local M = {}

local byte, find, sub = string.byte, string.find, string.sub

--: Is = OneOf("device", "system", "program", "nothing")
--: Heard = { text = Function({ String, Number, Number }, {}), control = Function({ Number }, {}), escape = Function({ String }, {}), sequence = Function({ String, String }, {}), string = Function({ Is, String }, {}) }
--: is_data_type(Heard)

-- A picture comes in parts of 4096 bytes in Kitty's protocol, but whoever sends all at once is understood by others, too. The others are for a
-- copied text.
local LONGEST = 1048576 * 8
-- What a sequence has between its beginning and its end. xterm takes 30 numbers.
local LONGEST_SEQUENCE = 1024

local STRINGS = { P = "device", ["]"] = "system", _ = "program", ["^"] = "nothing", X = "nothing" }
--: is(STRINGS, Map(String, Is))

function M.new(heard)
	--: is(heard, Heard)
	--: returns(Function({ String }, {}))
	-- "ground", "escape", "sequence", "string", or "ending": after an ESC in a string.
	local state, held, rest = "ground", "", ""
	local is, parts, size = "nothing", {}, 0
	--: is(is, Is)
	--: is(parts, List(String))

	local function finish_string()
		local content = size <= LONGEST and table.concat(parts) or nil
		local own = is
		parts, size, is, state = {}, 0, "nothing", "ground"
		if content and own ~= "nothing" then heard.string(own, content) end
	end

	-- One byte of an escape or a sequence that isn't as short and simple as nearly all are.
	local function step(b, char)
		--: is(b, Number)
		--: is(char, String)
		--: returns()
		if b == 27 then
			state, held = "escape", ""
		elseif b == 24 or b == 26 then
			state = "ground"
		elseif b < 32 then
			heard.control(b)
		elseif b == 127 then
			return
		elseif b > 127 then
			state = "ground"
		elseif state == "escape" then
			if held == "" and char == "[" then
				state, held = "sequence", ""
			elseif held == "" and STRINGS[char] then
				state, is, parts, size = "string", STRINGS[char] or "nothing", {}, 0
			elseif b < 48 then
				held = #held < 8 and held .. char or held
			else
				state = "ground"
				heard.escape(held .. char)
			end
		elseif b < 64 then
			-- One that is too long is read to its end, and then does nothing.
			if #held <= LONGEST_SEQUENCE then held = held .. char end
		else
			state = "ground"
			local before, numbers, between = held:match("^([<=>?]*)([%d:;]*)([ -/]*)$")
			if before and numbers and between and #held <= LONGEST_SEQUENCE then heard.sequence(before .. between .. char, numbers) end
		end
	end

	return function(bytes)
		--: is(bytes, String)
		if rest ~= "" then
			bytes, rest = rest .. bytes, ""
		end
		local at, count = 1, #bytes
		while at <= count do
			if state == "ground" then
				local b = byte(bytes, at) or 0
				if b >= 32 and b ~= 127 then
					local last = at
					local after = byte(bytes, last + 1)
					while after and after >= 32 and after ~= 127 do
						last = last + 1
						after = byte(bytes, last + 1)
					end
					local stop = last
					if last == count then
						-- Whether the last character is whole.
						local from = last
						while from > at and from > last - 3 and (byte(bytes, from) or 0) >= 128 and (byte(bytes, from) or 0) < 192 do from = from - 1 end
						local lead = byte(bytes, from) or 0
						local needs = lead >= 240 and lead < 245 and 4 or lead >= 224 and lead < 240 and 3 or lead >= 194 and lead < 224 and 2 or 1
						if from + needs - 1 > last then
							stop = from - 1
							rest = sub(bytes, from)
						end
					end
					if stop >= at then heard.text(bytes, at, stop) end
					at = last + 1
				elseif b == 27 then
					local _, to, kind, numbers, final = find(bytes, "^\27%[([?>]?)([%d;:]*)([@-~])", at)
					if to and type(kind) == "string" and type(numbers) == "string" and type(final) == "string" and #numbers <= LONGEST_SEQUENCE then
						heard.sequence(kind .. final, numbers)
						at = to + 1
					else
						state, held = "escape", ""
						at = at + 1
					end
				else
					if b < 32 and b ~= 24 and b ~= 26 then heard.control(b) end
					at = at + 1
				end
			elseif state == "string" then
				local stop = find(bytes, is == "system" and "[\7\24\26\27]" or "[\24\26\27]", at)
				local last = (stop or count + 1) - 1
				size = size + last - at + 1
				if last >= at and size <= LONGEST and is ~= "nothing" then parts[#parts + 1] = sub(bytes, at, last) end
				at = last + 1
				if stop then
					local b = byte(bytes, stop)
					at = stop + 1
					if b == 7 then finish_string()
					elseif b == 27 then state = "ending"
					else state, parts = "ground", {} end
				end
			elseif state == "ending" then
				-- Another ESC than that of ESC \ ends it, too, without the string meaning anything.
				if byte(bytes, at) == 92 then
					at = at + 1
					finish_string()
				else
					state, held, parts = "escape", "", {}
				end
			else
				step(byte(bytes, at) or 0, sub(bytes, at, at))
				at = at + 1
			end
		end
	end
end

return M
