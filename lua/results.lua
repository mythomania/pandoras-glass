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
--: Unavailable = { discriminator = "not now", error_message = String, retry_after_ms = Optional(Number) }
--: UnknownOutcome = { discriminator = "unclear", error_message = String }
--: Canceled = { discriminator = "stopped" }
--: ErrorResult = OneOf(Failed, Unavailable, UnknownOutcome, Canceled)
--: function Result(T) return OneOf(Success(T), Failed, Unavailable, UnknownOutcome, Canceled) end
--: function ResultCallback(T) return Function({ Result(T) }, {}) end
--: Progress = { completed_count = Number, total = Optional(Number), unit = OneOf("bytes", "files", "pages", "versions", "pictures", "rows", "seconds") }
--: Operation = { cancel = Function({}, {}), subscribe_to_progress = Optional(Function({ Function({ Progress }, {}) }, {})) }
--: DataLoss = { lost_item_description = String, content = Optional(Content(String)), reason = String, since_unix_seconds = Optional(Number) }
--: function WithDataLosses(T) return { value = T, data_losses = List(DataLoss) } end
--: function Content(T) return T end
--: function Password(T) return T end
--: function ReadOnly(F) return F end
--: function ImmutableResult(F) return F end
--: function Idempotent(F) return F end
--: function Destructive(F) return F end
--: function Key(T) return T end
--: function Unobserved(T) return T end
--: Credentials = { user_name = String, password = Password(String) }
--: function ListPage(T) return { items = List(T), data_losses = List(DataLoss), list_more = Optional(Function({ ResultCallback(ListPage(T)) }, { Operation })) } end
--: function ContentWriter(T) return { write = Function({ Content(String), ResultCallback(NoValue) }, { Operation }), finish = Function({ ResultCallback(T) }, { Operation }), cancel = Function({ ResultCallback(NoValue) }, { Operation }) } end
--: SubscriptionStart = { can_have_missed_events = Boolean }
--: function EventListener(T) return { on_event = Function({ T }, {}), on_interrupted = Function({ String }, {}), on_started = Function({ SubscriptionStart }, {}) } end
-- The value of operations that return none.
--: NoValue = {}
--: EventLoop = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}) }
--: OperationSequence = { set_current_operation = Function({ Operation }, {}), operation = Operation, is_canceled = Function({}, { Boolean }) }
--: OperationSequenceWithProgress = { set_current_operation = Function({ Operation }, {}), operation = Operation, is_canceled = Function({}, { Boolean }), report_progress = Function({ Progress }, {}) }
--: extends(OperationSequenceWithProgress, OperationSequence)

M.success_without_value = { discriminator = "done", value = {} } --: is(M.success_without_value, Success(NoValue))

function M.success(value)
	--: is(value, T)
	--: returns(Success(T))
	return { discriminator = "done", value = value }
end
function M.list_page_result(items, list_more, data_losses)
	--: is(data_losses, Optional(List(DataLoss)))
	--: is(items, List(T)); is(list_more, Optional(Function({ ResultCallback(ListPage(T)) }, { Operation })))
	--: returns(Success(ListPage(T)))
	local list_page = { items = items, data_losses = data_losses or {}, list_more = list_more } --: is(list_page, ListPage(T))
	return { discriminator = "done", value = list_page }
end
function M.success_with_data_losses(value, data_losses)
	--: is(data_losses, List(DataLoss))
	--: is(value, T)
	--: returns(Success(WithDataLosses(T)))
	local value_with_data_losses = { value = value, data_losses = data_losses } --: is(value_with_data_losses, WithDataLosses(T))
	return { discriminator = "done", value = value_with_data_losses }
end
function M.failed(error_message)
	--: is(error_message, String)
	--: returns(Failed)
	return { discriminator = "failed", error_message = error_message }
end

function M.error_message_from_result(error_result)
	--: is(error_result, ErrorResult)
	--: returns(String)
	if error_result.discriminator == "stopped" then return "it was stopped" end
	return error_result.error_message
end

function M.deliver_later(event_loop, callback, result)
	--: is(event_loop, EventLoop)
	--: is(callback, ResultCallback(T)); is(result, Result(T))
	--: returns(Operation)
	local is_delivered = false
	local function deliver()
		if is_delivered then return end
		is_delivered = true
		callback(result)
	end
	event_loop.schedule(deliver, event_loop.now_ms())
	return { cancel = deliver }
end

function M.create_operation_sequence()
	--: returns(OperationSequence)
	local current_operation, is_canceled = nil, false
	--: is(current_operation, Optional(Operation))
	return { set_current_operation = function(operation)
		current_operation = operation
		if is_canceled then operation.cancel() end
	end, is_canceled = function() return is_canceled end, operation = { cancel = function()
		is_canceled = true
		local operation_to_cancel = current_operation
		if operation_to_cancel then operation_to_cancel.cancel() end
	end } }
end

function M.create_operation_sequence_with_progress()
	--: returns(OperationSequenceWithProgress)
	local operation_sequence, progress_callbacks = M.create_operation_sequence(), {}
	--: is(progress_callbacks, List(Function({ Progress }, {})))
	return { set_current_operation = operation_sequence.set_current_operation, is_canceled = operation_sequence.is_canceled, operation = { cancel = operation_sequence.operation.cancel, subscribe_to_progress = function(callback) progress_callbacks[#progress_callbacks + 1] = callback end },
		report_progress = function(progress) for _, callback in ipairs(progress_callbacks) do callback(progress) end end }
end

function M.list_all_with_data_losses(list, callback)
	--: is(list, Function({ ResultCallback(ListPage(T)) }, { Operation })); is(callback, ResultCallback(WithDataLosses(List(T))))
	--: returns(Operation)
	local operation_sequence, items, data_losses = M.create_operation_sequence(), {}, {}
	--: is(items, List(T)); is(data_losses, List(DataLoss))
	local function on_list_page(result)
		--: is(result, Result(ListPage(T)))
		if result.discriminator ~= "done" then return callback(result) end
		for _, item in ipairs(result.value.items) do items[#items + 1] = item end
		for _, data_loss in ipairs(result.value.data_losses) do data_losses[#data_losses + 1] = data_loss end
		local list_more = result.value.list_more
		if list_more then operation_sequence.set_current_operation(list_more(on_list_page)) else callback(M.success_with_data_losses(items, data_losses)) end
	end
	--: is(on_list_page, ResultCallback(ListPage(T)))
	operation_sequence.set_current_operation(list(on_list_page))
	return operation_sequence.operation
end
function M.list_all(list, callback)
	--: is(list, Function({ ResultCallback(ListPage(T)) }, { Operation })); is(callback, ResultCallback(List(T)))
	--: returns(Operation)
	return M.list_all_with_data_losses(list, function(result) if result.discriminator == "done" then callback({ discriminator = "done", value = result.value.value }) else callback(result) end end)
end

function M.create_deduplicating_listener(listener)
	--: is(listener, EventListener(T))
	--: returns(EventListener(T))
	local is_receiving, last_error_message = false, nil
	--: is(last_error_message, Optional(String))
	return { on_started = function(subscription_start)
		if is_receiving then return end
		is_receiving, last_error_message = true, nil
		listener.on_started(subscription_start)
	end, on_event = function(value) if is_receiving then listener.on_event(value) end end, on_interrupted = function(error_message)
		if error_message == last_error_message then return end
		is_receiving, last_error_message = false, error_message
		listener.on_interrupted(error_message)
	end }
end

return M
