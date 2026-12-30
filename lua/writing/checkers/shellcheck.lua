-- ShellCheck (shellcheck.net), for scripts of sh, bash, dash and ksh: a checked.Checker.
--
-- Its output is that of --format=json1 (shellcheck(1), "FORMATS"): { "comments": [ { line, endLine, column, endColumn, level, code, message, fix } ] }, lines and columns from 1, a tab one column.
-- Its settings: shellcheck(1), "RC FILES": .shellcheckrc or shellcheckrc beside the script or above, else ~/.shellcheckrc, else $XDG_CONFIG_HOME/shellcheckrc.
-- fix: null or { "replacements": [ { line, endLine, column, endColumn, insertionPoint, precedence, replacement } ] }. It returns 0 if nothing was found, 1 if something was, and more if it couldn't check.
local checked = require("writing.external_checker")
local helpers = require("writing.language_assistant")
local json = require("web.json")

-- The levels of shellcheck(1), "--severity".
local KINDS = { error = "mistake", warning = "doubt", info = "hint", style = "hint" } --: is(KINDS, Map(String, helpers.ProblemKind))
-- The endings by which it knows a dialect itself when it has the file's name, which it doesn't here (shellcheck(1), "--shell").
local DIALECTS = { bash = "bash", bats = "bats", dash = "dash", ksh = "ksh" } --: is(DIALECTS, Map(String, String))

--: local Json = json.Json

local function field(value, name)
	--: is(value, Optional(Json)); is(name, String)
	--: returns(Optional(Json))
	if type(value) ~= "table" or value.discriminator ~= "object" then return nil end
	return value.fields[name]
end

local function items_of(value)
	--: is(value, Optional(Json))
	--: returns(List(Json))
	if type(value) ~= "table" or value.discriminator ~= "list" then return {} end
	return value.items
end

local function number(value, name)
	--: is(value, Json); is(name, String)
	--: returns(Number)
	local own = field(value, name)
	return type(own) == "number" and own or 1
end

-- from, to: the bytes that an entry with line, endLine, column and endColumn is about.
local function span(one, lines)
	--: is(one, Json); is(lines, checked.Lines)
	--: returns(Number, Number)
	local from = lines.byte_at(number(one, "line"), number(one, "column"))
	return from, math.max(from, lines.byte_at(number(one, "endLine"), number(one, "endColumn")))
end

local function fits(name, text)
	--: is(name, String); is(text, String)
	--: returns(Boolean)
	local line = text:match("^#![^\r\n]*") or ""
	if line:find("zsh", 1, true) or line:find("fish", 1, true) then return false end
	return line ~= "" or not (name:find("zsh", 1, true) or name:find("%.fish$"))
end

local function words(name, text)
	--: is(name, String); is(text, String)
	--: returns(List(String))
	local out = { "--format=json1", "--color=never" } --: is(out, List(String))
	local dialect = DIALECTS[name:match("%.([^./]+)$") or ""]
	if dialect and not text:find("^#!") then out[#out + 1] = "--shell=" .. dialect end
	out[#out + 1] = "-"
	return out
end

local function read(ended, lines)
	--: is(ended, checked.Ended); is(lines, checked.Lines)
	if ended.code > 1 then return nil, ended.said:match("^%s*(.-)%s*$") end
	local value, why = json.parse(ended.output)
	if value == nil then return nil, why end
	local out = {} --: is(out, List(checked.Found))
	for _, one in ipairs(items_of(field(value, "comments"))) do
		local from, to = span(one, lines)
		local level, code, message = field(one, "level"), field(one, "code"), field(one, "message")
		local changes = {} --: is(changes, List(checked.Change))
		for _, part in ipairs(items_of(field(field(one, "fix"), "replacements"))) do
			local first, last = span(part, lines)
			local text = field(part, "replacement")
			changes[#changes + 1] = { from_byte = first, to_byte = last, text = type(text) == "string" and text or "" }
		end
		local name = type(code) == "number" and ("SC%d"):format(code) or "ShellCheck"
		out[#out + 1] = { from_byte = from, to_byte = to, kind = KINDS[type(level) == "string" and level or ""] or "hint", message = (type(message) == "string" and message or "") .. " (" .. name .. ")",
			fixes = #changes > 0 and { { title = "Apply fix for " .. name, changes = changes } } or {} }
	end
	return out, nil
end

local own = { name = "shellcheck", program = "shellcheck", settings_files = { ".shellcheckrc", "shellcheckrc" }, home_settings = { ".shellcheckrc" }, config_settings = { "shellcheckrc", "shellcheck" }, fits = fits, words = words, read = read } --: is(own, checked.Checker)
return own
