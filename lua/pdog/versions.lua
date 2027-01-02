-- Whether the program was updated while it runs, and starting it again. Only where it runs from a copy of its files (bin/pdog).
--
--   versions.new(options) -> pdog.program's Versions and finish(), or nil if it doesn't run from a copy
--     source: the original, which is what gets updated. root: the copy. id_path: a file for the answer of `bin/pdog --files-id`
--     execute(command): runs a line of the shell. own_state: the state folder that it was started with, or nil
--   finish(): to be called last, when another instance could start
local M = {}

local AGAIN_MS, ANSWER_MS = 60000, 1500

local function quoted(text)
	--: is(text, String)
	--: returns(String)
	return "'" .. text:gsub("'", "'\\''") .. "'"
end

local Files = {} --: is_interface(Files)
function Files.realpath(file_path)
	--: is(file_path, String)
	--: returns(Optional(String), Optional(String))
end
function Files.read_file(file_path)
	--: is(file_path, String)
	--: returns(Optional(String), Optional(String))
end

--: Options = { source = String, root = String, id_path = String, own_state = Optional(String), files = Files, execute = Function({ String }, {}), wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }) }
--: is_data_type(Options)
--: Versions = { check = Function({ Function({}, {}) }, {}), restart = Function({}, {}), finish = Function({}, {}) }

function M.new(o)
	--: is(o, Options)
	--: returns(Optional(Versions))
	if o.source == o.root then return nil end
	local own_id = (o.files.realpath(o.root) or o.root):match("([^/]+)/*$")
	local command, asked_at, is_restarting = o.source .. "/bin/pdog", nil, false --: is(asked_at, Optional(Number))
	return { check = function(told)
		local now = o.now_ms()
		if asked_at and now - asked_at < AGAIN_MS then return end
		asked_at = now
		-- In the background, as it looks at all files of the program. An old answer isn't to be taken for this one.
		o.execute(": > " .. quoted(o.id_path) .. "; " .. quoted(command) .. " --files-id=" .. quoted(o.id_path) .. " </dev/null >/dev/null 2>&1 &")
		o.wake(function()
			local id = o.files.read_file(o.id_path)
			if id and id ~= "" and id ~= own_id then told() end
		end, now + ANSWER_MS)
	end, restart = function() is_restarting = true end, finish = function()
		if not is_restarting then return end
		local state = o.own_state and " " .. quoted("state=" .. o.own_state) or ""
		-- A second instance would only call this one, so it waits for this one's end. In a session of its own, so that it doesn't end with the terminal.
		local start = "tail --pid=\"$1\" -s 0.05 -f /dev/null; exec " .. quoted(command) .. state
		o.execute("setsid -f sh -c " .. quoted(start) .. " sh $PPID </dev/null >/dev/null 2>&1")
	end }
end

return M
