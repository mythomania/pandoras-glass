-- The checker as a language server for this repository (docs/types.md, "In an editor"), as lua/writing/language_server_start.lua starts it.
-- outside, besides what start.lua hands out: files: files.on_disk. root: the path of the repository. stream: to the editor. tools: { now_ms, wake }
--   ended(is_good, why): the editor is done with it
local outside = ...
local new_helper = require("annotated_lua.helper")
local listed = require("annotated_lua.listed")
local language_server = outside.library("writing.language_server")
local results = outside.library("results")
local streams = outside.library("net.streams")

-- A folder can be removed while they are listed.
local files = { list = function(path) return outside.files.list(path) or {} end }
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
local hear = language_server.serve(outside.tools, helper, outside.root, { files_changed = texts.was_changed, read_unopened = function(name, told)
	local text = texts.read(name)
	return results.later(outside.tools, told, text and results.done(text) or results.failed("cannot read " .. name))
end, send_bytes = function(bytes) link:send(bytes) end, editor_left = function(is_good, why)
	-- The answer to the last question may still be on its way.
	outside.tools.wake(function() outside.ended(is_good, why) end, outside.tools.now_ms())
end })
link = streams.link(outside.stream, { got = hear, ended = function(why) outside.ended(why == "closed", why) end })
return true
