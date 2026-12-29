-- From lua/tasks/task.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local task = require("tasks.task")
local results = require("results")
local watching = require("watching")
local days = require("times.days")
local days_watched = require("times.days_watched")

--: Place = OneOf("NewTask.notes", "NewTask.title", "Task.notes", "Task.title", "TaskChanges.notes", "TaskChanges.title")
--: Task = { key = String, title = watching.Content, notes = watching.Content, due = Optional(task.Due), priority = Optional(task.Priority), labels = List(String), is_done = Boolean, done_at_unix_seconds = Optional(Number), comes_back = Boolean, parts = List(Task), finish = Optional(Function({ results.Told(task.Task) }, { results.Running })), reopen = Optional(Function({ results.Told(task.Task) }, { results.Running })), change = Optional(Function({ task.TaskChanges, results.Told(task.Task) }, { results.Running })), add_part = Optional(Function({ task.NewTask, results.Told(task.Task) }, { results.Running })), remove = Optional(Function({ results.Told(results.Nothing) }, { results.Running })) }
--: TaskChanges = { title = Optional(watching.Content), notes = Optional(watching.Content), due = Optional(task.Due), is_without_due = Optional(Boolean), priority = Optional(task.Priority), is_without_priority = Optional(Boolean), labels = Optional(List(String)) }
--: NewTask = { title = watching.Content, notes = watching.Content, due = Optional(task.Due), priority = Optional(task.Priority), labels = List(String), comes_back_after = Optional(task.ComesBack) }
--: TaskAdded = { is = "added", task = Task }
--: TaskChanged = { is = "changed", task = Task }
--: TaskRemoved = { is = "removed", task = Task }
--: TaskHappening = OneOf(TaskAdded, TaskChanged, TaskRemoved)
--: Task_finish = { does = "task.Task.finish", on = Task, result = Optional(results.Result(Task)) }
--: Task_reopen = { does = "task.Task.reopen", on = Task, result = Optional(results.Result(Task)) }
--: Task_change = { does = "task.Task.change", on = Task, given = TaskChanges, result = Optional(results.Result(Task)) }
--: Task_add_part = { does = "task.Task.add_part", on = Task, given = NewTask, result = Optional(results.Result(Task)) }
--: Task_remove = { does = "task.Task.remove", on = Task, result = Optional(results.Result(results.Nothing)) }
--: TaskList_list_tasks = { does = "task.TaskList.list_tasks", on = task.TaskList, result = Optional(results.Result(watching.SeenWithLosses(List(Task)))) }
--: TaskList_find_one = { does = "task.TaskList.find_one", on = task.TaskList, given = String, result = Optional(results.Result(Optional(Task))) }
--: TaskList_add_task = { does = "task.TaskList.add_task", on = task.TaskList, given = NewTask, result = Optional(results.Result(Task)) }
--: TaskList_follow_changes = { does = "task.TaskList.follow_changes", on = task.TaskList, heard = Optional(watching.Heard(TaskHappening)) }
--: TaskList_remove_with_all_tasks = { does = "task.TaskList.remove_with_all_tasks", on = task.TaskList, result = Optional(results.Result(results.Nothing)) }
--: TaskAccount_list_task_lists = { does = "task.TaskAccount.list_task_lists", on = task.TaskAccount, result = Optional(results.Result(List(task.TaskList))) }
--: TaskAccount_add_task_list = { does = "task.TaskAccount.add_task_list", on = task.TaskAccount, given = String, result = Optional(results.Result(task.TaskList)) }
--: Call = OneOf(Task_finish, Task_reopen, Task_change, Task_add_part, Task_remove, TaskList_list_tasks, TaskList_find_one, TaskList_add_task, TaskList_follow_changes, TaskList_remove_with_all_tasks, TaskAccount_list_task_lists, TaskAccount_add_task_list)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Task = Optional(Function({ Task }, {})), TaskList = Optional(Function({ task.TaskList }, {})), TaskAccount = Optional(Function({ task.TaskAccount }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Task_originals = weak_map() --: is(Task_originals, Map(task.Task, task.Task))
local TaskList_originals = weak_map() --: is(TaskList_originals, Map(task.TaskList, task.TaskList))
local TaskAccount_originals = weak_map() --: is(TaskAccount_originals, Map(task.TaskAccount, task.TaskAccount))
local Task_whole = weak_map() --: is(Task_whole, Map(Task, task.Task))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function days_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(days_watcher, { Watcher }, { days_watched.Watcher })
local function kind_days_Day(watcher)
	--: is(watcher, Watcher)
	return days_watched.kinds.Day(days_watcher(watcher))
end

function kinds.DueDay(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.DueDay, { Watcher }, { watching.Kind(task.DueDay, task.DueDay) })
function texts.DueDay(value)
	--: is(value, task.DueDay)
	return watching.fields("DueDay", watching.field("day", days_watched.texts.Day(value.day)))
end

function kinds.DueTime(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.DueTime, { Watcher }, { watching.Kind(task.DueTime, task.DueTime) })
function texts.DueTime(value)
	--: is(value, task.DueTime)
	return watching.fields("DueTime", watching.field("unix_seconds", watching.number_text(value.unix_seconds)) .. watching.field("zone_name", watching.optional_text(watching.quoted)(value.zone_name)))
end

function kinds.Due(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Due, { Watcher }, { watching.Kind(task.Due, task.Due) })
function texts.Due(value)
	--: is(value, task.Due)
		if value.is == "day" then return texts.DueDay(value)
		else return texts.DueTime(value) end
end

function kinds.Priority(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Priority, { Watcher }, { watching.Kind(task.Priority, task.Priority) })
function texts.Priority(value)
	--: is(value, task.Priority)
	return watching.quoted(value)
end

function kinds.Task(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, task.Task)
		local own = { key = value.key, title = watching.content(keeps(watcher, "Task.title")).note(value.title), notes = watching.content(keeps(watcher, "Task.notes")).note(value.notes), due = value.due, priority = value.priority, labels = value.labels, is_done = value.is_done, done_at_unix_seconds = value.done_at_unix_seconds, comes_back = value.comes_back, parts = watching.list(kinds.Task(watcher)).note(value.parts), finish = value.finish, reopen = value.reopen, change = value.change, add_part = value.add_part, remove = value.remove } --: is(own, Task)
		if keeps(watcher, "Task.notes") and keeps(watcher, "Task.title") then Task_whole[own] = value end
		return own
	end
	--: is_function(note, { task.Task }, { Task })
	local function unwrap(value)
		--: is(value, task.Task)
		return Task_originals[value] or value
	end
	--: is_function(unwrap, { task.Task }, { task.Task })
	local function wrap(value)
		--: is(value, task.Task)
		local own_finish = value.finish
		local own_reopen = value.reopen
		local own_change = value.change
		local own_add_part = value.add_part
		local own_remove = value.remove
		local kept = {} --: is(kept, List(task.Task))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			key = value.key,
			title = value.title,
			notes = value.notes,
			due = value.due,
			priority = value.priority,
			labels = value.labels,
			is_done = value.is_done,
			done_at_unix_seconds = value.done_at_unix_seconds,
			comes_back = value.comes_back,
			parts = watching.list(kinds.Task(watcher)).wrap(value.parts),
			finish = own_finish and watching.called(own_finish, kinds.Task(watcher), watcher.began, function(result)
				local call = { does = "task.Task.finish", on = on(), result = result } --: is(call, Task_finish)
				return call
			end) or nil,
			reopen = own_reopen and watching.called(own_reopen, kinds.Task(watcher), watcher.began, function(result)
				local call = { does = "task.Task.reopen", on = on(), result = result } --: is(call, Task_reopen)
				return call
			end) or nil,
			change = own_change and function(given, told)
			local given_noted = kinds.TaskChanges(watcher).note(given)
			return watching.called(function(own_told) return own_change(kinds.TaskChanges(watcher).unwrap(given), own_told) end, kinds.Task(watcher), watcher.began, function(result)
				local call = { does = "task.Task.change", on = on(), given = given_noted, result = result } --: is(call, Task_change)
				return call
			end)(told)
		end or nil,
			add_part = own_add_part and function(given, told)
			local given_noted = kinds.NewTask(watcher).note(given)
			return watching.called(function(own_told) return own_add_part(kinds.NewTask(watcher).unwrap(given), own_told) end, kinds.Task(watcher), watcher.began, function(result)
				local call = { does = "task.Task.add_part", on = on(), given = given_noted, result = result } --: is(call, Task_add_part)
				return call
			end)(told)
		end or nil,
			remove = own_remove and watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "task.Task.remove", on = on(), result = result } --: is(call, Task_remove)
				return call
			end) or nil,
		} --: is(wrapped, task.Task)
		kept[1] = wrapped
		Task_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { task.Task }, { task.Task })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Task, { Watcher }, { watching.Kind(task.Task, Task) })
