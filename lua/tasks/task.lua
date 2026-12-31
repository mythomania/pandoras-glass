-- What is to be done: a list of tasks, wherever it is kept.
--
--   TaskAccount: list_task_lists(told), add_task_list(name, told)
--   TaskList:
--     list_tasks(told): also those that are done, in no particular order. Lost is what can't be understood. What is part of another task is only in that one's `parts`
--     find_one(key, told): also what is part of another one. nil if there is none with this key now
--     add_task(task, told). subscribe_to_changes(follower): from now on, wherever it was done
--   Task: as it was when it was told
--     key: the same after a change, except where a task is nothing but its text
--     due: until when, or nil. Due.discriminator: "day": all of it is left; "time"
--     priority: nil: nobody said
--     comes_back: finish tells the Task as it is then: of one that comes back, that is the next one, which isn't done
--     parts: tasks of which it consists. That all are done doesn't make it done. add_part: nil where there can be none
--     change(changes, told), remove(told): with its parts. They fail if somebody else has changed it since
--   TaskChanges: nil: stays as it is. A text is taken away with "". is_without_due, is_without_priority: takes that away
--   NewTask: comes_back_after: so long after it was due
--   A list that can't keep something of a NewTask fails, and adds nothing.
--
--   task.source(tools, list, unix_of) -> a search.index_source Source of the same, for search.indexed_source
--   task.properties_of(task, unix_of), task.findable(list, unix_of) -> for finding, also what is part of another one: "title", "note". "tag": the labels. "priority": "high",
--     "normal" or "low". "due_at": of a day, when it ends; unix_of: of a Clock wherever one is. "done_at". "is_done"

local days = require("times.days")
local finding = require("search.searchable")
local property = require("search.property")
local results = require("results")
local sources = require("search.index_source")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: local Day = days.Day
--: DueDay = { discriminator = "day", day = Day }
--: DueTime = { discriminator = "time", unix_seconds = Number, zone_name = Optional(String) }
--: DueDateOrTime = OneOf(DueDay, DueTime)
--: Priority = OneOf("high", "normal", "low")
--: Task = { key = results.Key(String), title = results.Content(String), notes = results.Content(String), due = Optional(DueDateOrTime), priority = Optional(Priority), labels = List(String), is_done = Boolean, done_at_unix_seconds = Optional(Number), is_recurring = Boolean, subtasks = List(Task), finish = Optional(Function({ results.ResultCallback(Task) }, { Running })), reopen = Optional(results.Idempotent(Function({ results.ResultCallback(Task) }, { Running }))), change = Optional(results.Idempotent(Function({ TaskChanges, results.ResultCallback(Task) }, { Running }))), add_part = Optional(Function({ NewTask, results.ResultCallback(Task) }, { Running })), remove = Optional(results.Idempotent(results.Destructive(Function({ results.ResultCallback(Nothing) }, { Running })))) }
--: TaskChanges = { title = Optional(results.Content(String)), notes = Optional(results.Content(String)), due = Optional(DueDateOrTime), is_without_due = Optional(Boolean), priority = Optional(Priority), is_without_priority = Optional(Boolean), labels = Optional(List(String)) }
--: NewTask = { title = results.Content(String), notes = results.Content(String), due = Optional(DueDateOrTime), priority = Optional(Priority), labels = List(String), comes_back_after = Optional(ComesBack) }
--: TimeUnit = OneOf("day", "week", "month", "year")
--: ComesBack = { unit = TimeUnit, every = Number }
--: TaskAdded = { discriminator = "added", task = Task }
--: TaskChanged = { discriminator = "changed", task = Task }
--: TaskRemoved = { discriminator = "removed", task = Task }
--: TaskHappening = OneOf(TaskAdded, TaskChanged, TaskRemoved)
--: TaskList = { name = String, list_tasks = results.ReadOnly(Function({ results.ResultCallback(results.WithDataLosses(List(Task))) }, { Running })), find_one = results.ReadOnly(Function({ results.Key(String), results.ResultCallback(Optional(Task)) }, { Running })), add_task = Optional(Function({ NewTask, results.ResultCallback(Task) }, { Running })), subscribe_to_changes = Optional(results.ReadOnly(Function({ results.EventListener(TaskHappening) }, { Running }))), remove_with_all_tasks = Optional(results.Idempotent(results.Destructive(Function({ results.ResultCallback(Nothing) }, { Running })))) }
--: TaskAccount = { list_task_lists = results.ReadOnly(Function({ results.ResultCallback(List(TaskList)) }, { Running })), add_task_list = Optional(Function({ String, results.ResultCallback(TaskList) }, { Running })) }

