-- A file with unsaved changes: reading returns the draft, and replacing writes the actual file, but only if that still has the content that the draft is based on.
--
--   drafted.new({ tools, look, field }) -> Drafted. look: the actual file, as in pdog.resource_file. field: stores the text of the draft, so that it's saved in the journal. It's never shown
--     look: the file with the draft
--     text(): the draft, or nil. set(text, base): sets it. base: the content of the actual file. If both are equal, there's no draft. Returns a function that restores the previous draft. clear()
--     compare(told): checks the actual file: "base": unchanged; "draft": it has the content of the draft; "other"
--     rebase(told): bases the draft on the current content of the actual file
--     out() -> JSON without the text, or nil without a draft. back(saved): restores it
local file_at = require("pdog.resource_file")
local fields = require("ui.text_field")
local files = require("files.file")
local json = require("web.json")
local results = require("results")
local text_files = require("pdog.text_files")

local M = {}

-- base: the digest of the content that the draft is based on
--: Draft = { text = String, base = String }
--: Options = { tools = results.EventLoop, look = file_at.Look, field = fields.Field }
--: is_data_type(Options)
--: Drafted = { look = file_at.Look, text = Function({}, { Optional(String) }), set = Function({ String, String }, { Function({}, {}) }), clear = Function({}, {}), compare = Function({ results.ResultCallback(String) }, { results.Operation }), rebase = Function({ results.ResultCallback(Boolean) }, { results.Operation }), out = Function({}, { Optional(json.Json) }), back = Function({ Optional(json.Json) }, {}) }

local CHANGED = "another app changed the file"

function M.new(o)
	--: is(o, Options)
	--: returns(Drafted)
	local tools, draft = o.tools, nil
	--: is(draft, Optional(Draft))
	local function now_draft(new)
		--: is(new, Optional(Draft))
		--: returns()
		draft = new
		local text = new and new.text or ""
		if o.field:get_text() ~= text then o.field.edited_text:reset_text(text) end
	end
	local function read_real(told)
		--: is(told, results.ResultCallback(String))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		steps.set_current_operation(o.look(function(found)
			if found.discriminator ~= "done" then return told(found) end
			steps.set_current_operation(found.value.read(told))
		end))
		return steps.operation
	end
	local function file_of(real, own)
		--: is(real, files.File); is(own, Draft)
		--: returns(files.File)
		local text, replace = own.text, real.replace
		local out = { is_same_as = function() return false end, size_bytes = #text, changed_at_unix_seconds = nil, version = nil, is_program = nil, unpacked_bytes_before_start = nil, data_losses_on_change = real.data_losses_on_change,
			read = function(told) return results.deliver_later(tools, told, results.success(text)) end,
			read_part = function(range, told) return results.deliver_later(tools, told, results.success(text:sub(range.from_byte + 1, range.from_byte + range.byte_count))) end,
			replace = replace and function(content, told)
				local steps = results.create_operation_sequence()
				steps.set_current_operation(real.read(function(read)
					if read.discriminator ~= "done" then return told(read) end
					if not text_files.is_digest_of(own.base, read.value) then return told(results.failed(CHANGED)) end
					steps.set_current_operation(replace(content, function(replaced)
						if replaced.discriminator ~= "done" then return told(replaced) end
						if draft == own then now_draft(nil) end
						told(replaced)
					end))
				end))
				return steps.operation
			end or nil } --: is(out, files.File)
		return out
	end
	return { look = function(told)
		return o.look(function(found)
			local own = draft
			if found.discriminator ~= "done" or not own then return told(found) end
			told(results.success(file_of(found.value, own)))
		end)
	end, text = function() return draft and draft.text end, set = function(text, base)
		local before = draft
		now_draft(text ~= base and { text = text, base = text_files.digest(base) } or nil)
		return function() now_draft(before) end
	end, clear = function() now_draft(nil) end, compare = function(told)
		return read_real(function(read)
			if read.discriminator ~= "done" then return told(read) end
			local own = draft
			told(results.success(own and text_files.is_digest_of(own.base, read.value) and "base" or own and read.value == own.text and "draft" or "other"))
		end)
	end, rebase = function(told)
		return read_real(function(read)
			if read.discriminator ~= "done" then return told(read) end
			local own = draft
			if own then draft = { text = own.text, base = text_files.digest(read.value) } end
			told(results.success(true))
		end)
	end, out = function()
		local own = draft
		return own and { discriminator = "object", fields = { base = own.base } } or nil
	end, back = function(saved)
		if type(saved) ~= "table" or saved.discriminator ~= "object" then return end
		-- Earlier versions had the text here.
		local text, base = saved.fields.text or o.field:get_text(), saved.fields.base
		if type(text) == "string" and text ~= "" and type(base) == "string" then now_draft({ text = text, base = base }) end
	end }
end

return M
