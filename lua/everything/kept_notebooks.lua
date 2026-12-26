-- The notebooks that the sources of the search window ask (everything.notes_source, everything.task_source): each is opened once and kept, so that two sources don't load one folder twice.
--
--   kept_notebooks(open_notebook) -> with
--     open_notebook(path, name, told): tells the Notebook of that folder. Called once for each path, when it's first asked for
--     with(folder, go_on): go_on(notebook), or go_on(nil, why) if it can't be opened; at once if that's known already
local notebooks = require("notes.notebook")
local results = require("results")

--: Folder = { path = String, name = String }
--: GoOn = Function({ Optional(notebooks.Notebook), Optional(String) }, {})
--: With = Function({ Folder, GoOn }, {})

return function(open_notebook)
	--: is(open_notebook, Function({ String, String, results.Told(notebooks.Notebook) }, { results.Running }))
	local known, whys, waiting = {}, {}, {}
	--: is(known, Map(String, notebooks.Notebook)); is(whys, Map(String, String)); is(waiting, Map(String, List(GoOn)))
	local function with(folder, go_on)
		--: is(folder, Folder); is(go_on, GoOn)
		local path = folder.path
		if known[path] or whys[path] then return go_on(known[path], whys[path]) end
		local queue = waiting[path]
		if queue then
			queue[#queue + 1] = go_on
			return
		end
		waiting[path] = { go_on }
		open_notebook(path, folder.name, function(opened)
			if opened.is == "done" then known[path] = opened.value else whys[path] = results.why(opened) end
			local some = waiting[path] or {}
			waiting[path] = nil
			for _, one in ipairs(some) do one(known[path], whys[path]) end
		end)
	end
	--: is(with, With)
	return with
end
