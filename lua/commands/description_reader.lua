-- Reads the description of a command from a source, whose name decides the format.
--
-- read_descriptions(source_name, text, read_included_page): Returns a list of commands. source_name: "git-log.1" for a manual page,
--   "pijul record.help" for the output of `pijul record --help`, "hg.fish" for fish completions. read_included_page: see commands.roff
local command_description = require("commands.command_description")
local read_fish_completions = require("commands.fish_completions")
local blocks_from_help_text = require("commands.help_text_reader")
local build_command_descriptions = require("commands.command_description_builder")
local blocks_from_roff = require("commands.roff")

local M = {}

function M.read_descriptions(source_name, text, read_included_page)
	--: is(source_name, String)
	--: is(text, String)
	--: is(read_included_page, Function({ String }, { Optional(String) }))
	--: returns(List(command_description.Command))
	source_name = source_name:match("[^/]*$") or source_name
	local command_name = source_name:match("^(.*)%.help$")
	if command_name then
		local command_path = {}
		for word in command_name:gmatch("%S+") do command_path[#command_path + 1] = word end
		return build_command_descriptions(blocks_from_help_text(text), command_path, source_name)
	end
	if source_name:find("%.fish$") then return read_fish_completions(text, source_name) end
	return build_command_descriptions(blocks_from_roff(text, read_included_page), {}, source_name)
end

return M
