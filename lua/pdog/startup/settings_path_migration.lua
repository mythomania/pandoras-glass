-- What people wrote into settings.toml by names that are others now: the paths of the program's own folders and what is in them, once those have moved (pdog.startup.folder_migration), and the name of a setting.
--
--   moved_settings.text(text, led) -> the text of the file, with what a change of a setting wouldn't reach or would lose: its first line, a comment, leads other editors to the schema where that is now (docs/settings.md)

--   moved_settings.change(settings, looks, led) -> nil, or why it can't be changed. Nothing is written if nothing has another name
--     led: pdog.joined_sessions'
local declared = require("data.declared")
local looks_of = require("pdog.appearance")
local own_settings = require("pdog.settings")
local percent = require("web.percent_encoding")

local M = {}

local SECTION, EARLIER_LUA, LUA = "code_help", "everything_lua", "pdog_lua"

function M.text(text, led)
	--: is(text, String); is(led, Function({ String }, { String }))
	--: returns(String)
	local before, address, rest = text:match("^(#:schema )file://([^\r\n]*)(.*)$")
	local path = address and percent.decode(address)
	local now = path and led(path)
	if before and rest and now and now ~= path then text = before .. percent.file_url_from_path(now) .. rest end
	-- As a line of its own, the setting keeps the comment beside it. However else it's written, M.change finds it.
	if not text:find(LUA, 1, true) then text = text:gsub("(\n[ \t]*)" .. EARLIER_LUA .. "([ \t]*=)", "%1" .. LUA .. "%2") end
	return text

end

function M.change(settings, looks, led)
	--: is(settings, own_settings.Settings); is(looks, looks_of.Looks); is(led, Function({ String }, { String }))
	--: returns(Optional(String))
	local value = declared.find_value(settings.fields(), { SECTION, EARLIER_LUA })
	local trouble = nil --: is(trouble, Optional(String))
	if value ~= nil then
		local changes = { { names = { SECTION, EARLIER_LUA }, value = nil } } --: is(changes, List(declared.Change))
		if declared.find_value(settings.fields(), { SECTION, LUA }) == nil then changes[2] = { names = { SECTION, LUA }, value = value } end
		trouble = settings.change(changes)
	end
	return looks.changes.update_moved_addresses(function(path)
		local now = led(path)
		return now ~= path and now or nil
	end) or trouble
end

return M