function texts.Task(value)
	--: is(value, Task)
	return watching.fields("Task", watching.field("key", watching.quoted(value.key)) .. watching.field("title", watching.content_text(value.title)) .. watching.field("notes", watching.content_text(value.notes)) .. watching.field("due", watching.optional_text(texts.Due)(value.due)) .. watching.field("priority", watching.optional_text(texts.Priority)(value.priority)) .. watching.field("labels", watching.list_text(watching.quoted)(value.labels)) .. watching.field("is_done", watching.boolean_text(value.is_done)) .. watching.field("done_at_unix_seconds", watching.optional_text(watching.number_text)(value.done_at_unix_seconds)) .. watching.field("comes_back", watching.boolean_text(value.comes_back)) .. watching.field("parts", watching.list_text(texts.Task)(value.parts)))
end
function walks.Task(value, visitor)
	--: is(value, Task)
	--: is(visitor, Visitor)
	local take = visitor.Task
	if take then take(value) end
	watching.walk_list(walks.Task)(value.parts, visitor)
end

function kinds.TaskChanges(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, task.TaskChanges)
		local own = { title = watching.optional(watching.content(keeps(watcher, "TaskChanges.title"))).note(value.title), notes = watching.optional(watching.content(keeps(watcher, "TaskChanges.notes"))).note(value.notes), due = value.due, is_without_due = value.is_without_due, priority = value.priority, is_without_priority = value.is_without_priority, labels = value.labels } --: is(own, TaskChanges)
		return own
	end
	--: is_function(note, { task.TaskChanges }, { TaskChanges })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.TaskChanges, { Watcher }, { watching.Kind(task.TaskChanges, TaskChanges) })
