-- From lua/tasks/task.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local task = require("tasks.task")
local results = require("results")
local call_observer = require("call_observer")
local days = require("times.days")
local days_observer = require("times.days_observer")

--: Place = OneOf("NewTask.notes", "NewTask.title", "Task.notes", "Task.title", "TaskChanges.notes", "TaskChanges.title")
--: Task = { key = String, title = call_observer.ObservedContent, notes = call_observer.ObservedContent, due = Optional(task.DueDateOrTime), priority = Optional(task.Priority), labels = List(String), is_done = Boolean, done_at_unix_seconds = Optional(Number), is_recurring = Boolean, subtasks = List(Task), finish = Optional(Function({ results.ResultCallback(task.Task) }, { results.Operation })), reopen = Optional(Function({ results.ResultCallback(task.Task) }, { results.Operation })), change = Optional(Function({ task.TaskChanges, results.ResultCallback(task.Task) }, { results.Operation })), add_part = Optional(Function({ task.NewTask, results.ResultCallback(task.Task) }, { results.Operation })), remove = Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })) }
--: TaskChanges = { title = Optional(call_observer.ObservedContent), notes = Optional(call_observer.ObservedContent), due = Optional(task.DueDateOrTime), is_without_due = Optional(Boolean), priority = Optional(task.Priority), is_without_priority = Optional(Boolean), labels = Optional(List(String)) }
--: NewTask = { title = call_observer.ObservedContent, notes = call_observer.ObservedContent, due = Optional(task.DueDateOrTime), priority = Optional(task.Priority), labels = List(String), comes_back_after = Optional(task.ComesBack) }
--: TaskAdded = { discriminator = "added", task = Task }
--: TaskChanged = { discriminator = "changed", task = Task }
--: TaskRemoved = { discriminator = "removed", task = Task }
--: TaskHappening = OneOf(TaskAdded, TaskChanged, TaskRemoved)
--: Task_finish = { does = "task.Task.finish", on = Task, result = Optional(results.Result(Task)) }
--: Task_reopen = { does = "task.Task.reopen", on = Task, result = Optional(results.Result(Task)) }
--: Task_change = { does = "task.Task.change", on = Task, given = TaskChanges, result = Optional(results.Result(Task)) }
--: Task_add_part = { does = "task.Task.add_part", on = Task, given = NewTask, result = Optional(results.Result(Task)) }
--: Task_remove = { does = "task.Task.remove", on = Task, result = Optional(results.Result(results.NoValue)) }
--: TaskList_list_tasks = { does = "task.TaskList.list_tasks", on = task.TaskList, result = Optional(results.Result(call_observer.ObservedWithDataLosses(List(Task)))) }
--: TaskList_find_one = { does = "task.TaskList.find_one", on = task.TaskList, given = String, result = Optional(results.Result(Optional(Task))) }
--: TaskList_add_task = { does = "task.TaskList.add_task", on = task.TaskList, given = NewTask, result = Optional(results.Result(Task)) }
--: TaskList_subscribe_to_changes = { does = "task.TaskList.subscribe_to_changes", on = task.TaskList, heard = Optional(call_observer.SubscriptionEvent(TaskHappening)) }
--: TaskList_remove_with_all_tasks = { does = "task.TaskList.remove_with_all_tasks", on = task.TaskList, result = Optional(results.Result(results.NoValue)) }
--: TaskAccount_list_task_lists = { does = "task.TaskAccount.list_task_lists", on = task.TaskAccount, result = Optional(results.Result(List(task.TaskList))) }
--: TaskAccount_add_task_list = { does = "task.TaskAccount.add_task_list", on = task.TaskAccount, given = String, result = Optional(results.Result(task.TaskList)) }
--: Call = OneOf(Task_finish, Task_reopen, Task_change, Task_add_part, Task_remove, TaskList_list_tasks, TaskList_find_one, TaskList_add_task, TaskList_subscribe_to_changes, TaskList_remove_with_all_tasks, TaskAccount_list_task_lists, TaskAccount_add_task_list)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Task = Optional(Function({ Task }, {})), TaskList = Optional(Function({ task.TaskList }, {})), TaskAccount = Optional(Function({ task.TaskAccount }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Task_originals = weak_map() --: is(Task_originals, Map(task.Task, task.Task))
local TaskList_originals = weak_map() --: is(TaskList_originals, Map(task.TaskList, task.TaskList))
local TaskAccount_originals = weak_map() --: is(TaskAccount_originals, Map(task.TaskAccount, task.TaskAccount))
local Task_whole = weak_map() --: is(Task_whole, Map(Task, task.Task))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function days_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(days_observer.Watcher)
	return {  }
end
local function kind_days_Day(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(days.Day, days.Day))
	return days_observer.kinds.Day(days_watcher(watcher))
end

function kinds.DueDay(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(task.DueDay, task.DueDay))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.DueDay(value)
	--: is(value, task.DueDay)
	--: returns(String)
	return call_observer.format_record("DueDay", call_observer.format_field("day", days_observer.texts.Day(value.day)))
end

function kinds.DueTime(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(task.DueTime, task.DueTime))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.DueTime(value)
	--: is(value, task.DueTime)
	--: returns(String)
	return call_observer.format_record("DueTime", call_observer.format_field("unix_seconds", call_observer.text_from_number(value.unix_seconds)) .. call_observer.format_field("zone_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.zone_name)))
end

function kinds.DueDateOrTime(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(task.DueDateOrTime, task.DueDateOrTime))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.DueDateOrTime(value)
	--: is(value, task.DueDateOrTime)
	--: returns(String)
		if value.discriminator == "day" then return texts.DueDay(value)
		else return texts.DueTime(value) end
end

function kinds.Priority(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(task.Priority, task.Priority))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Priority(value)
	--: is(value, task.Priority)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Task(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(task.Task, Task))
	local function create_observed_value(value)
		--: is(value, task.Task)
		--: returns(Task)
		local own = { key = value.key, title = call_observer.create_content_wrapper(keeps(watcher, "Task.title")).create_observed_value(value.title), notes = call_observer.create_content_wrapper(keeps(watcher, "Task.notes")).create_observed_value(value.notes), due = value.due, priority = value.priority, labels = value.labels, is_done = value.is_done, done_at_unix_seconds = value.done_at_unix_seconds, is_recurring = value.is_recurring, subtasks = call_observer.create_list_wrapper(kinds.Task(watcher)).create_observed_value(value.subtasks), finish = value.finish, reopen = value.reopen, change = value.change, add_part = value.add_part, remove = value.remove } --: is(own, Task)
		if keeps(watcher, "Task.notes") and keeps(watcher, "Task.title") then Task_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, task.Task)
		--: returns(task.Task)
		return Task_originals[value] or value
	end
	local function wrap(value)
		--: is(value, task.Task)
		--: returns(task.Task)
		local own_finish = value.finish
		local own_reopen = value.reopen
		local own_change = value.change
		local own_add_part = value.add_part
		local own_remove = value.remove
		local kept = {} --: is(kept, List(task.Task))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			key = value.key,
			title = value.title,
			notes = value.notes,
			due = value.due,
			priority = value.priority,
			labels = value.labels,
			is_done = value.is_done,
			done_at_unix_seconds = value.done_at_unix_seconds,
			is_recurring = value.is_recurring,
			subtasks = call_observer.create_list_wrapper(kinds.Task(watcher)).wrap(value.subtasks),
			finish = own_finish and call_observer.wrap_async_function(own_finish, kinds.Task(watcher), watcher.began, function(result)
				local call = { does = "task.Task.finish", on = on(), result = result } --: is(call, Task_finish)
				return call
			end) or nil,
			reopen = own_reopen and call_observer.wrap_async_function(own_reopen, kinds.Task(watcher), watcher.began, function(result)
				local call = { does = "task.Task.reopen", on = on(), result = result } --: is(call, Task_reopen)
				return call
			end) or nil,
			change = own_change and function(given, told)
			local given_noted = kinds.TaskChanges(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change(kinds.TaskChanges(watcher).unwrap(given), own_told) end, kinds.Task(watcher), watcher.began, function(result)
				local call = { does = "task.Task.change", on = on(), given = given_noted, result = result } --: is(call, Task_change)
				return call
			end)(told)
		end or nil,
			add_part = own_add_part and function(given, told)
			local given_noted = kinds.NewTask(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_part(kinds.NewTask(watcher).unwrap(given), own_told) end, kinds.Task(watcher), watcher.began, function(result)
				local call = { does = "task.Task.add_part", on = on(), given = given_noted, result = result } --: is(call, Task_add_part)
				return call
			end)(told)
		end or nil,
			remove = own_remove and call_observer.wrap_async_function(own_remove, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "task.Task.remove", on = on(), result = result } --: is(call, Task_remove)
				return call
			end) or nil,
		} --: is(wrapped, task.Task)
		kept[1] = wrapped
		Task_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Task(value)
	--: is(value, Task)
	--: returns(String)
	return call_observer.format_record("Task", call_observer.format_field("key", call_observer.quote_text(value.key)) .. call_observer.format_field("title", call_observer.text_from_content(value.title)) .. call_observer.format_field("notes", call_observer.text_from_content(value.notes)) .. call_observer.format_field("due", call_observer.create_optional_formatter(texts.DueDateOrTime)(value.due)) .. call_observer.format_field("priority", call_observer.create_optional_formatter(texts.Priority)(value.priority)) .. call_observer.format_field("labels", call_observer.create_list_formatter(call_observer.quote_text)(value.labels)) .. call_observer.format_field("is_done", call_observer.text_from_boolean(value.is_done)) .. call_observer.format_field("done_at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.done_at_unix_seconds)) .. call_observer.format_field("is_recurring", call_observer.text_from_boolean(value.is_recurring)) .. call_observer.format_field("subtasks", call_observer.create_list_formatter(texts.Task)(value.subtasks)))
end
function walks.Task(value, visitor)
	--: is(value, Task)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Task
	if take then take(value) end
	call_observer.walk_list(walks.Task)(value.subtasks, visitor)
end

function kinds.TaskChanges(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(task.TaskChanges, TaskChanges))
	local function create_observed_value(value)
		--: is(value, task.TaskChanges)
		--: returns(TaskChanges)
		local own = { title = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "TaskChanges.title"))).create_observed_value(value.title), notes = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "TaskChanges.notes"))).create_observed_value(value.notes), due = value.due, is_without_due = value.is_without_due, priority = value.priority, is_without_priority = value.is_without_priority, labels = value.labels } --: is(own, TaskChanges)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TaskChanges(value)
	--: is(value, TaskChanges)
	--: returns(String)
	return call_observer.format_record("TaskChanges", call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.text_from_content)(value.title)) .. call_observer.format_field("notes", call_observer.create_optional_formatter(call_observer.text_from_content)(value.notes)) .. call_observer.format_field("due", call_observer.create_optional_formatter(texts.DueDateOrTime)(value.due)) .. call_observer.format_field("is_without_due", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_without_due)) .. call_observer.format_field("priority", call_observer.create_optional_formatter(texts.Priority)(value.priority)) .. call_observer.format_field("is_without_priority", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_without_priority)) .. call_observer.format_field("labels", call_observer.create_optional_formatter(call_observer.create_list_formatter(call_observer.quote_text))(value.labels)))
