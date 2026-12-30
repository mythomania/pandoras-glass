-- A file shown by a pages.viewing: read, and read again whenever it changes. The reader stays where they were, as viewing:show does that.
--
--   following.new(options) -> Following. options: folder, name: which file. read(content, told): what to show of it: following.html() or following.document(reader, format).
--     most_bytes: a larger one isn't read, as somebody could send one that takes all memory: a page takes about a hundred times its size
--   following.changes: "" when one of these can be another. following:trouble() -> why it isn't shown, or isn't the newest, or nil. following:losses() -> what of the file the reader left out
--   following:close()
--   following.beside(tools, folder, most_bytes) -> a pages.viewing Load: only what lies in the same folder as the document, or in those in it. Neither "../" nor "/" lead anywhere, and links aren't followed.
--     Nothing comes from the network
local changes = require("things.changes")
local documents = require("documents.document")
local files = require("files.file")
local folders = require("folders.folder")
local html = require("pages.html")
local outside = require("pages.outside")
local results = require("results")
local viewings = require("pages.viewing")

local M = {}

--: Read = { source = viewings.Source, losses = List(results.Loss) }
--: Reading = Function({ results.Content(String), results.Told(Read) }, { results.Running })
--: Options = { tools = results.Tools, folder = folders.Folder, name = String, read = Reading, viewing = viewings.Viewing, most_bytes = Number }

-- An editor writes in several steps; so long after the last one it is read (ms).
local QUIET_MS = 50

local Following = {}
Following.__index = Following

function M.html(tools)
	--: is(tools, results.Tools)
	--: returns(Reading)
	return function(content, told)
		--: is(content, String); is(told, results.Told(Read))
		local text, why = html.decoded(content, nil)
		if not text then return results.later(tools, told, results.failed(why or "its character encoding is unknown")) end
		local read = { source = { is = "page", html = text }, losses = {} }
		--: is(read, Read)
		return results.later(tools, told, results.done(read))
	end
end

function M.document(reader, format)
	--: is(reader, documents.Reader); is(format, documents.Format)
	--: returns(Reading)
	return function(content, told)
		--: is(content, String); is(told, results.Told(Read))
		return reader.read({ content = content, format = format }, function(result)
			--: is(result, results.Result(results.WithLosses(documents.Document)))
			if result.is ~= "done" then return told(result) end
			local read = { source = { is = "document", document = result.value.value }, losses = result.value.losses }
			--: is(read, Read)
			told(results.done(read))
		end)
	end
end

-- The content, unless there is more of it. One byte more is asked for, as not every file says how large it is.
local function read_at_most(file, most_bytes, told)
	--: is(file, files.File); is(most_bytes, Number); is(told, results.Told(results.Content(String)))
	--: returns(results.Running)
	return file.read_part({ from_byte = 0, count_bytes = most_bytes + 1 }, function(result)
		--: is(result, results.Result(results.Content(String)))
		if result.is == "done" then if #result.value > most_bytes then return told(results.failed("it's too large to show")) end else end
		told(result)
	end)
end

local function read(self)
	--: is(self, Following)
	--: returns()
	local options = self.options
	self.is_due = false
	if self.running then
		-- What is on its way may be older already.
		self.is_due = true
		return
	end
	local steps = results.steps()
	self.running = steps.running
	local function ended(why)
		--: is(why, Optional(String))
		--: returns()
		self.running = nil
		if self.is_closed then return end
		if self.is_due then return read(self) end
		if self.why ~= why then
			self.why = why
			self.changes:wrote("")
		end
	end
	steps.now(folders.find(options.folder, options.name, function(found)
		--: is(found, results.Result(folders.Entry))
		if found.is ~= "done" then return ended(results.why(found)) end
		local entry = found.value
		if entry.is ~= "file" then return ended(options.name .. " isn't a file") end
		if self.is_closed then return ended(nil) end
		steps.now(read_at_most(entry.file, options.most_bytes, function(result)
			--: is(result, results.Result(results.Content(String)))
			if result.is ~= "done" then return ended(results.why(result)) end
			if self.is_closed or self.is_due or result.value == self.content then return ended(nil) end
			local content = result.value
			steps.now(options.read(content, function(made)
				--: is(made, results.Result(Read))
				if made.is ~= "done" then return ended(results.why(made)) end
				if self.is_closed then return ended(nil) end
				local is_newer = self.content ~= nil
				self.content, self.lost = content, made.value.losses
				options.viewing:show(made.value.source, is_newer)
				self.changes:wrote("")
				ended(nil)
			end))
		end))
	end))
end

function M.new(options)
	--: is(options, Options)
	--: returns(Following)
	local self = setmetatable({ options = options, changes = changes.new(), running = nil, following = nil, is_due = false, is_closed = false, content = nil, why = nil, lost = {}, asked = 0 }, Following)
	--: is(self.running, Optional(results.Running)); is(self.following, Optional(results.Running)); is(self.content, Optional(String)); is(self.why, Optional(String)); is(self.lost, List(results.Loss))
	local function soon()
		self.asked = self.asked + 1
		local own = self.asked
		options.tools.wake(function() if own == self.asked and not self.is_closed then read(self) end end, options.tools.now_ms() + QUIET_MS)
	end
	local follow = options.folder.follow_changes
	if follow then
		self.following = follow({ started = function() soon() end, interrupted = function() end, heard = function(name)
			--: is(name, String)
			if name == options.name then soon() end
		end })
	end
	read(self)
	return self
end

function Following:trouble()
	self.changes:read("")
	return self.why
end

function Following:losses()
	--: returns(List(results.Loss))
	self.changes:read("")
	return self.lost
end

function Following:close()
	self.is_closed = true
	local running, following = self.running, self.following
	if following then following.stop() end
	if running then running.stop() end
end

function M.beside(tools, folder, most_bytes)
	--: is(tools, results.Tools); is(folder, folders.Folder); is(most_bytes, Number)
	--: returns(viewings.Load)
	return function(wanted, told)
		--: is(wanted, outside.Wanted); is(told, results.Told(results.Content(String)))
		local function never(why)
			--: is(why, String)
			--: returns(results.Running)
			return results.later(tools, told, results.failed(why))
		end
		local address = wanted.address:gsub("[?#].*$", "")
		if address:find("^[%w+.-]+:") or address:find("^[/\\]") then return never(wanted.address .. " isn't in the document's folder") end
		address = address:gsub("%%(%x%x)", function(digits)
			--: is(digits, String)
			return string.char(tonumber(digits, 16) or 0)
		end)
		local names = {}
		--: is(names, List(String))
		for name in address:gmatch("[^/]+") do
			if name ~= "." then
				if folders.problem_of_name(name) or name:find("\\", 1, true) then return never(wanted.address .. " isn't in the document's folder") end
				names[#names + 1] = name
			end
		end
		if #names == 0 then return never("nothing was found at this address") end
		local steps = results.steps()
		local function go(place, i)
			--: is(place, folders.Folder); is(i, Number)
			--: returns()
			steps.now(folders.find(place, names[i] or "", function(found)
				--: is(found, results.Result(folders.Entry))
				if found.is ~= "done" then return told(found) end
				local entry = found.value
				if entry.is == "folder" and i < #names then return go(entry, i + 1) end
				if entry.is ~= "file" or i < #names then return told(results.failed(wanted.address .. " isn't a file")) end
				steps.now(read_at_most(entry.file, most_bytes, told))
			end))
		end
		go(folder, 1)
		return steps.running
	end
end

return M
