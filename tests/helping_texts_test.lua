-- Help with the texts of other devices, and that such a text can't have anything read on this computer.
local device_helpers = require("everything.device_helpers")
local helping_texts = require("everything.helping_texts")
local settings = require("data.schema_settings")
local support = ...

local eq = support.eq
local T = {}

local SCHEMA = '{ "type": "object", "properties": { "color": { "enum": ["red", "green"], "description": "A **color**" }, "count": { "type": "number" } } }'

-- A function that asks a TextHelping and returns the answer, and which schemas were asked for.
local function made(own)
	local waiting, asked = {}, {}
	local tools = { now_ms = support.now_ms, wake = function(act, at) waiting[act] = at end }
	local texts = helping_texts(device_helpers(tools, { settings = function() return own end, list = function() return nil end, kept = function(address)
		asked[#asked + 1] = address
		return address == "https://example.com/s.json" and SCHEMA or nil
	end }), tools)
	local function answer(name, what)
		local got
		texts[name](what, function(result) got = result end)
		for _ = 1, 10000 do
			if got then break end
			for act, at in pairs(waiting) do
				if at <= support.now_ms() then
					waiting[act] = nil
					act()
					break
				end
			end
		end
		return assert(got, "no answer")
	end
	return answer, asked
end

function T.problems_fixes_suggestions_and_explanations()
	local answer = made(settings.none())
	local text = '{\n  "$schema": "https://example.com/s.json",\n  "color": "blue",\n  "count": 1\n}\n'
	local found = answer("list_problems", { name = "a.json", text = text })
	eq(found.is, "done")
	eq(#found.value.problems, 1)
	local one = found.value.problems[1]
	eq(text:sub(one.from_byte + 1, one.to_byte), '"blue"')
	local fixes = answer("list_fixes", { name = "a.json", text = text, at_byte = one.from_byte }).value.choices
	eq(#fixes, 2)
	eq(fixes[1].changes[1].text, '"red"')
	local said = {}
	for _, part in ipairs(answer("explain", { name = "a.json", text = text, at_byte = text:find("color", 1, true) }).value.about) do
		for _, run in ipairs(part.runs) do said[#said + 1] = run.how .. ":" .. run.text end
	end
	eq(table.concat(said, "|"):find("plain:A |strong:color", 1, true) ~= nil, true)
	local open = '{\n  "$schema": "https://example.com/s.json",\n  "c\n}\n'
	local labels = {}
	for i, choice in ipairs(answer("complete", { name = "a.json", text = open, at_byte = open:find('"c\n', 1, true) + 1 }).value.choices) do labels[i] = choice.label end
	table.sort(labels)
	eq(table.concat(labels, " "), "color count")
end

function T.schemas_on_this_computer_are_not_used()
	local own = settings.none()
	own.files[1] = { pattern = "a.json", address = "/home/me/private.json" }
	local answer, asked = made(own)
	for _, address in ipairs({ "./s.json", "../../s.json", "/etc/passwd", "~/s.json", "file:///etc/passwd", "http://localhost/s.json", "http://192.168.0.1/s.json" }) do
		eq(#answer("list_problems", { name = "a.json", text = ('{ "$schema": "%s", "color": "blue" }'):format(address) }).value.problems, 0)
	end
	eq(#answer("list_problems", { name = "a.json", text = '{ "color": "blue" }' }).value.problems, 0)
	eq(#asked, 0)
end

function T.unknown_and_large_ones_are_refused()
	local answer = made(settings.none())
	eq(answer("list_problems", { name = "a.unknown", text = "" }).is, "failed")
	eq(answer("list_problems", { name = "a.json", text = (" "):rep(2 ^ 20 + 1) }).is, "failed")
end

return T
