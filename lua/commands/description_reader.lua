-- Knows by its name which reader a source needs.
--
--   sources.read(name, text, include) -> List(commands.command_description's Command). name: "git-log.1", "pijul.help" (what
--     `pijul --help` printed; "pijul record.help" is that of `pijul record`) or "hg.fish". include: as in commands.roff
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
