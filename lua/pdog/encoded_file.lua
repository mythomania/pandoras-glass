-- A file that is read by itself (pdog.resource_file), as if it were in UTF-8. It's only converted, and then as a whole, if it isn't.
--
--   encoded_file.new({ tools, look, encoding, begins }) -> Encoded_file. look: file_at's. encoding: an pdog.transcoded_text_file. begins: the first bytes, as around.begins tells them
--     look: such a Look. again(): the encoding is another one now
local encoded = require("pdog.transcoded_text_file")
local file_at = require("pdog.resource_file")
local files = require("files.file")
local json = require("web.json")
local results = require("results")

local M = {}

--: Options = { tools = results.EventLoop, look = file_at.Look, encoding = encoded.Encoded, begins = String }
--: is_data_type(Options)
--: Encoded_file = { look = file_at.Look, again = Function({}, {}) }

function M.new(o)
	--: is(o, Options)
	--: returns(Encoded_file)
	local encoding = o.encoding
	local is_text, is_plain = encoding.begins(o.begins)
	-- needs_all: it has to be converted. last: the content that was converted last, and of which file.
	local needs_all, last_sign, last_content = encoding.is_known() or is_text and not is_plain, "", ""
	local function sign_of(real)
		--: is(real, files.File)
		--: returns(String)
		return ("%s %s %s"):format(tostring(real.size_bytes), tostring(real.changed_at_unix_seconds), real.version or "")
	end
	-- It's UTF-8 as far as anybody knows, which is looked at while it's read.
	local function watched(real)
		--: is(real, files.File)
		--: returns(files.File)
		local out = { is_same_as = real.is_same_as, size_bytes = real.size_bytes, changed_at_unix_seconds = real.changed_at_unix_seconds, version = real.version, is_program = real.is_program, unpacked_bytes_before_start = real.unpacked_bytes_before_start,
			data_losses_on_change = real.data_losses_on_change, replace = real.replace, read = real.read, read_part = function(range, told)
				return real.read_part(range, function(part)
					local some = part.discriminator == "done" and part.value or ""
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
	local function in_utf8(real, content)
		--: is(real, files.File); is(content, String)
		--: returns(files.File)
		local put = real.replace
		local out = { is_same_as = real.is_same_as, size_bytes = #content, changed_at_unix_seconds = real.changed_at_unix_seconds, version = real.version, is_program = real.is_program, unpacked_bytes_before_start = nil,
			data_losses_on_change = real.data_losses_on_change, read = function(told) return results.deliver_later(o.tools, told, results.success(content)) end, read_part = function(range, told)
				return results.deliver_later(o.tools, told, results.success(content:sub(range.from_byte + 1, range.from_byte + range.byte_count)))
			end, replace = put and function(new, told)
				local bytes, form, why = encoding.packed(new)
				if not bytes then
					encoding.ended(nil)
					return results.deliver_later(o.tools, told, results.failed(why))
				end
				return put(bytes, function(result)
					if result.discriminator ~= "done" then
						encoding.ended(nil)
						return told(result)
					end
					encoding.ended(form)
					needs_all = not encoding.is_plain()
					last_sign, last_content = sign_of(result.value), new
					told(results.success(in_utf8(result.value, new)))
				end)
			end or nil } --: is(out, files.File)
		return out
	end
	local function converted_look(told)
		local steps = results.create_operation_sequence()
		steps.set_current_operation(o.look(function(found)
			if found.discriminator ~= "done" then return told(found) end
			local real = found.value
			if not needs_all and encoding.is_plain() then return told(results.success(watched(real))) end
			local sign = sign_of(real)
			if real.changed_at_unix_seconds and sign == last_sign then return told(results.success(in_utf8(real, last_content))) end
			steps.set_current_operation(real.read(function(read)
				if read.discriminator ~= "done" then return told(read) end
				local content = encoding.read_in(read.value)
				last_sign, last_content = sign, content
				needs_all = not encoding.is_plain()
				told(results.success(in_utf8(real, content)))
			end))
		end))
		return steps.operation
	end
	--: is(converted_look, file_at.Look)
	return { look = converted_look, again = function() needs_all, last_sign = true, "" end }
end

return M
