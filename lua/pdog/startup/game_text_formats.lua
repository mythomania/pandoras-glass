-- The formats of files with the texts of games.
local game_texts = require("game_engine_files.game_texts")
local indexed_json = require("game_engine_files.indexed_json")
local memories = require("bind.memory")
local renpy_script_texts = require("game_engine_files.renpy_script_texts")
local results = require("results")
local rpg_maker_texts = require("game_engine_files.rpg_maker_texts")

local M = {}

--: GameTextFormatSources = { text_format_event_loop = results.EventLoop, run_computation_in_slices = results.RunInSlices, text_format_memory = memories.Memory }
--: is_data_type(GameTextFormatSources)
--: extends(GameTextFormatSources, results.SlicedComputationDependency)

function M.create_game_text_formats(sources)
	--: is(sources, GameTextFormatSources)
	--: returns(List(game_texts.GameTextFormat))
	local event_loop, memory = sources.text_format_event_loop, sources.text_format_memory
	return {
		rpg_maker_texts.create_rpg_maker_text_format({ game_file_event_loop = event_loop, run_computation_in_slices = sources.run_computation_in_slices, parse_indexed_json = indexed_json.create_indexed_json_parser(memory) }),
		renpy_script_texts.create_renpy_script_text_format({ game_file_event_loop = event_loop, run_computation_in_slices = sources.run_computation_in_slices }),
	}
end

return M
