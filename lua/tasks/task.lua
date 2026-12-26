-- What is to be done: a list of tasks, wherever it is kept.
--
--   TaskAccount: list_task_lists(told), add_task_list(name, told)
--   TaskList:
--     list_tasks(told): also those that are done, in no particular order. Lost is what can't be understood. What is part of another task is only in that one's `parts`
--     find_one(key, told): also what is part of another one. nil if there is none with this key now
--     add_task(task, told). follow_changes(follower): from now on, wherever it was done
--   Task: as it was when it was told
--     key: the same after a change, except where a task is nothing but its text
--     due: until when, or nil. Due.is: "day": all of it is left; "time"
--     priority: nil: nobody said
--     comes_back: finish tells the Task as it is then: of one that comes back, that is the next one, which isn't done
--     parts: tasks of which it consists. That all are done doesn't make it done. add_part: nil where there can be none
--     change(changes, told), remove(told): with its parts. They fail if somebody else has changed it since
--   TaskChanges: nil: stays as it is. A text is taken away with "". is_without_due, is_without_priority: takes that away
--   NewTask: comes_back_after: so long after it was due
--   A list that can't keep something of a NewTask fails, and adds nothing.
--
--   task.source(tools, list, unix_of) -> a finding.sources Source of the same, for finding.indexed
--   task.properties_of(task, unix_of), task.findable(list, unix_of) -> for finding, also what is part of another one: "title", "note". "tag": the labels. "priority": "high",
--     "normal" or "low". "due_at": of a day, when it ends; unix_of: of a Clock wherever one is. "done_at". "is_done"

local days = require("times.days")
local finding = require("finding.finding")
local property = require("finding.property")
local results = require("results")
local sources = require("finding.sources")

local M = {}

--: local Running = results.Running
--: local Nothing = results.Nothing
--: local Day = days.Day
--: DueDay = { is = "day", day = Day }
--: DueTime = { is = "time", unix_seconds = Number, zone_name = Optional(String) }
--: Due = OneOf(DueDay, DueTime)
--: Priority = OneOf("high", "normal", "low")
--: Task = { key = results.Key(String), title = results.Content(String), notes = results.Content(String), due = Optional(Due), priority = Optional(Priority), labels = List(String), is_done = Boolean, done_at_unix_seconds = Optional(Number), comes_back = Boolean, parts = List(Task), finish = Optional(Function({ results.Told(Task) }, { Running })), reopen = Optional(results.Idempotent(Function({ results.Told(Task) }, { Running }))), change = Optional(results.Idempotent(Function({ TaskChanges, results.Told(Task) }, { Running }))), add_part = Optional(Function({ NewTask, results.Told(Task) }, { Running })), remove = Optional(results.Idempotent(results.Destructive(Function({ results.Told(Nothing) }, { Running })))) }
--: TaskChanges = { title = Optional(results.Content(String)), notes = Optional(results.Content(String)), due = Optional(Due), is_without_due = Optional(Boolean), priority = Optional(Priority), is_without_priority = Optional(Boolean), labels = Optional(List(String)) }
--: NewTask = { title = results.Content(String), notes = results.Content(String), due = Optional(Due), priority = Optional(Priority), labels = List(String), comes_back_after = Optional(ComesBack) }
--: TimeUnit = OneOf("day", "week", "month", "year")
--: ComesBack = { unit = TimeUnit, every = Number }
--: TaskAdded = { is = "added", task = Task }
--: TaskChanged = { is = "changed", task = Task }
--: TaskRemoved = { is = "removed", task = Task }
--: TaskHappening = OneOf(TaskAdded, TaskChanged, TaskRemoved)
--: TaskList = { name = String, list_tasks = results.ReadOnly(Function({ results.Told(results.WithLosses(List(Task))) }, { Running })), find_one = results.ReadOnly(Function({ String, results.Told(Optional(Task)) }, { Running })), add_task = Optional(Function({ NewTask, results.Told(Task) }, { Running })), follow_changes = Optional(results.ReadOnly(Function({ results.Follower(TaskHappening) }, { Running }))), remove_with_all_tasks = Optional(results.Idempotent(results.Destructive(Function({ results.Told(Nothing) }, { Running })))) }
--: TaskAccount = { list_task_lists = results.ReadOnly(Function({ results.Told(List(TaskList)) }, { Running })), add_task_list = Optional(Function({ String, results.Told(TaskList) }, { Running })) }