function texts.TaskChanges(value)
	--: is(value, TaskChanges)
	return watching.fields("TaskChanges", watching.field("title", watching.optional_text(watching.content_text)(value.title)) .. watching.field("notes", watching.optional_text(watching.content_text)(value.notes)) .. watching.field("due", watching.optional_text(texts.Due)(value.due)) .. watching.field("is_without_due", watching.optional_text(watching.boolean_text)(value.is_without_due)) .. watching.field("priority", watching.optional_text(texts.Priority)(value.priority)) .. watching.field("is_without_priority", watching.optional_text(watching.boolean_text)(value.is_without_priority)) .. watching.field("labels", watching.optional_text(watching.list_text(watching.quoted))(value.labels)))
end

function kinds.NewTask(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, task.NewTask)
		local own = { title = watching.content(keeps(watcher, "NewTask.title")).note(value.title), notes = watching.content(keeps(watcher, "NewTask.notes")).note(value.notes), due = value.due, priority = value.priority, labels = value.labels, comes_back_after = value.comes_back_after } --: is(own, NewTask)
		return own
	end
	--: is_function(note, { task.NewTask }, { NewTask })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewTask, { Watcher }, { watching.Kind(task.NewTask, NewTask) })
function texts.NewTask(value)
	--: is(value, NewTask)
	return watching.fields("NewTask", watching.field("title", watching.content_text(value.title)) .. watching.field("notes", watching.content_text(value.notes)) .. watching.field("due", watching.optional_text(texts.Due)(value.due)) .. watching.field("priority", watching.optional_text(texts.Priority)(value.priority)) .. watching.field("labels", watching.list_text(watching.quoted)(value.labels)) .. watching.field("comes_back_after", watching.optional_text(texts.ComesBack)(value.comes_back_after)))
