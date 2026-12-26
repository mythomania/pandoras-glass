-- A file that is read by itself (everything.file_at), as if it were in UTF-8. It's only converted, and then as a whole, if it isn't.
--
--   encoded_file.new({ tools, look, encoding, begins }) -> Encoded_file. look: file_at's. encoding: an everything.encoded. begins: the first bytes, as around.begins tells them
--     look: such a Look. again(): the encoding is another one now
local encoded = require("everything.encoded")
local file_at = require("everything.file_at")
local files = require("files.file")
local json = require("web.json")
local results = require("results")

local M = {}

--: Options = { tools = results.Tools, look = file_at.Look, encoding = encoded.Encoded, begins = String }
--: Encoded_file = { look = file_at.Look, again = Function({}, {}) }

function M.new(o)
	--: is(o, Options)
	local encoding = o.encoding
	local is_text, is_plain = encoding.begins(o.begins)
	-- needs_all: it has to be converted. last: the content that was converted last, and of which file.
	local needs_all, last_sign, last_content = encoding.is_known() or is_text and not is_plain, "", ""
	local function sign_of(real) return ("%s %s %s"):format(tostring(real.size_bytes), tostring(real.changed_at_unix_seconds), real.version or "") end
	--: is_function(sign_of, { files.File }, { String })
	-- It's UTF-8 as far as anybody knows, which is looked at while it's read.
	local function watched(real)
		--: is(real, files.File)
		local out = { is_same_as = real.is_same_as, size_bytes = real.size_bytes, changed_at_unix_seconds = real.changed_at_unix_seconds, version = real.version, is_program = real.is_program, unpacks_before_bytes = real.unpacks_before_bytes,
			loses_if_changed = real.loses_if_changed, replace = real.replace, read = real.read, read_part = function(range, told)
				return real.read_part(range, function(part)
					local some = part.is == "done" and part.value or ""
					if not needs_all then
						if range.from_byte > 0 then some = some:gsub("^[\128-\191][\128-\191]?[\128-\191]?", "") end
						if not json.is_utf8((some:gsub("[\192-\255][\128-\191]*$", ""))) then
							needs_all = true
							encoding.reads_otherwise()
						end
					end
					told(part)
				end)
			end } --: is(out, files.File)
		return out
	end
	--: is_function(watched, { files.File }, { files.File })
	local function in_utf8(real, content)
		--: is(real, files.File); is(content, String)
		local put = real.replace
		local out = { is_same_as = real.is_same_as, size_bytes = #content, changed_at_unix_seconds = real.changed_at_unix_seconds, version = real.version, is_program = real.is_program, unpacks_before_bytes = nil,
			loses_if_changed = real.loses_if_changed, read = function(told) return results.later(o.tools, told, results.done(content)) end, read_part = function(range, told)
				return results.later(o.tools, told, results.done(content:sub(range.from_byte + 1, range.from_byte + range.count_bytes)))
			end, replace = put and function(new, told)
				local bytes, form, why = encoding.packed(new)
				if not bytes then
					encoding.ended(nil)
					return results.later(o.tools, told, results.failed(why))
				end
				return put(bytes, function(result)
					if result.is ~= "done" then
						encoding.ended(nil)
						return told(result)
					end
					encoding.ended(form)
					needs_all = not encoding.is_plain()
					last_sign, last_content = sign_of(result.value), new
					told(results.done(in_utf8(result.value, new)))
				end)
			end or nil } --: is(out, files.File)
		return out
	end
	--: is_function(in_utf8, { files.File, String }, { files.File })
	local function converted_look(told)
		local steps = results.steps()
		steps.now(o.look(function(found)
			if found.is ~= "done" then return told(found) end
			local real = found.value
			if not needs_all and encoding.is_plain() then return told(results.done(watched(real))) end
			local sign = sign_of(real)
			if real.changed_at_unix_seconds and sign == last_sign then return told(results.done(in_utf8(real, last_content))) end
			steps.now(real.read(function(read)
				if read.is ~= "done" then return told(read) end
				local content = encoding.read_in(read.value)
				last_sign, last_content = sign, content
				needs_all = not encoding.is_plain()
				told(results.done(in_utf8(real, content)))
			end))
		end))
		return steps.running
	end
	--: is(converted_look, file_at.Look)
	return { look = converted_look, again = function() needs_all, last_sign = true, "" end }
end
--: is_function(M.new, { Options }, { Encoded_file })

return M
