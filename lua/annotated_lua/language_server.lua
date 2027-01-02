-- The checker as a language server for this repository (docs/types.md, "In an editor"), as serving_editor.lua starts it.
-- outside, besides what starting.lua hands out: stream: to the editor. tools: { now_ms, schedule }
--   ended(is_good, why): the editor is done with it
local outside = ...
local new_helper = require("annotated_lua.helper")
local listed = require("annotated_lua.listed")
local language_server = outside.library("writing.language_server")
local results = outside.library("results")
local streams = outside.library("net.streams")

-- A folder can be removed while they are listed.
local files = { list_directory = function(path) return outside.files.list_directory(path) or {} end }
local function list()
	local all = {}
	for path in listed(files, outside.root, function(path) return path:find("%.lua$") ~= nil end):gmatch("[^%z]+") do
		all[#all + 1] = path
	end
	return all
end
local helper, texts = new_helper(outside, { tools = outside.tools, list = list, read = function(path)
	return (outside.files.read_file(outside.root .. "/" .. path))
end })

local link
local hear = language_server.create_language_server(outside.tools, helper, outside.root, { on_files_changed = texts.was_changed, read_unopened_text = function(name, told)
	local text = texts.read(name)
	return results.deliver_later(outside.tools, told, text and results.success(text) or results.failed("cannot read " .. name))
end, send_bytes = function(bytes) link:send(bytes) end, on_editor_disconnected = function(is_good, why)
	-- The answer to the last question may still be on its way.
	outside.tools.schedule(function() outside.ended(is_good, why) end, outside.tools.now_ms())
end })
link = streams.create_link(outside.stream, { on_data = hear, on_ended = function(why) outside.ended(why == "closed", why) end })
return true