end

function kinds.TimeUnit(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.TimeUnit, { Watcher }, { watching.Kind(task.TimeUnit, task.TimeUnit) })
function texts.TimeUnit(value)
	--: is(value, task.TimeUnit)
	return watching.quoted(value)
end

function kinds.ComesBack(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.ComesBack, { Watcher }, { watching.Kind(task.ComesBack, task.ComesBack) })
function texts.ComesBack(value)
	--: is(value, task.ComesBack)
	return watching.fields("ComesBack", watching.field("unit", texts.TimeUnit(value.unit)) .. watching.field("every", watching.number_text(value.every)))
end

function kinds.TaskAdded(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, task.TaskAdded)
		local own = { is = "added", task = kinds.Task(watcher).note(value.task) } --: is(own, TaskAdded)
		return own
	end
	--: is_function(note, { task.TaskAdded }, { TaskAdded })
	local function unwrap(value)
		--: is(value, task.TaskAdded)
		return { is = "added", task = kinds.Task(watcher).unwrap(value.task) }
	end
	--: is_function(unwrap, { task.TaskAdded }, { task.TaskAdded })
	local function wrap(value)
		--: is(value, task.TaskAdded)
		return {
			is = "added",
			task = kinds.Task(watcher).wrap(value.task),
		}
	end
	--: is_function(wrap, { task.TaskAdded }, { task.TaskAdded })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.TaskAdded, { Watcher }, { watching.Kind(task.TaskAdded, TaskAdded) })
function texts.TaskAdded(value)
	--: is(value, TaskAdded)
	return watching.fields("TaskAdded", watching.field("task", texts.Task(value.task)))
end
function walks.TaskAdded(value, visitor)
	--: is(value, TaskAdded)
	--: is(visitor, Visitor)
	walks.Task(value.task, visitor)
end

function kinds.TaskChanged(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, task.TaskChanged)
		local own = { is = "changed", task = kinds.Task(watcher).note(value.task) } --: is(own, TaskChanged)
		return own
	end
	--: is_function(note, { task.TaskChanged }, { TaskChanged })
	local function unwrap(value)
		--: is(value, task.TaskChanged)
		return { is = "changed", task = kinds.Task(watcher).unwrap(value.task) }
	end
	--: is_function(unwrap, { task.TaskChanged }, { task.TaskChanged })
	local function wrap(value)
		--: is(value, task.TaskChanged)
		return {
			is = "changed",
			task = kinds.Task(watcher).wrap(value.task),
		}
	end
	--: is_function(wrap, { task.TaskChanged }, { task.TaskChanged })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.TaskChanged, { Watcher }, { watching.Kind(task.TaskChanged, TaskChanged) })
function texts.TaskChanged(value)
	--: is(value, TaskChanged)
	return watching.fields("TaskChanged", watching.field("task", texts.Task(value.task)))
end
function walks.TaskChanged(value, visitor)
	--: is(value, TaskChanged)
	--: is(visitor, Visitor)
	walks.Task(value.task, visitor)
end

