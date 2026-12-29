-- Results of asynchronous operations. A function that takes a Told returns at once and calls it exactly once, later, from the event loop.
-- docs/interfaces.md, "Results", has the rules for interfaces.
--
--   Result.is:
--     "done": it happened; value is the result
--     "failed": it didn't happen, and retrying won't help. Interfaces say where it can have happened partly
--     "not now": it didn't happen, but can work later. again_in_ms: when to retry, or nil if unknown
--     "unclear": it's unknown whether it happened, so a retry could do it twice
--     "stopped": it didn't happen, because the caller stopped it in time
--   why: a reason for the user
--   Running: stop() requests an end. Told is still called, usually with "stopped", but any result is possible. follow_progress(hear): reports progress from then on; nil if
--     none is known. total: nil if unknown
--   Loss: something that a successful operation couldn't keep or read. content: user-written text that identifies it; it must not be repeated in what or why, so that logs can omit it.
--     since_unix_seconds: only changes since then can be missing
--   Part: one part of a long list, in the order of the list. list_more: fetches the next part; nil in the last one. losses: items that exist or may exist but can't be read
--   Follower: started(gap) when listening begins, and again after each interruption; heard(value) for each event; interrupted(why) when nothing can be received for now. It
--     resumes by itself. can_have_missed_some: events may have been missed since the interruption
--   Login: the answer to "needs login"
--
--   Marks for annotations. The type checker treats each as its argument; lua/watching_from_annotations and lua/web/carried_from_annotations read them.
--     Content(String): written or made by a user. Watchers only get it on request. Names aren't content
--     Password(String): never given to watchers and never cached
--     Key(String): identifies an item among its siblings; stable and unique there
--     Unwatched(T): not reported to watchers, because it's too frequent or too private
--     ReadOnly(F): changes nothing observable. Implies Idempotent, excludes Destructive
--     Lasting(F): ReadOnly, and the answer depends only on the arguments and the object, so it can be cached forever
--     Idempotent(F): repeating it has the same effect as doing it once, also if the repetition fails
--     Destructive(F): destroys something that the interface can't restore
--     Unmarked functions count as neither read-only nor idempotent
--
--   results.later(tools, told, result) -> a Running that delivers the result after this call has returned
--   results.why(trouble) -> the reason, for any result but "done"
--   results.steps() -> several operations as one Running. now(running) sets the current one
--   results.steps_with_progress() -> the same, with tell_progress(Progress)
--   results.steady(follower) -> a Follower that drops repeated started and interrupted events, and values that come while interrupted
--   results.list_all(list, told) -> all parts of a list as one, ignoring losses. list_all_with_losses(list, told): with all losses
local M = {}

--: function Done(T) return { is = "done", value = T } end
--: Failed = { is = "failed", why = String }
--: NotNow = { is = "not now", why = String, again_in_ms = Optional(Number) }
--: Unclear = { is = "unclear", why = String }
--: Stopped = { is = "stopped" }
--: Trouble = OneOf(Failed, NotNow, Unclear, Stopped)
--: function Result(T) return OneOf(Done(T), Failed, NotNow, Unclear, Stopped) end
--: function Told(T) return Function({ Result(T) }, {}) end
--: Progress = { done = Number, total = Optional(Number), unit = OneOf("bytes", "files", "pages", "versions", "pictures", "rows", "seconds") }
--: Running = { stop = Function({}, {}), follow_progress = Optional(Function({ Function({ Progress }, {}) }, {})) }
--: Loss = { what = String, content = Optional(Content(String)), why = String, since_unix_seconds = Optional(Number) }
--: function WithLosses(T) return { value = T, losses = List(Loss) } end
--: function Content(T) return T end
--: function Password(T) return T end
--: function ReadOnly(F) return F end
--: function Lasting(F) return F end
--: function Idempotent(F) return F end
--: function Destructive(F) return F end
--: function Key(T) return T end
--: function Unwatched(T) return T end
--: Login = { user_name = String, password = Password(String) }
--: function Part(T) return { items = List(T), losses = List(Loss), list_more = Optional(Function({ Told(Part(T)) }, { Running })) } end
--: function Writing(T) return { write = Function({ Content(String), Told(Nothing) }, { Running }), finish = Function({ Told(T) }, { Running }), give_up = Function({ Told(Nothing) }, { Running }) } end
--: Gap = { can_have_missed_some = Boolean }
--: function Follower(T) return { heard = Function({ T }, {}), interrupted = Function({ String }, {}), started = Function({ Gap }, {}) } end
-- The value of operations that return none.
--: Nothing = {}
--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}) }
--: Steps = { now = Function({ Running }, {}), running = Running, is_stopped = Function({}, { Boolean }) }
--: ProgressingSteps = { now = Function({ Running }, {}), running = Running, is_stopped = Function({}, { Boolean }), tell_progress = Function({ Progress }, {}) }
--: extends(ProgressingSteps, Steps)

