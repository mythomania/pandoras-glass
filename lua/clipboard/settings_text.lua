-- Changes single settings in the text of clipboard.json, so that everything else stays as the user wrote it, including its formatting.
--
--   settings_text.with(text, name, is_so) -> the text with this value of a setting that is true or false
--   settings_text.excluding(text, program, shipped) -> the text with a first rule by which nothing from this program is remembered. shipped: the text of the default settings, whose rules apply as long as the file has none
--   settings_text.including(text, program) -> the text without that rule, or nil: it isn't there in this form
--   All expect valid JSON with an object. What they return has to be read again before it's saved.
local json = require("web.json")

local M = {}

-- Adds a member at the beginning of the object.
local function with_member(text, member)
	--: is(text, String); is(member, String)
	local before, space, rest = text:match("^(%s*{)(%s*)(.*)$")
	if not before or not space or not rest then return text end
	return before .. "\n\t" .. member .. (rest:sub(1, 1) == "}" and "\n" or "," .. (space ~= "" and space or "\n\t")) .. rest
end
--: is_function(with_member, { String, String }, { String })

function M.with(text, name, is_so)
	--: is(text, String); is(name, String); is(is_so, Boolean)
	local new, count = text:gsub('("' .. name .. '"%s*:%s*)%l+', "%1" .. tostring(is_so), 1)
	return count > 0 and new or with_member(text, '"' .. name .. '": ' .. tostring(is_so))
end
--: is_function(M.with, { String, String, Boolean }, { String })

function M.excluding(text, program, shipped)
	--: is(text, String); is(program, String); is(shipped, String)
	local rule = '\n\t\t{ "when": { "program": ' .. json.write(program) .. ' }, "remember": "no" }'
	local own = text:find('"rules"%s*:%s*%[') and text or with_member(text, shipped:match('"rules": %[.-\n\t%]') or '"rules": []')
	local _, last = own:find('"rules"%s*:%s*%[')
	if not last then return text end
	local rest = own:sub(last + 1)
	return own:sub(1, last) .. rule .. (rest:find("^%s*%]") and "\n\t" .. rest:gsub("^%s+", "") or "," .. rest)
end
--: is_function(M.excluding, { String, String, String }, { String })

function M.including(text, program)
	--: is(text, String); is(program, String)
	local name = json.write(program):gsub("%p", "%%%0")
	local rule = '%s*{%s*"when"%s*:%s*{%s*"program"%s*:%s*' .. name .. '%s*}%s*,%s*"remember"%s*:%s*"no"%s*}'
	local first, last = text:find(rule .. "%s*,")
	if not first then first, last = text:find("," .. rule) end
	if not first then first, last = text:find(rule) end
	if not first or not last then return nil end
	return text:sub(1, first - 1) .. text:sub(last + 1)
end
--: is_function(M.including, { String, String }, { Optional(String) })

return M