function kinds.TaskRemoved(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, task.TaskRemoved)
		local own = { is = "removed", task = kinds.Task(watcher).note(value.task) } --: is(own, TaskRemoved)
		return own
	end
	--: is_function(note, { task.TaskRemoved }, { TaskRemoved })
	local function unwrap(value)
		--: is(value, task.TaskRemoved)
		return { is = "removed", task = kinds.Task(watcher).unwrap(value.task) }
	end
	--: is_function(unwrap, { task.TaskRemoved }, { task.TaskRemoved })
	local function wrap(value)
		--: is(value, task.TaskRemoved)
		return {
			is = "removed",
			task = kinds.Task(watcher).wrap(value.task),
		}
	end
	--: is_function(wrap, { task.TaskRemoved }, { task.TaskRemoved })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.TaskRemoved, { Watcher }, { watching.Kind(task.TaskRemoved, TaskRemoved) })
function texts.TaskRemoved(value)
	--: is(value, TaskRemoved)
	return watching.fields("TaskRemoved", watching.field("task", texts.Task(value.task)))
end
function walks.TaskRemoved(value, visitor)
	--: is(value, TaskRemoved)
	--: is(visitor, Visitor)
	walks.Task(value.task, visitor)
end

function kinds.TaskHappening(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, task.TaskHappening)
		if value.is == "added" then return kinds.TaskAdded(watcher).note(value)
		elseif value.is == "changed" then return kinds.TaskChanged(watcher).note(value)
		else return kinds.TaskRemoved(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, task.TaskHappening)
		if value.is == "added" then return kinds.TaskAdded(watcher).unwrap(value)
		elseif value.is == "changed" then return kinds.TaskChanged(watcher).unwrap(value)
		else return kinds.TaskRemoved(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, task.TaskHappening)
		if value.is == "added" then return kinds.TaskAdded(watcher).wrap(value)
		elseif value.is == "changed" then return kinds.TaskChanged(watcher).wrap(value)
		else return kinds.TaskRemoved(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.TaskHappening, { Watcher }, { watching.Kind(task.TaskHappening, TaskHappening) })
function texts.TaskHappening(value)
	--: is(value, TaskHappening)
		if value.is == "added" then return texts.TaskAdded(value)
		elseif value.is == "changed" then return texts.TaskChanged(value)
		else return texts.TaskRemoved(value) end
end
function walks.TaskHappening(value, visitor)
	--: is(value, TaskHappening)
	--: is(visitor, Visitor)
		if value.is == "added" then walks.TaskAdded(value, visitor)
		elseif value.is == "changed" then walks.TaskChanged(value, visitor)
		else walks.TaskRemoved(value, visitor) end
end

function kinds.TaskList(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, task.TaskList)
		return TaskList_originals[value] or value
	end
	--: is_function(unwrap, { task.TaskList }, { task.TaskList })
	local function wrap(value)
		--: is(value, task.TaskList)
		local own_list_tasks = value.list_tasks
		local own_find_one = value.find_one
		local own_add_task = value.add_task
		local own_follow_changes = value.follow_changes
		local own_remove_with_all_tasks = value.remove_with_all_tasks
		local kept = {} --: is(kept, List(task.TaskList))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			list_tasks = watching.called(own_list_tasks, watching.with_losses(watching.list(kinds.Task(watcher))), watcher.began, function(result)
				local call = { does = "task.TaskList.list_tasks", on = on(), result = result } --: is(call, TaskList_list_tasks)
				return call
			end),
			find_one = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_find_one(watching.text.unwrap(given), own_told) end, watching.optional(kinds.Task(watcher)), watcher.began, function(result)
				local call = { does = "task.TaskList.find_one", on = on(), given = given_noted, result = result } --: is(call, TaskList_find_one)
				return call
			end)(told)
		end,
			add_task = own_add_task and function(given, told)
			local given_noted = kinds.NewTask(watcher).note(given)
			return watching.called(function(own_told) return own_add_task(kinds.NewTask(watcher).unwrap(given), own_told) end, kinds.Task(watcher), watcher.began, function(result)
				local call = { does = "task.TaskList.add_task", on = on(), given = given_noted, result = result } --: is(call, TaskList_add_task)
				return call
			end)(told)
		end or nil,
			follow_changes = own_follow_changes and watching.followed(own_follow_changes, kinds.TaskHappening(watcher), watcher.began, function(heard)
				local call = { does = "task.TaskList.follow_changes", on = on(), heard = heard } --: is(call, TaskList_follow_changes)
				return call
			end) or nil,
			remove_with_all_tasks = own_remove_with_all_tasks and watching.called(own_remove_with_all_tasks, watching.nothing, watcher.began, function(result)
				local call = { does = "task.TaskList.remove_with_all_tasks", on = on(), result = result } --: is(call, TaskList_remove_with_all_tasks)
				return call
			end) or nil,
		} --: is(wrapped, task.TaskList)
		kept[1] = wrapped
		TaskList_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { task.TaskList }, { task.TaskList })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.TaskList, { Watcher }, { watching.Kind(task.TaskList, task.TaskList) })