M.nothing = { is = "done", value = {} } --: is(M.nothing, Done(Nothing))

function M.done(value) return { is = "done", value = value } end
--: is_function(M.done, { T }, { Done(T) })
function M.part(items, list_more, losses)
	--: is(losses, Optional(List(Loss)))
	local part = { items = items, losses = losses or {}, list_more = list_more } --: is(part, Part(T))
	return { is = "done", value = part }
end
--: is_function(M.part, { List(T), Optional(Function({ Told(Part(T)) }, { Running })), Optional(List(Loss)) }, { Done(Part(T)) })
function M.with_losses(value, losses)
	--: is(losses, List(Loss))
	local both = { value = value, losses = losses } --: is(both, WithLosses(T))
	return { is = "done", value = both }
end
--: is_function(M.with_losses, { T, List(Loss) }, { Done(WithLosses(T)) })
function M.failed(why)
	--: is(why, String)
	return { is = "failed", why = why }
end
--: is_function(M.failed, { String }, { Failed })

function M.why(trouble)
	--: is(trouble, Trouble)
	if trouble.is == "stopped" then return "it was stopped" end
	return trouble.why
end
--: is_function(M.why, { Trouble }, { String })

function M.later(tools, told, result)
	--: is(tools, Tools)
	local is_over = false
	local function tell()
		if is_over then return end
		is_over = true
		told(result)
	end
	tools.wake(tell, tools.now_ms())
	return { stop = tell }
end
--: is_function(M.later, { Tools, Told(T), Result(T) }, { Running })

function M.steps()
	local current, is_stopped = nil, false
	--: is(current, Optional(Running))
	return { now = function(running)
		current = running
		if is_stopped then running.stop() end
	end, is_stopped = function() return is_stopped end, running = { stop = function()
		is_stopped = true
		local own = current
		if own then own.stop() end
	end } }
end
--: is_function(M.steps, {}, { Steps })

function M.steps_with_progress()
	local steps, hearing = M.steps(), {}
	--: is(hearing, List(Function({ Progress }, {})))
	return { now = steps.now, is_stopped = steps.is_stopped, running = { stop = steps.running.stop, follow_progress = function(hear) hearing[#hearing + 1] = hear end },
		tell_progress = function(progress) for _, hear in ipairs(hearing) do hear(progress) end end }
end
--: is_function(M.steps_with_progress, {}, { ProgressingSteps })

function M.list_all_with_losses(list, told)
	local steps, all, losses = M.steps(), {}, {}
	--: is(all, List(T)); is(losses, List(Loss))
	local function hear(result)
		--: is(result, Result(Part(T)))
		if result.is ~= "done" then return told(result) end
		for _, one in ipairs(result.value.items) do all[#all + 1] = one end
		for _, one in ipairs(result.value.losses) do losses[#losses + 1] = one end
		local more = result.value.list_more
		if more then steps.now(more(hear)) else told(M.with_losses(all, losses)) end
	end
	--: is(hear, Told(Part(T)))
	steps.now(list(hear))
	return steps.running
end
--: is_function(M.list_all_with_losses, { Function({ Told(Part(T)) }, { Running }), Told(WithLosses(List(T))) }, { Running })
function M.list_all(list, told)
	return M.list_all_with_losses(list, function(result) if result.is == "done" then told({ is = "done", value = result.value.value }) else told(result) end end)
end
--: is_function(M.list_all, { Function({ Told(Part(T)) }, { Running }), Told(List(T)) }, { Running })

function M.steady(follower)
	--: is(follower, Follower(T))
	local is_hearing, last_why = false, nil
	--: is(last_why, Optional(String))
	return { started = function(gap)
		if is_hearing then return end
		is_hearing, last_why = true, nil
		follower.started(gap)
	end, heard = function(value) if is_hearing then follower.heard(value) end end, interrupted = function(why)
		if why == last_why then return end
		is_hearing, last_why = false, why
		follower.interrupted(why)
	end }
end
--: is_function(M.steady, { Follower(T) }, { Follower(T) })

return M
