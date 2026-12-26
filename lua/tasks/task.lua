-- What is to be done: a list of tasks, wherever it is kept.
--
--   TaskAccount: list_task_lists(told), add_task_list(name, told)
--   TaskList:
--     list_tasks(told): also those that are done, in no particular order. What is part of another task is only in that one's `parts`
--     add_task(task, told). follow_changes(follower): from now on, wherever it was done
--   Task: as it was when it was told
--     due: until when, or nil. Due.is: "day": all of it is left; "time"
--     priority: nil: nobody said
--     comes_back: finish tells the Task as it is then: of one that comes back, that is the next one, which isn't done
--     parts: tasks of which it consists. That all are done doesn't make it done. add_part: nil where there can be none
--     change(changes, told), remove(told): with its parts. They fail if somebody else has changed it since
--   TaskChanges: nil: stays as it is. A text is taken away with "". is_without_due, is_without_priority: takes that away
--   NewTask: comes_back_after: so long after it was due
--   A list that can't keep something of a NewTask fails, and adds nothing.

local days = require("times.days")
local results = require("results")

local M = {}

--: local Running = results.Running
--: local Nothing = results.Nothing
--: local Day = days.Day
--: DueDay = { is = "day", day = Day }
--: DueTime = { is = "time", unix_seconds = Number, zone_name = Optional(String) }
--: Due = OneOf(DueDay, DueTime)
--: Priority = OneOf("high", "normal", "low")
--: Task = { title = results.Content(String), notes = results.Content(String), due = Optional(Due), priority = Optional(Priority), labels = List(String), is_done = Boolean, done_at_unix_seconds = Optional(Number), comes_back = Boolean, parts = List(Task), finish = Optional(Function({ results.Told(Task) }, { Running })), reopen = Optional(Function({ results.Told(Task) }, { Running })), change = Optional(Function({ TaskChanges, results.Told(Task) }, { Running })), add_part = Optional(Function({ NewTask, results.Told(Task) }, { Running })), remove = Optional(Function({ results.Told(Nothing) }, { Running })) }
--: TaskChanges = { title = Optional(results.Content(String)), notes = Optional(results.Content(String)), due = Optional(Due), is_without_due = Optional(Boolean), priority = Optional(Priority), is_without_priority = Optional(Boolean), labels = Optional(List(String)) }
--: NewTask = { title = results.Content(String), notes = results.Content(String), due = Optional(Due), priority = Optional(Priority), labels = List(String), comes_back_after = Optional(ComesBack) }
--: ComesBack = { unit = OneOf("day", "week", "month", "year"), every = Number }
--: TaskAdded = { is = "added", task = Task }
--: TaskChanged = { is = "changed", task = Task }
--: TaskRemoved = { is = "removed", task = Task }
--: TaskHappening = OneOf(TaskAdded, TaskChanged, TaskRemoved)
--: TaskList = { name = String, list_tasks = Function({ results.Told(List(Task)) }, { Running }), add_task = Optional(Function({ NewTask, results.Told(Task) }, { Running })), follow_changes = Optional(Function({ results.Follower(TaskHappening) }, { Running })), remove_with_all_tasks = Optional(Function({ results.Told(Nothing) }, { Running })) }
--: TaskAccount = { list_task_lists = Function({ results.Told(List(TaskList)) }, { Running }), add_task_list = Optional(Function({ String, results.Told(TaskList) }, { Running })) }

-- What only has a title.
function M.new(title)
	--: is(title, String)
	return { title = title, notes = "", due = nil, priority = nil, labels = {}, comes_back_after = nil }
end
--: is_function(M.new, { String }, { NewTask })

return M