function texts.TaskList(value)
	--: is(value, task.TaskList)
	return watching.fields("TaskList", watching.field("name", watching.quoted(value.name)))
end
function walks.TaskList(value, visitor)
	--: is(value, task.TaskList)
	--: is(visitor, Visitor)
	local take = visitor.TaskList
	if take then take(value) end
end

function kinds.TaskAccount(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, task.TaskAccount)
		return TaskAccount_originals[value] or value
	end
	--: is_function(unwrap, { task.TaskAccount }, { task.TaskAccount })
	local function wrap(value)
		--: is(value, task.TaskAccount)
		local own_list_task_lists = value.list_task_lists
		local own_add_task_list = value.add_task_list
		local kept = {} --: is(kept, List(task.TaskAccount))
		local function on() return kept[1] or value end
		local wrapped = {
			list_task_lists = watching.called(own_list_task_lists, watching.list(kinds.TaskList(watcher)), watcher.began, function(result)
				local call = { does = "task.TaskAccount.list_task_lists", on = on(), result = result } --: is(call, TaskAccount_list_task_lists)
				return call
			end),
			add_task_list = own_add_task_list and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_add_task_list(watching.text.unwrap(given), own_told) end, kinds.TaskList(watcher), watcher.began, function(result)
				local call = { does = "task.TaskAccount.add_task_list", on = on(), given = given_noted, result = result } --: is(call, TaskAccount_add_task_list)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, task.TaskAccount)
		kept[1] = wrapped
		TaskAccount_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { task.TaskAccount }, { task.TaskAccount })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.TaskAccount, { Watcher }, { watching.Kind(task.TaskAccount, task.TaskAccount) })
function texts.TaskAccount(_)
	--: is(_, task.TaskAccount)
	return "TaskAccount"
end
function walks.TaskAccount(value, visitor)
	--: is(value, task.TaskAccount)
	--: is(visitor, Visitor)
	local take = visitor.TaskAccount
	if take then take(value) end
end

function M.Task(value, watcher)
	--: is(value, task.Task)
	--: is(watcher, Watcher)
	return kinds.Task(watcher).wrap(value)
end
--: is_function(M.Task, { task.Task, Watcher }, { task.Task })

function M.TaskList(value, watcher)
	--: is(value, task.TaskList)
	--: is(watcher, Watcher)
	return kinds.TaskList(watcher).wrap(value)
end
--: is_function(M.TaskList, { task.TaskList, Watcher }, { task.TaskList })

function M.TaskAccount(value, watcher)
	--: is(value, task.TaskAccount)
	--: is(watcher, Watcher)
	return kinds.TaskAccount(watcher).wrap(value)
end
--: is_function(M.TaskAccount, { task.TaskAccount, Watcher }, { task.TaskAccount })