-- What only has a title.
function M.new(title)
	--: is(title, String)
	--: returns(NewTask)
	return { title = title, notes = "", due = nil, priority = nil, labels = {}, comes_back_after = nil }
end

function M.properties_of(task, unix_of)
	--: is(task, Task)
	--: is(unix_of, Function({ Number }, { Number }))
	--: returns(List(property.Property))
	local all = { property.create_title_property(task.title), { discriminator = "yes or no", name = "is_done", is_true = task.is_done } }
	--: is(all, List(property.Property))
	local due, priority, done_at = task.due, task.priority, task.done_at_unix_seconds
	if task.notes ~= "" then all[#all + 1] = property.create_note_property(task.notes) end
	for _, one in ipairs(task.labels) do all[#all + 1] = property.create_tag_property(one) end
	if priority then all[#all + 1] = { discriminator = "text", name = "priority", text = priority } end
	if done_at then all[#all + 1] = { discriminator = "time", name = "done_at", unix_seconds = done_at } end
	if due then all[#all + 1] = { discriminator = "time", name = "due_at", unix_seconds = due.discriminator == "day" and unix_of(days.clock_from_date_and_time(due.day, 24, 0, 0)) or due.discriminator == "time" and due.unix_seconds or 0 } end
	return all
end

local function add_with_parts(all, tasks)
	--: is(all, List(Task))
	--: is(tasks, List(Task))
	--: returns()
	for _, one in ipairs(tasks) do
		all[#all + 1] = one
		add_with_parts(all, one.subtasks)
	end
end

local function listing(list)
	--: is(list, TaskList)
	--: returns(Function({ results.ResultCallback(results.ListPage(Task)) }, { results.Operation }))
	return function(told)
		--: is(told, results.ResultCallback(results.ListPage(Task)))
		return list.list_tasks(function(listed)
			if listed.discriminator ~= "done" then return told(listed) end
			local all = {}
			--: is(all, List(Task))
			add_with_parts(all, listed.value.value)
			told(results.success_with_list_page(all, nil, listed.value.data_losses))
		end)
	end
end

function M.findable(list, unix_of)
	--: is(list, TaskList)
	--: is(unix_of, Function({ Number }, { Number }))
	--: returns(finding.SearchableSource(Task))
	return finding.create_searchable_from_list(listing(list), function(task)
		--: is(task, Task)
		return M.properties_of(task, unix_of)
	end)
end

-- For impls that can tell what has changed without listing all: their Source goes in here. It takes days as those of the place where the list is.
M.sources = weak_map() --: is(M.sources, Map(TaskList, sources.IndexSource(Task)))

function M.source(tools, list, unix_of)
	--: is(tools, results.EventLoop); is(list, TaskList); is(unix_of, Function({ Number }, { Number }))
	--: returns(sources.IndexSource(Task))
	local known, subscribe_to_changes, follow, is_heard = M.sources[list], list.subscribe_to_changes, nil, nil
	--: is(follow, Optional(sources.SubscribeToChanges)); is(is_heard, Optional(Function({}, { Boolean })))
	if known then return known end
	if subscribe_to_changes then follow, is_heard = sources.create_change_subscription(subscribe_to_changes, function(happening) return happening.task.key end) end
	return sources.create_index_source_from_list({ event_loop = tools, list_all_items = listing(list), get_key = function(task) return task.key end, find_item_by_key = list.find_one, properties_from_item = function(task) return M.properties_of(task, unix_of) end,
		subscribe_to_item_changes = follow, is_notified_immediately = is_heard, check_interval_ms = sources.DEFAULT_CHECK_INTERVAL_MS })
end

return M
