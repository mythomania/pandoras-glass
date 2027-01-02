-- An answer with an exported file, as for an unsaved screenshot, whose own file is stored in a format that few programs read
-- (pdog.external_questions).
local support = ...
local external_questions = require("pdog.external_questions")
local eq = support.eq
local T = {}

local PATH = "/drafts/screenshot.qoi"

local function create_world(how)
	local world = { saved_count = 0 }
	local questions = external_questions.new({
		path_of = function(address) return address end, read_file = function() return "QOI" end, place_text = function(path) return path end, forget = function() end,
		is_answered_with_exported_file = function(path) return path == PATH end, export_file = function(_, window, on_exported) world.exported_window, world.on_exported = window, on_exported end,
		write_out = function() return nil end, changed = function() end, now_unix_seconds = function() return 0 end, now_ms = function() return 0 end, wake = function() end,
	})
	assert(questions.begin(PATH, "screenshot", { shows = false, returns = how.returns, closing = how.closing, is_new = true }, {
		known = function() end, gone = function() end, who = function() return nil end, input = function() return nil end, finish = function(exit_status, result_text) world.exit_status, world.result_text = exit_status, result_text end,
	}))
	world.questions = questions
	world.window = { resource = { address = PATH }, is_unsaved = function() return true end, save = function() world.saved_count = world.saved_count + 1 end,
		show_message = function(message) world.message = message end, close = function() world.is_closed = true end }
	return world
end

function T.accepting_returns_the_exported_file_without_saving()
	for returns, result in pairs({ path = "/cache/screenshot.png\n", content = "PNG" }) do
		local world = create_world({ returns = returns, closing = "ends" })
		world.questions.row(PATH).accept(world.window)
		eq(world.exit_status, nil, "the answer waits for the file") eq(world.questions.row(PATH).can_answer, false) eq(world.exported_window, world.window)
		world.on_exported({ exported_file_path = "/cache/screenshot.png", exported_file_content = "PNG" }, "")
		eq(world.exit_status, 0) eq(world.result_text, result) eq(world.is_closed, true) eq(world.saved_count, 0) eq(world.questions.row(PATH), nil)
	end
end

function T.a_file_that_cannot_be_exported_leaves_the_question_open()
	local world = create_world({ returns = "path", closing = "ends" })
	world.questions.row(PATH).accept(world.window)
	world.on_exported(nil, "the disk is full")
	eq(world.exit_status, nil) eq(world.is_closed, nil) eq(world.message, "Not accepted: the disk is full.") eq(world.questions.row(PATH).can_answer, true)
end

function T.closing_the_window_answers_even_if_nothing_can_be_exported()
	local world, has_gone_on = create_world({ returns = "path", closing = "ends" }), false
	world.questions.closed(world.window, function() has_gone_on = true end)
	eq(has_gone_on, true) eq(world.exported_window, nil, "what is unsaved isn't accepted")
	world.on_exported(nil, "the disk is full")
	assert(world.exit_status ~= nil and world.exit_status ~= 0) eq(world.result_text, "") eq(world.questions.row(PATH), nil)
end

return T
