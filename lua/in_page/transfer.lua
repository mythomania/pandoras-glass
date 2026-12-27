-- What a browser gives when something is pasted, dropped or picked, as a Given of window.selections, and the files of this device among that.
--
--   transfer.FILES: the type under which browsers say that there are files
--   transfer.given_of(browser, data, event) -> a Given. event: of the drag; its keys, and the effect that the browser shows at the pointer. It has to be called while the event is handled, as the browser gives nothing afterwards. While something is only dragged
--     over, just its types are known
--   transfer.pick(browser, take): the person picks files of this device: take(a Given)
--   transfer.files_of(given) -> what came with it from this device, each a Came. file: of the browser. is_bare: only bytes are on the clipboard, which the browser gives the name "image.png". list(told): for a folder: told(what is in it), or told(nil, why)
local browsers = require("web.browser")
local selections = require("window.selections")
local weak = require("web.weak")

local M = {}

--: local Entry = browsers.FileSystemEntry
--: local Given = selections.Given
--: Listed = Function({ Optional(List(Came)), String }, {})
--: Came = { name = String, file = Optional(browsers.File), list = Optional(Function({ Listed }, {})), is_bare = Boolean }

local FILES = "Files"
-- What was made when it was pasted, and is no file, is this new at most.
local JUST_NOW_MS = 60000
M.FILES = FILES

local came = weak.create() --: is(came, weak.Weak(Given, List(Came)))
function M.files_of(given)
	--: is(given, Given)
	return came.get(given) or {}
end
--: is_function(M.files_of, { Given }, { List(Came) })

-- Tells all of them at once, as files, once each has said what it is.
local list_of = function(_, _) end --: is(list_of, Function({ Entry, Listed }, {}))
local function folder_of(entry)
	--: is(entry, Entry)
	return { name = entry.name, file = nil, list = function(told) list_of(entry, told) end, is_bare = false }
end
--: is_function(folder_of, { Entry }, { Came })
list_of = function(entry, told)
	local reader, all = entry.createReader(), {} --: is(all, List(Came))
	local more = function() end --: is(more, Function({}, {}))
	local function failed(trouble)
		--: is(trouble, browsers.Error)
		told(nil, trouble.message)
	end
	local function add(some, i)
		--: is(some, List(Entry)); is(i, Number)
		local one = some[i]
		if not one then return more() end
		if one.isDirectory then
			all[#all + 1] = folder_of(one)
			add(some, i + 1)
		else
			one.file(function(file)
				all[#all + 1] = { name = one.name, file = file, list = nil, is_bare = false }
				add(some, i + 1)
			end, failed)
		end
	end
	-- Chrome gives at most 100 at a time, and none at the end.
	more = function()
		reader.readEntries(function(some)
			if #some == 0 then told(all, "") else add(some, 1) end
		end, failed)
	end
	more()
end

local function nothing() end

function M.pick(browser, take)
	--: is(browser, browsers.Window); is(take, Function({ Given }, {}))
	local node = browser.document.createElement("input")
	node.setAttribute("type", "file")
	node.setAttribute("multiple", "")
	node.listen.change(function()
		local input = browser.HTMLInputElement.of(node)
		local files, all = input and input.files, {} --: is(all, List(Came))
		if not files then return end
		for i = 0, files.length - 1 do
			local file = files.item(i)
			if file then all[#all + 1] = { name = file.name, file = file, list = nil, is_bare = false } end
		end
		local given = { types = { [FILES] = true }, read = function(_, told) told(nil) end, take = nothing, done = nothing } --: is(given, Given)
		came.set(given, all)
		take(given)
	end, {})
	node.click()
end
--: is_function(M.pick, { browsers.Window, Function({ Given }, {}) }, {})

function M.given_of(browser, data, event)
	--: is(browser, browsers.Window); is(data, browsers.DataTransfer); is(event, Optional(browsers.DragEvent))
	local types, texts, files = {}, {}, {} --: is(types, Map(String, Boolean)); is(texts, Map(String, String)); is(files, List(Came))
	for _, mime in ipairs(data.types) do
		types[mime] = true
		if mime ~= FILES then texts[mime] = data.getData(mime) end
	end
	for _, item in ipairs(data.items) do
		if item.kind == "file" then
			local entry, file = item.webkitGetAsEntry(), item.getAsFile()
			if entry and entry.isDirectory then files[#files + 1] = folder_of(entry) elseif file then files[#files + 1] = { name = file.name, file = file, list = nil, is_bare = not event and file.name:find("^image%.%w+$") ~= nil and browser.Date.new().getTime() - file.lastModified < JUST_NOW_MS } end
		end
	end
	local given = { types = types, read = function(mime, told) told(texts[mime]) end, take = nothing, done = nothing, keys = event and function() return { ctrl = event.ctrlKey, shift = event.shiftKey, alt = event.altKey } end or nil, shows = event and function(verb)
		if verb == "copy" or verb == "move" or verb == "link" then data.dropEffect = verb end
	end or nil } --: is(given, Given)
	came.set(given, files)
	return given
end
--: is_function(M.given_of, { browsers.Window, browsers.DataTransfer, Optional(browsers.DragEvent) }, { Given })

return M
