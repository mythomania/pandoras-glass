-- Keeps language assistants (writing.language_assistant) up to date with a text that is being edited, and collects their problems and
-- answers. Edits are sent after a pause, one request at a time for each assistant. Nothing waits for an assistant, which can be slow or
-- never answer.
local language_assistants = require("writing.language_assistant")
local piece_tree = require("text.piece_tree")
local results = require("results")

local M = {}

local max, min = math.max, math.min

-- PAUSE_MS: The time between the last edit and sending the edits, unless something is requested earlier.
-- MAX_UNSENT_REGIONS: More edited regions than this are sent as one.
-- MAX_OPENING_ATTEMPTS: After this many consecutive failures, a text isn't opened again until something is requested.
local PAUSE_MS, MAX_UNSENT_REGIONS, MAX_OPENING_ATTEMPTS = 250, 100, 3
-- How long wait_for_current_problems waits.
local MAX_WAITING_MS = 3000
-- At most this many bytes of a problem are marked, and only in its first line.
local MAX_MARKED_BYTES = 400

-- get_current_text(): Returns the current text. on_problems_changed(): Called when the assistants have reported other problems.
--: AssistedTextOptions = { event_loop = results.EventLoop, get_current_text = Function({}, { piece_tree.PieceTree }), on_problems_changed = Function({}, {}) }
--: is_data_type(AssistedTextOptions)
-- An edited region that the assistant doesn't know yet. known_start_byte, known_end_byte: In the text that the assistant has. start_byte,
-- end_byte: In the current text.
--: UnsentRegion = { known_start_byte = Number, known_end_byte = Number, start_byte = Number, end_byte = Number }
-- A problem at its place in the current text. The offsets in problem itself aren't updated after edits.
--: LocatedProblem = { start_byte = Number, end_byte = Number, marked_end_byte = Number, problem = language_assistants.TextProblem, attached_assistant = AttachedAssistant }
-- current_open_text: nil until the text is open. unsent_regions: What changed since then. on_text_current: Called when it is up to date
-- or can't be opened. are_problems_current: The problems are for the current text. is_dormant: The text isn't opened yet, because nothing
-- has needed the assistant. starts_on_demand: It was added that way. error_message: Why it can't check the text.
--: AttachedAssistant = { language_assistant = language_assistants.LanguageAssistant, relative_path = String, folder_path = Optional(String), current_open_text = Optional(language_assistants.OpenText), is_busy = Boolean, pending_operation = Optional(results.Operation), is_closed = Boolean, failed_attempt_count = Number, unsent_regions = List(UnsentRegion), on_text_current = List(Function({}, {})), problem_request = Optional(results.Operation), are_problems_current = Boolean, problem_request_count = Number, is_dormant = Boolean, starts_on_demand = Boolean, error_message = Optional(String) }
--: function AssistantAnswer(T) return { answer_value = T, answered_by = AttachedAssistant } end
--: ProblemsWaiter = { on_problems_current = Function({}, {}) }

local AssistedText = {}
AssistedText.__index = AssistedText

local function ignore_result() end
--: is(ignore_result, results.ResultCallback(results.NoValue))

function M.new(options)
	--: is(options, AssistedTextOptions)
	--: returns(AssistedText)
	local assistants, problems, waiters = {}, {}, {}
	--: is(assistants, List(AttachedAssistant)); is(problems, List(LocatedProblem)); is(waiters, List(ProblemsWaiter))
	-- revision: Incremented after each edit. max_problem_byte_count: No problem is longer than this.
	return setmetatable({ options = options, assistants = assistants, problems = problems, waiters = waiters, revision = 0, max_problem_byte_count = 0, is_closed = false }, AssistedText)
end

