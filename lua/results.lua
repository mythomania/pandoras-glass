-- Results of asynchronous operations. A function that takes a ResultCallback returns at once and calls it exactly once, later, from the event loop.
-- docs/interfaces.md, "Results", has the rules for interfaces.
--
--   Result.discriminator:
--     "done": it happened; value is the result
--     "failed": it didn't happen, and retrying won't help. Interfaces say where it can have happened partly
--     "not now": it didn't happen, but can work later. again_in_ms: when to retry, or nil if unknown
--     "unclear": it's unknown whether it happened, so a retry could do it twice
--     "stopped": it didn't happen, because the caller stopped it in time
--   error_message: a reason for the user
--   Operation: cancel() requests an end. The ResultCallback is still called, usually with "stopped", but any result is possible. follow_progress(hear): reports progress from then on; nil if
--     none is known. total: nil if unknown
--   DataLoss: something that a successful operation couldn't keep or read. content: user-written text that identifies it; it must not be repeated in lost_item_description or reason, so that logs can omit it.
--     since_unix_seconds: only changes since then can be missing
--   ListPage: one part of a long list, in the order of the list. list_more: fetches the next part; nil in the last one. losses: items that exist or may exist but can't be read
--   Follower: started(gap) when listening begins, and again after each interruption; on_event(value) for each event; interrupted(why) when nothing can be received for now. It
--     resumes by itself. can_have_missed_events: events may have been missed since the interruption
--   Login: the answer to "needs login"
--
--   Marks for annotations. The type checker treats each as its argument; lua/watching_from_annotations and lua/web/carried_from_annotations read them.
--     Content(String): written or made by a user. Watchers only get it on request. Names aren't content
--     Password(String): never given to watchers and never cached
--     Key(String): identifies an item among its siblings; stable and unique there
--     Unwatched(T): not reported to watchers, because it's too frequent or too private
--     ReadOnly(F): changes nothing observable. Implies Idempotent, excludes Destructive
--     ImmutableResult(F): ReadOnly, and the answer depends only on the arguments and the object, so it can be cached forever
--     Idempotent(F): repeating it has the same effect as doing it once, also if the repetition fails
--     Destructive(F): destroys something that the interface can't restore
--     Unmarked functions count as neither read-only nor idempotent
--
--   results.deliver_later(tools, told, result) -> an Operation that delivers the result after this call has returned
--   results.error_message_from_result(trouble) -> the reason, for any result but "done"
--   results.create_operation_sequence() -> several operations as one Operation. set_current_operation(running) sets the current one
--   results.steps_with_progress() -> the same, with report_progress(Progress)
--   results.steady(follower) -> a Follower that drops repeated started and interrupted events, and values that come while interrupted
--   results.list_all(list, told) -> all parts of a list as one, ignoring losses. list_all_with_losses(list, told): with all losses
local M = {}

--: function Success(T) return { discriminator = "done", value = T } end
--: Failed = { discriminator = "failed", error_message = String }
--: Unavailable = { discriminator = "not now", error_message = String, again_in_ms = Optional(Number) }
--: UnknownOutcome = { discriminator = "unclear", error_message = String }
--: Canceled = { discriminator = "stopped" }
--: ErrorResult = OneOf(Failed, Unavailable, UnknownOutcome, Canceled)
--: function Result(T) return OneOf(Success(T), Failed, Unavailable, UnknownOutcome, Canceled) end
--: function ResultCallback(T) return Function({ Result(T) }, {}) end
--: Progress = { completed_count = Number, total = Optional(Number), unit = OneOf("bytes", "files", "pages", "versions", "pictures", "rows", "seconds") }
--: Operation = { cancel = Function({}, {}), follow_progress = Optional(Function({ Function({ Progress }, {}) }, {})) }
--: DataLoss = { lost_item_description = String, content = Optional(Content(String)), reason = String, since_unix_seconds = Optional(Number) }
--: function WithDataLosses(T) return { value = T, losses = List(DataLoss) } end
--: function Content(T) return T end
--: function Password(T) return T end
--: function ReadOnly(F) return F end
--: function ImmutableResult(F) return F end
--: function Idempotent(F) return F end
--: function Destructive(F) return F end
--: function Key(T) return T end
--: function Unwatched(T) return T end
--: Login = { user_name = String, password = Password(String) }
--: function ListPage(T) return { items = List(T), losses = List(DataLoss), list_more = Optional(Function({ ResultCallback(ListPage(T)) }, { Operation })) } end
--: function Writing(T) return { write = Function({ Content(String), ResultCallback(NoValue) }, { Operation }), finish = Function({ ResultCallback(T) }, { Operation }), cancel = Function({ ResultCallback(NoValue) }, { Operation }) } end
--: Gap = { can_have_missed_events = Boolean }
--: function Follower(T) return { on_event = Function({ T }, {}), interrupted = Function({ String }, {}), started = Function({ Gap }, {}) } end
-- The value of operations that return none.
--: NoValue = {}
--: EventLoop = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}) }
--: OperationSequence = { set_current_operation = Function({ Operation }, {}), operation = Operation, is_stopped = Function({}, { Boolean }) }
--: OperationSequenceWithProgress = { set_current_operation = Function({ Operation }, {}), operation = Operation, is_stopped = Function({}, { Boolean }), report_progress = Function({ Progress }, {}) }
--: extends(OperationSequenceWithProgress, OperationSequence)