end

function kinds.NewTask(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(task.NewTask, NewTask))
	local function create_observed_value(value)
		--: is(value, task.NewTask)
		--: returns(NewTask)
		local own = { title = call_observer.create_content_wrapper(keeps(watcher, "NewTask.title")).create_observed_value(value.title), notes = call_observer.create_content_wrapper(keeps(watcher, "NewTask.notes")).create_observed_value(value.notes), due = value.due, priority = value.priority, labels = value.labels, comes_back_after = value.comes_back_after } --: is(own, NewTask)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewTask(value)
	--: is(value, NewTask)
	--: returns(String)
	return call_observer.format_record("NewTask", call_observer.format_field("title", call_observer.text_from_content(value.title)) .. call_observer.format_field("notes", call_observer.text_from_content(value.notes)) .. call_observer.format_field("due", call_observer.create_optional_formatter(texts.DueDateOrTime)(value.due)) .. call_observer.format_field("priority", call_observer.create_optional_formatter(texts.Priority)(value.priority)) .. call_observer.format_field("labels", call_observer.create_list_formatter(call_observer.quote_text)(value.labels)) .. call_observer.format_field("comes_back_after", call_observer.create_optional_formatter(texts.ComesBack)(value.comes_back_after)))
end

function kinds.TimeUnit(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(task.TimeUnit, task.TimeUnit))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.TimeUnit(value)
	--: is(value, task.TimeUnit)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.ComesBack(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(task.ComesBack, task.ComesBack))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ComesBack(value)
	--: is(value, task.ComesBack)
	--: returns(String)
	return call_observer.format_record("ComesBack", call_observer.format_field("unit", texts.TimeUnit(value.unit)) .. call_observer.format_field("every", call_observer.text_from_number(value.every)))