-- What only has a title.
function M.new(title)
	--: is(title, String)
	return { title = title, notes = "", due = nil, priority = nil, labels = {}, comes_back_after = nil }
end
--: is_function(M.new, { String }, { NewTask })

function M.properties_of(task, unix_of)
	--: is(task, Task)
	--: is(unix_of, Function({ Number }, { Number }))
	local all = { property.title(task.title), { is = "yes or no", name = "is_done", is_so = task.is_done } }
	--: is(all, List(property.Property))
	local due, priority, done_at = task.due, task.priority, task.done_at_unix_seconds
	if task.notes ~= "" then all[#all + 1] = property.note(task.notes) end
	for _, one in ipairs(task.labels) do all[#all + 1] = property.tag(one) end
	if priority then all[#all + 1] = { is = "text", name = "priority", text = priority } end
	if done_at then all[#all + 1] = { is = "time", name = "done_at", unix_seconds = done_at } end
	if due then all[#all + 1] = { is = "time", name = "due_at", unix_seconds = due.is == "day" and unix_of(days.clock(due.day, 24, 0, 0)) or due.is == "time" and due.unix_seconds or 0 } end
	return all
end
--: is_function(M.properties_of, { Task, Function({ Number }, { Number }) }, { List(property.Property) })

local function add_with_parts(all, tasks)
	--: is(all, List(Task))
	--: is(tasks, List(Task))
	for _, one in ipairs(tasks) do
		all[#all + 1] = one
		add_with_parts(all, one.parts)
	end
end
--: is_function(add_with_parts, { List(Task), List(Task) }, {})

local function listing(list)
	--: is(list, TaskList)
	return function(told)
		--: is(told, results.Told(results.Part(Task)))
		return list.list_tasks(function(listed)
			if listed.is ~= "done" then return told(listed) end
			local all = {}
			--: is(all, List(Task))
			add_with_parts(all, listed.value.value)
			told(results.part(all, nil, listed.value.losses))
		end)
	end
end
--: is_function(listing, { TaskList }, { Function({ results.Told(results.Part(Task)) }, { results.Running }) })

function M.findable(list, unix_of)
	--: is(list, TaskList)
	--: is(unix_of, Function({ Number }, { Number }))
	return finding.by_looking(listing(list), function(task)
		--: is(task, Task)
		return M.properties_of(task, unix_of)
	end)
end
--: is_function(M.findable, { TaskList, Function({ Number }, { Number }) }, { finding.Findable(Task) })

-- For impls that can tell what has changed without listing all: their Source goes in here. It takes days as those of the place where the list is.
M.sources = weak_map() --: is(M.sources, Map(TaskList, sources.Source(Task)))

function M.source(tools, list, unix_of)
	--: is(tools, results.Tools); is(list, TaskList); is(unix_of, Function({ Number }, { Number }))
	local known, follow_changes, follow, is_heard = M.sources[list], list.follow_changes, nil, nil
	--: is(follow, Optional(sources.Follow)); is(is_heard, Optional(Function({}, { Boolean })))
	if known then return known end
	if follow_changes then follow, is_heard = sources.following(follow_changes, function(happening) return happening.task.key end) end
	return sources.listed({ tools = tools, list = listing(list), key_of = function(task) return task.key end, find_one = list.find_one, properties_of = function(task) return M.properties_of(task, unix_of) end,
		follow = follow, is_heard = is_heard, again_ms = sources.AGAIN_MS })
end
--: is_function(M.source, { results.Tools, TaskList, Function({ Number }, { Number }) }, { sources.Source(Task) })

return M