function M.whole_Task(value)
	--: is(value, Task)
	return Task_whole[value]
end
--: is_function(M.whole_Task, { Task }, { Optional(task.Task) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "task.Task.finish" then
		walks.Task(call.on, visitor)
		watching.walk_result(walks.Task)(call.result, visitor)
	elseif call.does == "task.Task.reopen" then
		walks.Task(call.on, visitor)
		watching.walk_result(walks.Task)(call.result, visitor)
	elseif call.does == "task.Task.change" then
		walks.Task(call.on, visitor)
		watching.walk_result(walks.Task)(call.result, visitor)
	elseif call.does == "task.Task.add_part" then
		walks.Task(call.on, visitor)
		watching.walk_result(walks.Task)(call.result, visitor)
	elseif call.does == "task.Task.remove" then
		walks.Task(call.on, visitor)
	elseif call.does == "task.TaskList.list_tasks" then
		walks.TaskList(call.on, visitor)
		watching.walk_result(watching.walk_losses(watching.walk_list(walks.Task)))(call.result, visitor)
	elseif call.does == "task.TaskList.find_one" then
		walks.TaskList(call.on, visitor)
		watching.walk_result(watching.walk_optional(walks.Task))(call.result, visitor)
	elseif call.does == "task.TaskList.add_task" then
		walks.TaskList(call.on, visitor)
		watching.walk_result(walks.Task)(call.result, visitor)
	elseif call.does == "task.TaskList.follow_changes" then
		walks.TaskList(call.on, visitor)
		watching.walk_heard(walks.TaskHappening)(call.heard, visitor)
	elseif call.does == "task.TaskList.remove_with_all_tasks" then
		walks.TaskList(call.on, visitor)
	elseif call.does == "task.TaskAccount.list_task_lists" then
		walks.TaskAccount(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.TaskList))(call.result, visitor)
	else
		walks.TaskAccount(call.on, visitor)
		watching.walk_result(walks.TaskList)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "task.Task.finish" then
		return texts.Task(call.on) .. ": finish()" .. watching.result_text(texts.Task)(call.result)
	elseif call.does == "task.Task.reopen" then
		return texts.Task(call.on) .. ": reopen()" .. watching.result_text(texts.Task)(call.result)
	elseif call.does == "task.Task.change" then
		return texts.Task(call.on) .. ": change(" .. texts.TaskChanges(call.given) .. ")" .. watching.result_text(texts.Task)(call.result)
	elseif call.does == "task.Task.add_part" then
		return texts.Task(call.on) .. ": add_part(" .. texts.NewTask(call.given) .. ")" .. watching.result_text(texts.Task)(call.result)
	elseif call.does == "task.Task.remove" then
		return texts.Task(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "task.TaskList.list_tasks" then
		return texts.TaskList(call.on) .. ": list_tasks()" .. watching.result_text(watching.losses_text(watching.list_text(texts.Task)))(call.result)
	elseif call.does == "task.TaskList.find_one" then
		return texts.TaskList(call.on) .. ": find_one(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.optional_text(texts.Task))(call.result)
	elseif call.does == "task.TaskList.add_task" then
		return texts.TaskList(call.on) .. ": add_task(" .. texts.NewTask(call.given) .. ")" .. watching.result_text(texts.Task)(call.result)
	elseif call.does == "task.TaskList.follow_changes" then
		return texts.TaskList(call.on) .. ": follow_changes()" .. watching.heard_text(texts.TaskHappening)(call.heard)
	elseif call.does == "task.TaskList.remove_with_all_tasks" then
		return texts.TaskList(call.on) .. ": remove_with_all_tasks()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "task.TaskAccount.list_task_lists" then
		return texts.TaskAccount(call.on) .. ": list_task_lists()" .. watching.result_text(watching.list_text(texts.TaskList))(call.result)
	else
		return texts.TaskAccount(call.on) .. ": add_task_list(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.TaskList)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
