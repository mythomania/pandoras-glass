-- A file as somebody has rewritten it, but not saved it: whoever reads the file gets the draft, and whoever replaces it writes the real file, if that is still the one that the draft was made of.
--
--   drafted.new({ tools, look, field }) -> Drafted. look: the real file, as everything.file_at has it. field: where the draft is, so that it's written down as what is typed is; it's never seen
--     look: the same with the draft. text(): the draft, or nil. set(text, base): text instead of base, the content of the real file; the same one twice: no draft -> back: as it was before that. clear()
--     compare(told): tells what the real file has now: "base"; "draft": what is in the draft is in the file, too; "other"
--     rebase(told): the draft holds for what the real file has now, whatever that is
--     out() -> JSON without the text, which the field has; or nil without a draft. back(saved): as it was then
local file_at = require("everything.file_at")
local fields = require("ui.field")
local files = require("files.file")
local json = require("web.json")
local results = require("results")
local text_files = require("everything.text_files")

local M = {}

-- base: the digest of the content that it's instead of
--: Draft = { text = String, base = String }
--: Options = { tools = results.Tools, look = file_at.Look, field = fields.Field }
--: Drafted = { look = file_at.Look, text = Function({}, { Optional(String) }), set = Function({ String, String }, { Function({}, {}) }), clear = Function({}, {}), compare = Function({ results.Told(String) }, { results.Running }), rebase = Function({ results.Told(Boolean) }, { results.Running }), out = Function({}, { Optional(json.Json) }), back = Function({ Optional(json.Json) }, {}) }

local CHANGED = "another program changed the file"

function M.new(o)
	--: is(o, Options)
	local tools, draft = o.tools, nil
	--: is(draft, Optional(Draft))
	local function now_draft(new)
		--: is(new, Optional(Draft))
		draft = new
		local text = new and new.text or ""
		if o.field:text() ~= text then o.field.on:start_over(text) end
	end
	--: is_function(now_draft, { Optional(Draft) }, {})
	local function read_real(told)
		--: is(told, results.Told(String))
		local steps = results.steps()
		steps.now(o.look(function(found)
			if found.is ~= "done" then return told(found) end
			steps.now(found.value.read(told))
		end))
		return steps.running
	end
	--: is_function(read_real, { results.Told(String) }, { results.Running })
	local function file_of(real, own)
		--: is(real, files.File); is(own, Draft)
		local text, replace = own.text, real.replace
		local out = { is_same_as = function() return false end, size_bytes = #text, changed_at_unix_seconds = nil, version = nil, is_program = nil, unpacks_before_bytes = nil, loses_if_changed = real.loses_if_changed,
			read = function(told) return results.later(tools, told, results.done(text)) end,
			read_part = function(range, told) return results.later(tools, told, results.done(text:sub(range.from_byte + 1, range.from_byte + range.count_bytes))) end,
			replace = replace and function(content, told)
				local steps = results.steps()
				steps.now(real.read(function(read)
					if read.is ~= "done" then return told(read) end
					if not text_files.is_digest_of(own.base, read.value) then return told(results.failed(CHANGED)) end
					steps.now(replace(content, function(replaced)
						if replaced.is ~= "done" then return told(replaced) end
						if draft == own then now_draft(nil) end
						told(replaced)
					end))
				end))
				return steps.running
			end or nil } --: is(out, files.File)
		return out
	end
	--: is_function(file_of, { files.File, Draft }, { files.File })
	return { look = function(told)
		return o.look(function(found)
			local own = draft
			if found.is ~= "done" or not own then return told(found) end
			told(results.done(file_of(found.value, own)))
		end)
	end, text = function() return draft and draft.text end, set = function(text, base)
		local before = draft
		now_draft(text ~= base and { text = text, base = text_files.digest(base) } or nil)
		return function() now_draft(before) end
	end, clear = function() now_draft(nil) end, compare = function(told)
		return read_real(function(read)
			if read.is ~= "done" then return told(read) end
			local own = draft
			told(results.done(own and text_files.is_digest_of(own.base, read.value) and "base" or own and read.value == own.text and "draft" or "other"))
		end)
	end, rebase = function(told)
		return read_real(function(read)
			if read.is ~= "done" then return told(read) end
			local own = draft
			if own then draft = { text = own.text, base = text_files.digest(read.value) } end
			told(results.done(true))
		end)
	end, out = function()
		local own = draft
		return own and { is = "object", fields = { base = own.base } } or nil
	end, back = function(saved)
		if type(saved) ~= "table" or saved.is ~= "object" then return end
		-- Earlier versions had the text here.
		local text, base = saved.fields.text or o.field:text(), saved.fields.base
		if type(text) == "string" and text ~= "" and type(base) == "string" then now_draft({ text = text, base = base }) end
	end }
end
--: is_function(M.new, { Options }, { Drafted })

return M
