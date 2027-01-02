-- A prompt for a text, with a line below the field that says what the text means, or why it was refused. It doesn't know what the text is.
--
-- The host holds the one open prompt, and the text in it. Every window has a view of its own, which shows that prompt: the window that it
-- was opened from shows it until another one has taken over, and other windows show it if they show prompts of others. So what is typed
-- before that other window is open isn't lost.
--: local fields = require("ui.text_field")
--: local presentations = require("pdog.presentation")
local texts = require("unicode.text_operations")

local M = {}

-- prompt_opening_view: of the window that asks. prompt_opening_context: what describe_prompt_text and on_prompt_text_accepted are given there; other views have their own.
-- describe_prompt_text(text, context, on_described(line)). on_prompt_text_accepted(text, context): the prompt stays open. on_prompt_canceled(): it is closed.
--: StatusLinePromptRequest = {
--:   prompt_label = String, prompt_initial_text = String, prompt_initial_selection_byte_count = Number, prompt_initial_error_line = Optional(String),
--:   prompt_opening_view = StatusLinePromptView, prompt_opening_context = String,
--:   describe_prompt_text = Function({ String, String, Function({ String }, {}) }, {}),
--:   on_prompt_text_accepted = Function({ String, String }, {}),
--:   on_prompt_canceled = Function({}, {}),
--: }
--: is_data_type(StatusLinePromptRequest)
-- change_prompt_text(text): it was typed into a field of one of the views. show_prompt_error(line): shown while the text stays as it is; also asks for the keyboard. hide_prompt_in_opening_view(): another view shows it now. close_prompt(): without telling anyone.
--: StatusLinePrompt = { prompt_request = StatusLinePromptRequest, prompt_text = String, prompt_error_line = Optional(String), refused_prompt_text = String, prompt_focus_request_count = Number, is_prompt_hidden_in_opening_view = Boolean,
--:   change_prompt_text = Function({ String }, {}), show_prompt_error = Function({ String }, {}), request_prompt_focus = Function({}, {}), hide_prompt_in_opening_view = Function({}, {}), cancel_prompt = Function({}, {}), close_prompt = Function({}, {}), is_prompt_open = Function({}, { Boolean }) }
--: StatusLinePromptHost = { open_text_prompt = Function({ StatusLinePromptRequest }, { StatusLinePrompt }), find_open_text_prompt = Function({}, { Optional(StatusLinePrompt) }) }
--: is_data_type(StatusLinePromptHost)
-- build_prompt_control(shown_context): the control, or nil if this view shows no prompt. shown_context: nil: this window shows only a prompt that was opened from it.
--: StatusLinePromptView = { build_prompt_control = Function({ Optional(String) }, { Optional(presentations.Control) }) }
-- get_prompt_text_field(options): the field of this view, made with the options if there is none. discard_prompt_text_field(). on_view_outdated(): it has to be built again.
--: StatusLinePromptViewDependencies = { prompt_host = StatusLinePromptHost, get_prompt_text_field = Function({ fields.TextFieldOptions }, { fields.Field }), discard_prompt_text_field = Function({}, {}), prompt_clock_ms = Function({}, { Number }), on_view_outdated = Function({}, {}) }
--: is_data_type(StatusLinePromptViewDependencies)

-- on_prompt_changed(): called when a prompt is opened or closed, or what it shows changes.
function M.create_status_line_prompt_host(on_prompt_changed)
	--: is(on_prompt_changed, Function({}, {}))
	--: returns(StatusLinePromptHost)
	local open_prompt = nil --: is(open_prompt, Optional(StatusLinePrompt))
	local function open(request)
		--: is(request, StatusLinePromptRequest)
		--: returns(StatusLinePrompt)
		local previous = open_prompt
		if previous then previous.cancel_prompt() end
		local prompt = nil --: is(prompt, Optional(StatusLinePrompt))
		local function is_open()
			--: returns(Boolean)
			return prompt ~= nil and open_prompt == prompt
		end
		local function close()
			--: returns()
			if not is_open() then return end
			open_prompt = nil
			on_prompt_changed()
		end
		local function request_focus()
			--: returns()
			if not prompt then return end
			prompt.prompt_focus_request_count = prompt.prompt_focus_request_count + 1
			on_prompt_changed()
		end
		local new_prompt = { prompt_request = request, prompt_text = request.prompt_initial_text, prompt_error_line = request.prompt_initial_error_line, refused_prompt_text = request.prompt_initial_text, prompt_focus_request_count = 0, is_prompt_hidden_in_opening_view = false,
			is_prompt_open = is_open, close_prompt = close, request_prompt_focus = request_focus,
			cancel_prompt = function()
				if not is_open() then return end
				close()
				request.on_prompt_canceled()
			end,
			change_prompt_text = function(text)
				if not prompt or prompt.prompt_text == text then return end
				prompt.prompt_text = text
				on_prompt_changed()
			end,
			show_prompt_error = function(line)
				if not prompt then return end
				prompt.prompt_error_line, prompt.refused_prompt_text = line, prompt.prompt_text
				request_focus()
			end,
			hide_prompt_in_opening_view = function()
				if not prompt then return end
				prompt.is_prompt_hidden_in_opening_view = true
				on_prompt_changed()
			end } --: is(new_prompt, StatusLinePrompt)
		prompt, open_prompt = new_prompt, new_prompt
		on_prompt_changed()
		return new_prompt
	end
	return { open_text_prompt = open, find_open_text_prompt = function() return open_prompt end }