-- Returns the regions after another edit, which replaced the bytes from start_byte to before end_byte with inserted_byte_count bytes.
local function add_region(regions, start_byte, end_byte, inserted_byte_count)
	--: is(regions, List(UnsentRegion)); is(start_byte, Number); is(end_byte, Number); is(inserted_byte_count, Number)
	--: returns(List(UnsentRegion))
	local offset_change, previous_offset_change, merged_regions = inserted_byte_count - (end_byte - start_byte), 0, {} --: is(merged_regions, List(UnsentRegion))
	local i = 1
	local region = regions[i]
	while region and region.end_byte < start_byte do
		merged_regions[i], previous_offset_change = region, region.end_byte - region.known_end_byte
		i = i + 1
		region = regions[i]
	end
	-- Regions that the edit touches are merged with it.
	local new_region = { known_start_byte = start_byte - previous_offset_change, known_end_byte = end_byte - previous_offset_change, start_byte = start_byte, end_byte = end_byte } --: is(new_region, UnsentRegion)
	while region and region.start_byte <= end_byte do
		if region.start_byte < new_region.start_byte then new_region.known_start_byte, new_region.start_byte = region.known_start_byte, region.start_byte end
		local region_offset_change = region.end_byte - region.known_end_byte
		if region.end_byte >= end_byte then new_region.known_end_byte, new_region.end_byte = region.known_end_byte, region.end_byte else new_region.known_end_byte = end_byte - region_offset_change end
		i = i + 1
		region = regions[i]
	end
	new_region.end_byte = new_region.end_byte + offset_change
	merged_regions[#merged_regions + 1] = new_region
	while region do
		merged_regions[#merged_regions + 1] = { known_start_byte = region.known_start_byte, known_end_byte = region.known_end_byte, start_byte = region.start_byte + offset_change, end_byte = region.end_byte + offset_change }
		i = i + 1
		region = regions[i]
	end
	local first, last = merged_regions[1], merged_regions[#merged_regions]
	if #merged_regions > MAX_UNSENT_REGIONS and first and last then return { { known_start_byte = first.known_start_byte, known_end_byte = last.known_end_byte, start_byte = first.start_byte, end_byte = last.end_byte } } end
	return merged_regions
end

local synchronize

-- Calls the waiting callbacks if every assistant has reported the problems of the current text or can't check it.
local function notify_waiters(self)
	--: is(self, AssistedText)
	--: returns()
	for _, assistant in ipairs(self.assistants) do if not assistant.are_problems_current then return end end
	local waiters = self.waiters
	self.waiters = {}
	for _, waiter in ipairs(waiters) do waiter.on_problems_current() end
end

local function replace_problems(self, assistant, new_problems)
	--: is(self, AssistedText); is(assistant, AttachedAssistant); is(new_problems, List(language_assistants.TextProblem))
	--: returns()
	local content, all_problems, seen = self.options.get_current_text(), {}, {} --: is(all_problems, List(LocatedProblem)); is(seen, Set(String))
	for _, problem in ipairs(self.problems) do if problem.attached_assistant ~= assistant then all_problems[#all_problems + 1] = problem end end
	for _, problem in ipairs(new_problems) do
		local start_byte = max(0, min(problem.start_byte, content.byte_count))
		local end_byte = max(start_byte, min(problem.end_byte, content.byte_count))
		local marked_text = piece_tree.get_text_range(content, start_byte, min(end_byte, start_byte + MAX_MARKED_BYTES))
		local line_end = marked_text:find("[\r\n]")
		local marked_end_byte = start_byte + (line_end and line_end > 1 and line_end - 1 or #marked_text)
		-- Don't end within a character.
		while marked_end_byte < end_byte and marked_end_byte > start_byte and piece_tree.get_text_range(content, marked_end_byte, marked_end_byte + 1):find("^[\128-\191]") do marked_end_byte = marked_end_byte - 1 end
		all_problems[#all_problems + 1] = { start_byte = start_byte, end_byte = end_byte, marked_end_byte = marked_end_byte, problem = problem, attached_assistant = assistant }
	end
	table.sort(all_problems, function(a, b)
		if a.start_byte ~= b.start_byte then return a.start_byte < b.start_byte end
		if a.end_byte ~= b.end_byte then return a.end_byte < b.end_byte end
		return a.problem.message < b.problem.message
	end)
	local unique_problems, max_byte_count = {}, 0 --: is(unique_problems, List(LocatedProblem))
	for _, problem in ipairs(all_problems) do
		local id = problem.start_byte .. " " .. problem.end_byte .. " " .. problem.problem.message
		if not seen[id] then
			seen[id], unique_problems[#unique_problems + 1] = true, problem
			max_byte_count = max(max_byte_count, problem.end_byte - problem.start_byte)
		end
	end
	local has_changed = #unique_problems ~= #self.problems
	for i, old_problem in ipairs(self.problems) do
		local new_problem = unique_problems[i]
		has_changed = has_changed or not new_problem or new_problem.start_byte ~= old_problem.start_byte or new_problem.marked_end_byte ~= old_problem.marked_end_byte or new_problem.problem.message ~= old_problem.problem.message or new_problem.problem.diagnostic_severity ~= old_problem.problem.diagnostic_severity
	end
	self.problems, self.max_problem_byte_count = unique_problems, max_byte_count
	if has_changed then self.options.on_problems_changed() end
end

-- For an assistant that has lost the text.
local function reopen(self, assistant, open_text)
	--: is(self, AssistedText); is(assistant, AttachedAssistant); is(open_text, language_assistants.OpenText)
	--: returns()
	-- An edit that is being sent fails, too, and the text is opened again after that.
	if assistant.current_open_text ~= open_text or assistant.is_busy then return end
	assistant.current_open_text, assistant.unsent_regions, assistant.are_problems_current = nil, {}, false
	synchronize(self, assistant)
end

local function list_problems(self, assistant, open_text)
	--: is(self, AssistedText); is(assistant, AttachedAssistant); is(open_text, language_assistants.OpenText)
	--: returns()
	local revision = self.revision
	assistant.problem_request_count = assistant.problem_request_count + 1
	local request_count = assistant.problem_request_count
	assistant.problem_request = open_text.list_problems(function(result)
		if assistant.is_closed or self.revision ~= revision or assistant.problem_request_count ~= request_count then return end
		assistant.problem_request = nil
		if result.discriminator == "not now" then
			local retry_after_ms = result.retry_after_ms
			if not retry_after_ms then return reopen(self, assistant, open_text) end
			self.options.event_loop.schedule(function() if self.revision == revision and assistant.problem_request_count == request_count and assistant.current_open_text == open_text then list_problems(self, assistant, open_text) end end, self.options.event_loop.now_ms() + retry_after_ms)
			return
		end
		assistant.are_problems_current, assistant.error_message = true, result.discriminator ~= "done" and results.error_message_from_result(result) or nil
		replace_problems(self, assistant, result.discriminator == "done" and result.value or {})
		notify_waiters(self)
	end)
end

-- Sends the assistant the next thing that it needs: the text, the edits, or the request for the problems.
function synchronize(self, assistant)
	--: is(self, AssistedText); is(assistant, AttachedAssistant)
	--: returns()
	if assistant.is_busy or assistant.is_closed or assistant.is_dormant then return end
	local content, open_text = self.options.get_current_text(), assistant.current_open_text
	local function handle_opened(result)
		--: is(result, results.Result(language_assistants.OpenText))
		assistant.is_busy, assistant.pending_operation = false, nil
		if result.discriminator == "done" then
			if assistant.is_closed then
				result.value.close(ignore_result)
				return
			end
			assistant.current_open_text, assistant.failed_attempt_count, assistant.error_message = result.value, 0, nil
		elseif assistant.is_closed then
			if open_text then open_text.close(ignore_result) end
			return
		else
			-- Open the text again, since it isn't known which version the assistant has.
			assistant.current_open_text, assistant.unsent_regions, assistant.failed_attempt_count = nil, {}, assistant.failed_attempt_count + 1
			if assistant.failed_attempt_count >= MAX_OPENING_ATTEMPTS then
				local callbacks = assistant.on_text_current
				assistant.on_text_current, assistant.are_problems_current, assistant.error_message = {}, true, results.error_message_from_result(result)
				for _, callback in ipairs(callbacks) do callback() end
				replace_problems(self, assistant, {})
				return notify_waiters(self)
			end
		end
		synchronize(self, assistant)
	end
	--: is(handle_opened, results.ResultCallback(language_assistants.OpenText))
	if not open_text then
		if assistant.failed_attempt_count >= MAX_OPENING_ATTEMPTS then return end
		assistant.is_busy, assistant.unsent_regions = true, {}
		assistant.pending_operation = assistant.language_assistant.open({ relative_path = assistant.relative_path, content = piece_tree.get_text(content) }, handle_opened)
		return
	end
	local regions = assistant.unsent_regions
	if #regions > 0 then
		assistant.unsent_regions, assistant.is_busy = {}, true
		local apply_text_edits = open_text.apply_text_edits
		if apply_text_edits then
			local text_edits = {} --: is(text_edits, List(language_assistants.TextEdit))
			for i, region in ipairs(regions) do text_edits[i] = { start_byte = region.known_start_byte, end_byte = region.known_end_byte, new_text = piece_tree.get_text_range(content, region.start_byte, region.end_byte) } end
			assistant.pending_operation = apply_text_edits(text_edits, handle_opened)
		else assistant.pending_operation = open_text.replace_content(piece_tree.get_text(content), handle_opened) end
		return
	end
	local callbacks = assistant.on_text_current
	assistant.on_text_current = {}
	for _, callback in ipairs(callbacks) do callback() end
	if not assistant.are_problems_current and not assistant.problem_request then list_problems(self, assistant, open_text) end
end

local function close_assistant(assistant)
	--: is(assistant, AttachedAssistant)
	--: returns()
	assistant.is_closed = true
	local open_text, opening, problem_request = assistant.current_open_text, assistant.pending_operation, assistant.problem_request
	if problem_request then problem_request.cancel() end
	if not assistant.is_busy then
		if open_text then open_text.close(ignore_result) end
	elseif opening then opening.cancel() end
end

-- relative_path: The path of the file, relative to the folder of the assistant. folder_path: That folder, or nil if the assistant only
-- knows this text. starts_on_demand: Don't open the text until it's edited, something is requested or start_dormant_assistants is called.
-- Returns a function that removes the assistant. Doesn't close the assistant itself.
function AssistedText:add_assistant(language_assistant, relative_path, folder_path, starts_on_demand)
	--: is(language_assistant, language_assistants.LanguageAssistant); is(relative_path, String); is(folder_path, Optional(String)); is(starts_on_demand, Optional(Boolean))
	--: returns(Function({}, {}))
	local can_wait = starts_on_demand == true
	local assistant = { language_assistant = language_assistant, relative_path = relative_path, folder_path = folder_path, current_open_text = nil, is_busy = false, pending_operation = nil, is_closed = false, failed_attempt_count = 0, unsent_regions = {}, on_text_current = {}, problem_request = nil, are_problems_current = can_wait, problem_request_count = 0, is_dormant = can_wait, starts_on_demand = can_wait, error_message = nil } --: is(assistant, AttachedAssistant)
	self.assistants[#self.assistants + 1] = assistant
	synchronize(self, assistant)
	return function()
		if assistant.is_closed then return end
		local other_assistants = {} --: is(other_assistants, List(AttachedAssistant))
		for _, other_assistant in ipairs(self.assistants) do if other_assistant ~= assistant then other_assistants[#other_assistants + 1] = other_assistant end end
		self.assistants = other_assistants
		close_assistant(assistant)
		replace_problems(self, assistant, {})
		notify_waiters(self)
	end
end

-- retries: Also try again if opening the text has failed too often.
local function start_dormant_assistant(assistant, retries)
	--: is(assistant, AttachedAssistant); is(retries, Boolean)
	--: returns()
	if assistant.is_dormant then assistant.is_dormant, assistant.are_problems_current = false, false end
	if retries and assistant.failed_attempt_count >= MAX_OPENING_ATTEMPTS then assistant.failed_attempt_count, assistant.are_problems_current = MAX_OPENING_ATTEMPTS - 1, false end
end

-- Opens the text in the assistants that were added with starts_on_demand. Call this when the text is about to be edited.
function AssistedText:start_dormant_assistants()
	--: returns()
	for _, assistant in ipairs(self.assistants) do
		if assistant.is_dormant then
			start_dormant_assistant(assistant, false)
			synchronize(self, assistant)
		end
	end
end

-- Reports that the bytes from start_byte to before end_byte were replaced with inserted_text.
function AssistedText:on_text_replaced(start_byte, end_byte, inserted_text)
	--: is(start_byte, Number); is(end_byte, Number); is(inserted_text, String)
	--: returns()
	self.revision, self.waiters = self.revision + 1, {}
	local revision, offset_change, inserted_byte_count = self.revision, #inserted_text - (end_byte - start_byte), #inserted_text
	for _, assistant in ipairs(self.assistants) do
		start_dormant_assistant(assistant, false)
		assistant.unsent_regions, assistant.on_text_current, assistant.are_problems_current = add_region(assistant.unsent_regions, start_byte, end_byte, inserted_byte_count), {}, assistant.failed_attempt_count >= MAX_OPENING_ATTEMPTS
		local problem_request = assistant.problem_request
		assistant.problem_request = nil
		if problem_request then problem_request.cancel() end
	end
	-- Text that is inserted directly after a problem extends it, unless it starts with a space or punctuation.
	local extends_problems, moved_problems = inserted_text ~= "" and not inserted_text:find("^[%s%p]"), {} --: is(moved_problems, List(LocatedProblem))
	local function move_offset(offset, is_end)
		--: is(offset, Number); is(is_end, Boolean)
		--: returns(Number)
		if offset < start_byte then return offset end
		if is_end and offset == start_byte then return (start_byte < end_byte or not extends_problems) and offset or offset + inserted_byte_count end
		if offset >= end_byte then return offset + offset_change end
		return is_end and start_byte or start_byte + inserted_byte_count
	end
	for _, problem in ipairs(self.problems) do
		local new_start_byte, new_end_byte, new_marked_end_byte = move_offset(problem.start_byte, false), move_offset(problem.end_byte, true), move_offset(problem.marked_end_byte, true)
		if new_start_byte < new_end_byte or problem.start_byte == problem.end_byte then
			problem.start_byte, problem.end_byte, problem.marked_end_byte = new_start_byte, max(new_start_byte, new_end_byte), max(new_start_byte, new_marked_end_byte)
			moved_problems[#moved_problems + 1] = problem
		end
	end
	self.problems, self.max_problem_byte_count = moved_problems, self.max_problem_byte_count + max(0, offset_change)
	self.options.event_loop.schedule(function()
		if self.is_closed or self.revision ~= revision then return end
		for _, assistant in ipairs(self.assistants) do synchronize(self, assistant) end
	end, self.options.event_loop.now_ms() + PAUSE_MS)
end

-- Requests the problems of the same text again, for example after a schema was downloaded. language_assistant: Only from this one; nil:
-- from all.
function AssistedText:refresh_problems(language_assistant)
	--: is(language_assistant, Optional(language_assistants.LanguageAssistant))
	--: returns()
	for _, assistant in ipairs(self.assistants) do
		if language_assistant and assistant.language_assistant ~= language_assistant or assistant.is_dormant or assistant.failed_attempt_count >= MAX_OPENING_ATTEMPTS then continue end
		local problem_request = assistant.problem_request
		assistant.are_problems_current, assistant.problem_request = false, nil
		if problem_request then problem_request.cancel() end
		-- If there are unsent edits, the problems are requested after those.
		if #assistant.unsent_regions == 0 then synchronize(self, assistant) end
	end
end

-- Returns the problems that overlap or touch this range.
function AssistedText:get_problems_between(start_byte, end_byte)
	--: is(start_byte, Number); is(end_byte, Number)
	--: returns(List(LocatedProblem))
	local problems, found_problems, low, high = self.problems, {}, 1, #self.problems + 1 --: is(found_problems, List(LocatedProblem))
	local min_start_byte = start_byte - self.max_problem_byte_count
	while low < high do
		local middle = math.floor((low + high) / 2)
		local problem = problems[middle]
		if problem and problem.start_byte < min_start_byte then low = middle + 1 else high = middle end
	end
	local problem = problems[low]
	while problem and problem.start_byte <= end_byte do
		if problem.end_byte >= start_byte then found_problems[#found_problems + 1] = problem end
		low = low + 1
		problem = problems[low]
	end
	return found_problems
end

function AssistedText:get_problems_at(byte_offset)
	--: is(byte_offset, Number)
	--: returns(List(LocatedProblem))
	return self:get_problems_between(byte_offset, byte_offset)
end

-- Calls request(open_text, callback) for each assistant once it has the current text. request returns nil if the assistant doesn't support
-- the request. callback(answers, error_messages): Called once, with the answers in the order of the assistants. Not called after an edit or
-- after the returned function was called, which cancels the requests.
-- is_passing: The user didn't ask for this, for example when the pointer rests on a word. Doesn't start assistants for it.
function AssistedText:request_answers(request, callback, is_passing)
	--: is(request, Function({ language_assistants.OpenText, results.ResultCallback(T) }, { Optional(results.Operation) })); is(callback, Function({ List(AssistantAnswer(T)), List(String) }, {})); is(is_passing, Optional(Boolean))
	--: returns(Function({}, {}))
	local revision, is_over, pending_count, operations = self.revision, false, #self.assistants, {} --: is(operations, List(results.Operation))
	local answers, error_messages = {}, {} --: is(answers, Map(Number, AssistantAnswer(T))); is(error_messages, Map(Number, String))
	local assistant_count = pending_count
	local function is_outdated() return is_over or self.revision ~= revision end
	local function finish_one()
		pending_count = pending_count - 1
		if pending_count > 0 or is_outdated() then return end
		is_over = true
		local ordered_answers, ordered_error_messages = {}, {} --: is(ordered_answers, List(AssistantAnswer(T))); is(ordered_error_messages, List(String))
		for i = 1, assistant_count do
			ordered_answers[#ordered_answers + 1], ordered_error_messages[#ordered_error_messages + 1] = answers[i], error_messages[i]
		end
		callback(ordered_answers, ordered_error_messages)
	end
	for i, assistant in ipairs(self.assistants) do
		if not is_passing then start_dormant_assistant(assistant, true) end
		if assistant.is_dormant or assistant.failed_attempt_count >= MAX_OPENING_ATTEMPTS then
			finish_one()
			continue
		end
		assistant.on_text_current[#assistant.on_text_current + 1] = function()
			local open_text = assistant.current_open_text
			if is_outdated() then return end
			if not open_text then
				error_messages[i] = assistant.error_message
				return finish_one()
			end
			local operation = request(open_text, function(result)
				if result.discriminator == "done" then answers[i] = { answer_value = result.value, answered_by = assistant } else
					error_messages[i] = results.error_message_from_result(result)
					if result.discriminator == "not now" and not result.retry_after_ms then reopen(self, assistant, open_text) else end
				end
				finish_one()
			end)
			if operation then operations[#operations + 1] = operation else finish_one() end
		end
		synchronize(self, assistant)
	end
	return function()
		if is_over then return end
		is_over = true
		for _, operation in ipairs(operations) do operation.cancel() end
	end
end

-- Calls callback(true) when the problems are for the current text, so that their fixes can be applied, or callback(false) after
-- MAX_WAITING_MS. Not called after an edit or after the returned function was called.
function AssistedText:wait_for_current_problems(callback)
	--: is(callback, Function({ Boolean }, {}))
	--: returns(Function({}, {}))
	local is_over, revision = false, self.revision
	local function finish(are_problems_current)
		--: is(are_problems_current, Boolean)
		--: returns()
		if is_over then return end
		is_over = true
		callback(are_problems_current)
	end
	local waiter = { on_problems_current = function() finish(true) end } --: is(waiter, ProblemsWaiter)
	self.waiters[#self.waiters + 1] = waiter
	self.options.event_loop.schedule(function() if self.revision == revision then finish(false) end end, self.options.event_loop.now_ms() + MAX_WAITING_MS)
	for _, assistant in ipairs(self.assistants) do
		start_dormant_assistant(assistant, true)
		synchronize(self, assistant)
	end
	notify_waiters(self)
	return function() is_over = true end
end

function AssistedText:has_assistants()
	--: returns(Boolean)
	return #self.assistants > 0
end

-- Returns whether is_supported(open_text) is true for an assistant. Also returns true if an assistant that starts on demand hasn't opened
-- the text, since it isn't known yet what it supports.
function AssistedText:can_any_assistant(is_supported)
	--: is(is_supported, Function({ language_assistants.OpenText }, { Boolean }))
	--: returns(Boolean)
	for _, assistant in ipairs(self.assistants) do
		local open_text = assistant.current_open_text
		if open_text and is_supported(open_text) or not open_text and assistant.starts_on_demand then return true end
	end
	return false
end

-- Returns why assistants can't check the text.
function AssistedText:list_error_messages()
	--: returns(List(String))
	local error_messages = {} --: is(error_messages, List(String))
	for _, assistant in ipairs(self.assistants) do error_messages[#error_messages + 1] = assistant.error_message end
	return error_messages
end

-- Closes the texts, but not the assistants.
function AssistedText:close()
	--: returns()
	self.is_closed, self.revision, self.waiters = true, self.revision + 1, {}
	for _, assistant in ipairs(self.assistants) do
		close_assistant(assistant)
	end
	self.assistants, self.problems = {}, {}
end

M.Helped = AssistedText

return M
