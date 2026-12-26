-- What becomes of something that was asked for. What takes a Told returns at once, and calls it exactly once, later, while the program waits.
--
--   Result.is:
--     "done": it happened, with its value
--     "failed": it didn't, and the same again would fail, too. Where only a part of it can have happened, the interface says so
--     "not now": it didn't, but the same can work later. again_in_ms: when to try it, if anybody knows
--     "unclear": nobody knows whether it happened. To do it again could be to do it twice
--     "stopped": it didn't, as whoever asked for it stopped it in time
--   why: for people
--   Running: stop() asks for its end. What became of it is still told: often "stopped", but it can be anything else. follow_progress(hear): how far it is, from
--     then on; nil if nothing can be said on the way. total: nil if nobody knows
--   WithLosses: a value that isn't all that was asked for: what is lost, and why. No losses: nothing is. content: which one of these, in the words of whoever wrote it: they are never in what or why
--     since_unix_seconds: what is lost is only what has changed since then, as nobody has looked again
--   Content(String), Password(String): a String, and what it is, for who watches what is done (lua/watching.lua): content, which is what somebody wrote or made, only
--     if that was asked for, and a password never. Names aren't content
--   What a function of an interface does, for who reads the annotation, such as tools/watched: the type is the same. The words are those of fractal and server-less.
--     ReadOnly(F): it changes nothing that anybody could see later. So it's Idempotent, too, and never Destructive
--     Lasting(F): it's ReadOnly, and what it gives depends on nothing but what it's given and what it belongs to, so whoever has an answer need never ask again
--     Idempotent(F): doing it again with the same leaves everything as doing it once did, also if it fails the second time
--     Destructive(F): something is gone that nothing in the interface brings back
--     Without one of them nobody knows, and it counts as neither
--   Key(String): which one this is, among those that the same thing gives: it has the same key each time, and no other has it
--   Unwatched(T): a T, and that who watches isn't told of it, as it happens many times a second or is somebody's voice
--   Login: what something needs that tells "needs login"
--   Part: of a list that can be long, in its order. list_more: the next part, or nil if this is the last. losses: what else would be in this part, or could be, and why it isn't:
--     such as an event that can't be read. So whoever looks for something can tell "it isn't there" from "it isn't among what could be read"
--   Follower: started(gap): from now on it hears: told once at first, and again after each interruption. heard(value): one more. interrupted(why):
--     nothing can be heard for now, or it can't begin yet, but it goes on by itself. can_have_missed_some: whether something in between may be missing
--
--   results.later(tools, told, result) -> a Running: tells it, but not before this returns
--   results.done(value), results.with_losses(value, losses), results.part(items, list_more, losses), results.failed(why), results.nothing
--   results.why(trouble) -> why it isn't "done"
--   results.steps() -> a Steps: several things, one after the other, as a single Running. now(running) says which one is under way
--   results.steps_with_progress() -> the same, and tell_progress(Progress)
--   results.steady(follower) -> a Follower that passes on what follows from the one before: started only if it doesn't hear already, heard only
--     while it does, and interrupted if it did or if the reason is another one
--   results.list_all(list, told) -> a Running: all parts of a list as one, for lists that lose nothing. list_all_with_losses(list, told): with what the parts lost
local M = {}

--: function Done(T) return { is = "done", value = T } end
--: Failed = { is = "failed", why = String }
--: NotNow = { is = "not now", why = String, again_in_ms = Optional(Number) }
--: Unclear = { is = "unclear", why = String }
--: Stopped = { is = "stopped" }
--: Trouble = OneOf(Failed, NotNow, Unclear, Stopped)
--: function Result(T) return OneOf(Done(T), Failed, NotNow, Unclear, Stopped) end
--: function Told(T) return Function({ Result(T) }, {}) end
--: Progress = { done = Number, total = Optional(Number), unit = OneOf("bytes", "files", "pages", "versions", "pictures", "seconds") }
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
-- The value of what has none.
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