end

function kinds.TaskAdded(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(task.TaskAdded, TaskAdded))
	local function create_observed_value(value)
		--: is(value, task.TaskAdded)
		--: returns(TaskAdded)
		local own = { discriminator = "added", task = kinds.Task(watcher).create_observed_value(value.task) } --: is(own, TaskAdded)
		return own
	end
	local function unwrap(value)
		--: is(value, task.TaskAdded)
		--: returns(task.TaskAdded)
		return { discriminator = "added", task = kinds.Task(watcher).unwrap(value.task) }
	end
	local function wrap(value)
		--: is(value, task.TaskAdded)
		--: returns(task.TaskAdded)
		return {
			discriminator = "added",
			task = kinds.Task(watcher).wrap(value.task),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.TaskAdded(value)
	--: is(value, TaskAdded)
	--: returns(String)
	return call_observer.format_record("TaskAdded", call_observer.format_field("task", texts.Task(value.task)))
end
function walks.TaskAdded(value, visitor)
	--: is(value, TaskAdded)
	--: is(visitor, Visitor)
	--: returns()
	walks.Task(value.task, visitor)
end

function kinds.TaskChanged(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(task.TaskChanged, TaskChanged))
	local function create_observed_value(value)
		--: is(value, task.TaskChanged)
		--: returns(TaskChanged)
		local own = { discriminator = "changed", task = kinds.Task(watcher).create_observed_value(value.task) } --: is(own, TaskChanged)
		return own
	end
	local function unwrap(value)
		--: is(value, task.TaskChanged)
		--: returns(task.TaskChanged)
		return { discriminator = "changed", task = kinds.Task(watcher).unwrap(value.task) }
	end
	local function wrap(value)
		--: is(value, task.TaskChanged)
		--: returns(task.TaskChanged)
		return {
			discriminator = "changed",
			task = kinds.Task(watcher).wrap(value.task),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.TaskChanged(value)
	--: is(value, TaskChanged)
	--: returns(String)
	return call_observer.format_record("TaskChanged", call_observer.format_field("task", texts.Task(value.task)))
end
function walks.TaskChanged(value, visitor)
	--: is(value, TaskChanged)
	--: is(visitor, Visitor)
	--: returns()
	walks.Task(value.task, visitor)
end

function kinds.TaskRemoved(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(task.TaskRemoved, TaskRemoved))
	local function create_observed_value(value)
		--: is(value, task.TaskRemoved)
		--: returns(TaskRemoved)
		local own = { discriminator = "removed", task = kinds.Task(watcher).create_observed_value(value.task) } --: is(own, TaskRemoved)
		return own
	end
	local function unwrap(value)
		--: is(value, task.TaskRemoved)
		--: returns(task.TaskRemoved)
		return { discriminator = "removed", task = kinds.Task(watcher).unwrap(value.task) }
	end
	local function wrap(value)
		--: is(value, task.TaskRemoved)
		--: returns(task.TaskRemoved)
		return {
			discriminator = "removed",
			task = kinds.Task(watcher).wrap(value.task),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.TaskRemoved(value)
	--: is(value, TaskRemoved)
	--: returns(String)
	return call_observer.format_record("TaskRemoved", call_observer.format_field("task", texts.Task(value.task)))
end
function walks.TaskRemoved(value, visitor)
	--: is(value, TaskRemoved)
	--: is(visitor, Visitor)
	--: returns()
	walks.Task(value.task, visitor)
end

function kinds.TaskHappening(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(task.TaskHappening, TaskHappening))
	local function create_observed_value(value)
		--: is(value, task.TaskHappening)
		--: returns(TaskHappening)
		if value.discriminator == "added" then return kinds.TaskAdded(watcher).create_observed_value(value)
		elseif value.discriminator == "changed" then return kinds.TaskChanged(watcher).create_observed_value(value)
		else return kinds.TaskRemoved(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, task.TaskHappening)
		--: returns(task.TaskHappening)
		if value.discriminator == "added" then return kinds.TaskAdded(watcher).unwrap(value)
		elseif value.discriminator == "changed" then return kinds.TaskChanged(watcher).unwrap(value)
		else return kinds.TaskRemoved(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, task.TaskHappening)
		--: returns(task.TaskHappening)
		if value.discriminator == "added" then return kinds.TaskAdded(watcher).wrap(value)
		elseif value.discriminator == "changed" then return kinds.TaskChanged(watcher).wrap(value)
		else return kinds.TaskRemoved(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.TaskHappening(value)
	--: is(value, TaskHappening)
	--: returns(String)
		if value.discriminator == "added" then return texts.TaskAdded(value)
		elseif value.discriminator == "changed" then return texts.TaskChanged(value)
		else return texts.TaskRemoved(value) end
end
function walks.TaskHappening(value, visitor)
	--: is(value, TaskHappening)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "added" then walks.TaskAdded(value, visitor)
		elseif value.discriminator == "changed" then walks.TaskChanged(value, visitor)
		else walks.TaskRemoved(value, visitor) end
end

function kinds.TaskList(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(task.TaskList, task.TaskList))
	local function unwrap(value)
		--: is(value, task.TaskList)
		--: returns(task.TaskList)
		return TaskList_originals[value] or value
	end
	local function wrap(value)
		--: is(value, task.TaskList)
		--: returns(task.TaskList)
		local own_list_tasks = value.list_tasks
		local own_find_one = value.find_one
		local own_add_task = value.add_task
		local own_subscribe_to_changes = value.subscribe_to_changes
		local own_remove_with_all_tasks = value.remove_with_all_tasks
		local kept = {} --: is(kept, List(task.TaskList))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			list_tasks = call_observer.wrap_async_function(own_list_tasks, call_observer.create_with_data_losses_wrapper(call_observer.create_list_wrapper(kinds.Task(watcher))), watcher.began, function(result)
				local call = { does = "task.TaskList.list_tasks", on = on(), result = result } --: is(call, TaskList_list_tasks)
				return call
			end),
			find_one = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_one(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.create_optional_wrapper(kinds.Task(watcher)), watcher.began, function(result)
				local call = { does = "task.TaskList.find_one", on = on(), given = given_noted, result = result } --: is(call, TaskList_find_one)
				return call
			end)(told)
		end,
			add_task = own_add_task and function(given, told)
			local given_noted = kinds.NewTask(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_task(kinds.NewTask(watcher).unwrap(given), own_told) end, kinds.Task(watcher), watcher.began, function(result)
				local call = { does = "task.TaskList.add_task", on = on(), given = given_noted, result = result } --: is(call, TaskList_add_task)
				return call
			end)(told)
		end or nil,
			subscribe_to_changes = own_subscribe_to_changes and call_observer.wrap_subscription(own_subscribe_to_changes, kinds.TaskHappening(watcher), watcher.began, function(heard)
				local call = { does = "task.TaskList.subscribe_to_changes", on = on(), heard = heard } --: is(call, TaskList_subscribe_to_changes)
				return call
			end) or nil,
			remove_with_all_tasks = own_remove_with_all_tasks and call_observer.wrap_async_function(own_remove_with_all_tasks, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "task.TaskList.remove_with_all_tasks", on = on(), result = result } --: is(call, TaskList_remove_with_all_tasks)
				return call
			end) or nil,
		} --: is(wrapped, task.TaskList)
		kept[1] = wrapped
		TaskList_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.TaskList(value)
	--: is(value, task.TaskList)
	--: returns(String)
	return call_observer.format_record("TaskList", call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.TaskList(value, visitor)
	--: is(value, task.TaskList)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.TaskList
	if take then take(value) end
end

function kinds.TaskAccount(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(task.TaskAccount, task.TaskAccount))
	local function unwrap(value)
		--: is(value, task.TaskAccount)
		--: returns(task.TaskAccount)
		return TaskAccount_originals[value] or value
	end
	local function wrap(value)
		--: is(value, task.TaskAccount)
		--: returns(task.TaskAccount)
		local own_list_task_lists = value.list_task_lists
		local own_add_task_list = value.add_task_list
		local kept = {} --: is(kept, List(task.TaskAccount))
		local function on() return kept[1] or value end
		local wrapped = {
			list_task_lists = call_observer.wrap_async_function(own_list_task_lists, call_observer.create_list_wrapper(kinds.TaskList(watcher)), watcher.began, function(result)
				local call = { does = "task.TaskAccount.list_task_lists", on = on(), result = result } --: is(call, TaskAccount_list_task_lists)
				return call
			end),
			add_task_list = own_add_task_list and function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_task_list(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.TaskList(watcher), watcher.began, function(result)
				local call = { does = "task.TaskAccount.add_task_list", on = on(), given = given_noted, result = result } --: is(call, TaskAccount_add_task_list)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, task.TaskAccount)
		kept[1] = wrapped
		TaskAccount_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.TaskAccount(_)
	--: is(_, task.TaskAccount)
	--: returns(String)
	return "TaskAccount"
end
function walks.TaskAccount(value, visitor)
	--: is(value, task.TaskAccount)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.TaskAccount
	if take then take(value) end
end

function M.Task(value, watcher)
	--: is(value, task.Task)
	--: is(watcher, Watcher)
	--: returns(task.Task)
	return kinds.Task(watcher).wrap(value)
end

function M.TaskList(value, watcher)
	--: is(value, task.TaskList)
	--: is(watcher, Watcher)
	--: returns(task.TaskList)
	return kinds.TaskList(watcher).wrap(value)
end

function M.TaskAccount(value, watcher)
	--: is(value, task.TaskAccount)
	--: is(watcher, Watcher)
	--: returns(task.TaskAccount)
	return kinds.TaskAccount(watcher).wrap(value)
end

function M.whole_Task(value)
	--: is(value, Task)
	--: returns(Optional(task.Task))
	return Task_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "task.Task.finish" then
		walks.Task(call.on, visitor)
		call_observer.walk_result(walks.Task)(call.result, visitor)
	elseif call.does == "task.Task.reopen" then
		walks.Task(call.on, visitor)
		call_observer.walk_result(walks.Task)(call.result, visitor)
	elseif call.does == "task.Task.change" then
		walks.Task(call.on, visitor)
		call_observer.walk_result(walks.Task)(call.result, visitor)
	elseif call.does == "task.Task.add_part" then
		walks.Task(call.on, visitor)
		call_observer.walk_result(walks.Task)(call.result, visitor)
	elseif call.does == "task.Task.remove" then
		walks.Task(call.on, visitor)
	elseif call.does == "task.TaskList.list_tasks" then
		walks.TaskList(call.on, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(call_observer.walk_list(walks.Task)))(call.result, visitor)
	elseif call.does == "task.TaskList.find_one" then
		walks.TaskList(call.on, visitor)
		call_observer.walk_result(call_observer.walk_optional(walks.Task))(call.result, visitor)
	elseif call.does == "task.TaskList.add_task" then
		walks.TaskList(call.on, visitor)
		call_observer.walk_result(walks.Task)(call.result, visitor)
	elseif call.does == "task.TaskList.subscribe_to_changes" then
		walks.TaskList(call.on, visitor)
		call_observer.walk_subscription_event(walks.TaskHappening)(call.heard, visitor)
	elseif call.does == "task.TaskList.remove_with_all_tasks" then
		walks.TaskList(call.on, visitor)
	elseif call.does == "task.TaskAccount.list_task_lists" then
		walks.TaskAccount(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.TaskList))(call.result, visitor)
	else
		walks.TaskAccount(call.on, visitor)
		call_observer.walk_result(walks.TaskList)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "task.Task.finish" then
		return texts.Task(call.on) .. ": finish()" .. call_observer.create_result_formatter(texts.Task)(call.result)
	elseif call.does == "task.Task.reopen" then
		return texts.Task(call.on) .. ": reopen()" .. call_observer.create_result_formatter(texts.Task)(call.result)
	elseif call.does == "task.Task.change" then
		return texts.Task(call.on) .. ": change(" .. texts.TaskChanges(call.given) .. ")" .. call_observer.create_result_formatter(texts.Task)(call.result)
	elseif call.does == "task.Task.add_part" then
		return texts.Task(call.on) .. ": add_part(" .. texts.NewTask(call.given) .. ")" .. call_observer.create_result_formatter(texts.Task)(call.result)
	elseif call.does == "task.Task.remove" then
		return texts.Task(call.on) .. ": remove()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "task.TaskList.list_tasks" then
		return texts.TaskList(call.on) .. ": list_tasks()" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(call_observer.create_list_formatter(texts.Task)))(call.result)
	elseif call.does == "task.TaskList.find_one" then
		return texts.TaskList(call.on) .. ": find_one(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(texts.Task))(call.result)
	elseif call.does == "task.TaskList.add_task" then
		return texts.TaskList(call.on) .. ": add_task(" .. texts.NewTask(call.given) .. ")" .. call_observer.create_result_formatter(texts.Task)(call.result)
	elseif call.does == "task.TaskList.subscribe_to_changes" then
		return texts.TaskList(call.on) .. ": subscribe_to_changes()" .. call_observer.create_subscription_event_formatter(texts.TaskHappening)(call.heard)
	elseif call.does == "task.TaskList.remove_with_all_tasks" then
		return texts.TaskList(call.on) .. ": remove_with_all_tasks()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "task.TaskAccount.list_task_lists" then
		return texts.TaskAccount(call.on) .. ": list_task_lists()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.TaskList))(call.result)
	else
		return texts.TaskAccount(call.on) .. ": add_task_list(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.TaskList)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