M.success_without_value = { discriminator = "done", value = {} } --: is(M.success_without_value, Success(NoValue))

function M.success(value)
	--: is(value, T)
	--: returns(Success(T))
	return { discriminator = "done", value = value }
end
function M.list_page_result(items, list_more, losses)
	--: is(losses, Optional(List(DataLoss)))
	--: is(items, List(T)); is(list_more, Optional(Function({ ResultCallback(ListPage(T)) }, { Operation })))
	--: returns(Success(ListPage(T)))
	local part = { items = items, losses = losses or {}, list_more = list_more } --: is(part, ListPage(T))
	return { discriminator = "done", value = part }
end
function M.with_losses(value, losses)
	--: is(losses, List(DataLoss))
	--: is(value, T)
	--: returns(Success(WithDataLosses(T)))
	local both = { value = value, losses = losses } --: is(both, WithDataLosses(T))
	return { discriminator = "done", value = both }
end
function M.failed(why)
	--: is(why, String)
	--: returns(Failed)
	return { discriminator = "failed", error_message = why }
end

function M.error_message_from_result(trouble)
	--: is(trouble, ErrorResult)
	--: returns(String)
	if trouble.discriminator == "stopped" then return "it was stopped" end
	return trouble.error_message
end

function M.deliver_later(tools, told, result)
	--: is(tools, EventLoop)
	--: is(told, ResultCallback(T)); is(result, Result(T))
	--: returns(Operation)
	local is_over = false
	local function tell()
		if is_over then return end
		is_over = true
		told(result)
	end
	tools.schedule(tell, tools.now_ms())
	return { cancel = tell }
end

function M.create_operation_sequence()
	--: returns(OperationSequence)
	local current, is_stopped = nil, false
	--: is(current, Optional(Operation))
	return { set_current_operation = function(running)
		current = running
		if is_stopped then running.cancel() end
	end, is_stopped = function() return is_stopped end, operation = { cancel = function()
		is_stopped = true
		local own = current
		if own then own.cancel() end
	end } }
end

function M.steps_with_progress()
	--: returns(OperationSequenceWithProgress)
	local steps, hearing = M.create_operation_sequence(), {}
	--: is(hearing, List(Function({ Progress }, {})))
	return { set_current_operation = steps.set_current_operation, is_stopped = steps.is_stopped, operation = { cancel = steps.operation.cancel, follow_progress = function(hear) hearing[#hearing + 1] = hear end },
		report_progress = function(progress) for _, hear in ipairs(hearing) do hear(progress) end end }
end

function M.list_all_with_losses(list, told)
	--: is(list, Function({ ResultCallback(ListPage(T)) }, { Operation })); is(told, ResultCallback(WithDataLosses(List(T))))
	--: returns(Operation)
	local steps, all, losses = M.create_operation_sequence(), {}, {}
	--: is(all, List(T)); is(losses, List(DataLoss))
	local function hear(result)
		--: is(result, Result(ListPage(T)))
		if result.discriminator ~= "done" then return told(result) end
		for _, one in ipairs(result.value.items) do all[#all + 1] = one end
		for _, one in ipairs(result.value.losses) do losses[#losses + 1] = one end
		local more = result.value.list_more
		if more then steps.set_current_operation(more(hear)) else told(M.with_losses(all, losses)) end
	end
	--: is(hear, ResultCallback(ListPage(T)))
	steps.set_current_operation(list(hear))
	return steps.operation
end
function M.list_all(list, told)
	--: is(list, Function({ ResultCallback(ListPage(T)) }, { Operation })); is(told, ResultCallback(List(T)))
	--: returns(Operation)
	return M.list_all_with_losses(list, function(result) if result.discriminator == "done" then told({ discriminator = "done", value = result.value.value }) else told(result) end end)
end

function M.steady(follower)
	--: is(follower, Follower(T))
	--: returns(Follower(T))
	local is_hearing, last_why = false, nil
	--: is(last_why, Optional(String))
	return { started = function(gap)
		if is_hearing then return end
		is_hearing, last_why = true, nil
		follower.started(gap)
	end, on_event = function(value) if is_hearing then follower.on_event(value) end end, interrupted = function(why)
		if why == last_why then return end
		is_hearing, last_why = false, why
		follower.interrupted(why)
	end }
end

return M