end

function M.create_status_line_prompt_view(dependencies)
	--: is(dependencies, StatusLinePromptViewDependencies)
	--: returns(StatusLinePromptView)
	local host = dependencies.prompt_host
	local field, field_prompt, seen_focus_request_count, view = nil, nil, 0, nil --: is(view, Optional(StatusLinePromptView))
	--: is(field, Optional(fields.Field)); is(field_prompt, Optional(StatusLinePrompt))
	local described_for, description_line = "", ""
	local function build_prompt_control(shown_context)
		--: is(shown_context, Optional(String))
		--: returns(Optional(presentations.Control))
		local prompt = host.find_open_text_prompt()
		if not prompt then
			field, field_prompt = nil, nil
			return nil
		end
		local request = prompt.prompt_request
		local context = shown_context
		if request.prompt_opening_view == view and not prompt.is_prompt_hidden_in_opening_view then context = context or request.prompt_opening_context end
		if not context then return nil end
		local shown_context_now = context --: is(shown_context_now, String)
		local shown_field = field
		if not shown_field or field_prompt ~= prompt or shown_field:get_text() ~= prompt.prompt_text then
			dependencies.discard_prompt_text_field()
			local new_field = dependencies.get_prompt_text_field({ text = prompt.prompt_text, now_ms = dependencies.prompt_clock_ms, on_text_changed = function(read_text)
				--: is(read_text, Function({}, { String }))
				prompt.change_prompt_text(read_text())
			end })
			if prompt.prompt_text == request.prompt_initial_text then new_field:select(0, request.prompt_initial_selection_byte_count)
			else new_field:select(texts.utf8_byte_count(prompt.prompt_text), texts.utf8_byte_count(prompt.prompt_text)) end
			new_field:request_focus()
			shown_field, field, field_prompt, seen_focus_request_count, described_for = new_field, new_field, prompt, prompt.prompt_focus_request_count, ""
		elseif seen_focus_request_count ~= prompt.prompt_focus_request_count then
			seen_focus_request_count = prompt.prompt_focus_request_count
			shown_field:request_focus()
		end
		local describing = prompt.prompt_text .. "\0" .. shown_context_now
		if described_for ~= describing then
			described_for, description_line = describing, ""
			local is_described_immediately = true
			request.describe_prompt_text(prompt.prompt_text, shown_context_now, function(line)
				if described_for ~= describing then return end
				description_line = line
				if not is_described_immediately then dependencies.on_view_outdated() end
			end)
			is_described_immediately = false
		end
		local lines = {} --: is(lines, List(String))
		local error_line = prompt.prompt_error_line
		if error_line and prompt.refused_prompt_text == prompt.prompt_text then lines[1] = error_line end
		if description_line ~= "" and description_line ~= error_line then lines[#lines + 1] = description_line end
		return { id = "typed", label = request.prompt_label, lines = lines, is_kept = true, is_wide = false, field = shown_field, on_editing_finished = function(text)
			--: is(text, Optional(String))
			if not prompt.is_prompt_open() then return end
			if not text then return prompt.cancel_prompt() end
			prompt.change_prompt_text(text)
			request.on_prompt_text_accepted(text, shown_context_now)
		end }
	end
	local new_view = { build_prompt_control = build_prompt_control } --: is(new_view, StatusLinePromptView)
	view = new_view
	return new_view
end

return M
