-- A language server that is made up for lua/everything_tests/by_hand/writing_test.lua and language_servers_test.lua. Whatever stands as "wrong" in a text is a problem.
--
--   late_language_server.lua how [probe]
--     how: "tells": it says by itself what is wrong, without the version. "tells versions": with it. "is asked": only when asked
--
-- It's as late as the protocol lets it be: what it says about a text, and what it answers if "slow" stands in that text, comes only after the next message that opens or changes one, and is still about the old text.
--     Or it misbehaves. "ends": at once. "ends later": once a text is open. "silent": never says anything. "mute": says what it can do, and never answers after that. "deaf": the same, and doesn't read any more
--       "garbage": what it writes has no messages in it, without an end. "invalid": a message that isn't JSON. "endless": a message that says it's longer than anything can be
--       "odd": answers with values of the wrong kinds, and with places that aren't there. "refuses": answers everything with an error
-- What it's asked in a text with "reach" is answered with what it can get at: whether it can read the file `probe`, and what networks there are.
local how, probe = ...
local texts, late = {}, {}

local function send(body) io.write("Content-Length: ", #body, "\r\n\r\n", body) io.flush() end
local function quoted(text) return '"' .. text:gsub('[%c"\\]', function(sign) return ("\\u%04x"):format(sign:byte()) end) .. '"' end
local function range(from, to) return ('{"start":{"line":0,"character":%d},"end":{"line":0,"character":%d}}'):format(from, to) end
local function places(text, make)
	local all, at = {}, 1
	while true do
		local from, to = text:find("wrong", at, true)
		if not from then return "[" .. table.concat(all, ",") .. "]" end
		all[#all + 1], at = make(range(from - 1, to)), to + 1
	end
end
local function problems(text) return places(text, function(where) return '{"message":"it is wrong","range":' .. where .. "}" end) end
local function publish(uri, version, text)
	send('{"jsonrpc":"2.0","method":"textDocument/publishDiagnostics","params":{"uri":"' .. uri .. '",' .. (how == "tells versions" and '"version":' .. version .. "," or "") .. '"diagnostics":' .. problems(text) .. "}}")
end
local function reached()
	local file = io.open(probe or "", "rb")
	local devices = {}
	for name in io.open("/proc/net/dev", "rb"):read("*a"):gmatch("([%w_.-]+):") do devices[#devices + 1] = name end
	return (file and "file " or "no file ") .. table.concat(devices, " ")
end

local ANSWERS = {
	["textDocument/diagnostic"] = function(_, text) return '{"kind":"full","items":' .. problems(text) .. "}" end,
	["textDocument/hover"] = function(_, text) return '{"contents":' .. quoted(text:find("reach", 1, true) and reached() or text) .. "}" end,
	["textDocument/completion"] = function(_, text) return '[{"label":' .. quoted(text) .. "}]" end,
	["textDocument/definition"] = function(uri, text) return places(text, function(where) return '{"uri":"' .. uri .. '","range":' .. where .. "}" end) end,
	-- In all texts that are open.
	["textDocument/references"] = function()
		local all = {}
		for uri, one in pairs(texts) do
			local inner = places(one.text, function(where) return '{"uri":"' .. uri .. '","range":' .. where .. "}" end):sub(2, -2)
			if inner ~= "" then all[#all + 1] = inner end
		end
		return "[" .. table.concat(all, ",") .. "]"
	end,
	["textDocument/rename"] = function()
		local all = {}
		for uri, one in pairs(texts) do
			all[#all + 1] = '{"textDocument":{"uri":"' .. uri .. '","version":' .. one.version .. '},"edits":' .. places(one.text, function(where) return '{"newText":"right","range":' .. where .. "}" end) .. "}"
		end
		return '{"documentChanges":[' .. table.concat(all, ",") .. "]}"
	end,
	["textDocument/codeAction"] = function(uri, text) return '[{"title":"mend it","edit":{"changes":{"' .. uri .. '":' .. places(text, function(where) return '{"newText":"right","range":' .. where .. "}" end) .. "}}}]" end,
}

local ODD = { "7", '"text"', "[[1],null,{}]", '{"uri":5,"range":[]}', '[{"uri":"file:///etc/passwd"},{"uri":"nothing"}]', '[{"uri":"%s","range":{"start":{"line":-4,"character":1e300},"end":{"line":99999999,"character":-1}}}]', "true" }
local asked = 0
if how == "ends" then os.exit(3) end
if how == "garbage" then while io.write(("no message "):rep(1000)) do end end
-- Whether it has dealt with this message in its own way.
local function misbehaves(method, id, uri)
	if how == "silent" then return true end
	if method == "initialize" then return false end
	if how == "deaf" then while true do end end
	if how == "mute" then return true end
	if method == "textDocument/didOpen" then
		if how == "ends later" then os.exit(1) end
		if how == "invalid" then send('{"jsonrpc":"2.0",,,') end
		if how == "endless" then
			io.write("Content-Length: 99999999999999\r\n\r\n")
			while io.write(("x"):rep(65536)) do end
		end
	end
	if how == "refuses" and id then
		send('{"jsonrpc":"2.0","id":' .. id .. ',"error":{"code":-32603,"message":"the text of the file"}}')
		return true
	end
	if how ~= "odd" then return false end
	if id then
		asked = asked + 1
		send('{"jsonrpc":"2.0","id":' .. id .. ',"result":' .. ODD[asked % #ODD + 1]:gsub("%%s", function() return uri or "" end) .. "}")
	elseif uri then
		send('{"jsonrpc":"2.0","method":"textDocument/publishDiagnostics","params":{"uri":"' .. uri .. '","diagnostics":[4,{"message":[],"range":7},{"range":{"start":{"line":-3,"character":-3},"end":{"line":1e18,"character":1e18}},"severity":"x"}]}}')
		send('{"jsonrpc":"2.0","method":4,"params":[]}')
		send('{"jsonrpc":"2.0","id":99999,"result":{}}')
		send("[]")
	end
	return true
end

while true do
	local length
	while true do
		local line = io.read("*l")
		if not line then return end
		if line:gsub("\r", "") == "" then break end
		length = line:match("^Content%-Length: (%d+)") or length
	end
	local message = io.read(tonumber(length))
	local method, id = message:match('"method":"([^"]*)"'), message:match('"id":(%d+)')
	local uri = message:match('"textDocument":{[^}]*"uri":"([^"]*)"')
	if misbehaves(method, id, uri) then
	elseif method == "initialize" then
		send('{"jsonrpc":"2.0","id":' .. id .. ',"result":{"capabilities":{"hoverProvider":true,"completionProvider":{},"definitionProvider":true,"referencesProvider":true,"renameProvider":true,"codeActionProvider":true' ..
			(how == "is asked" and ',"diagnosticProvider":{}' or "") .. "}}}")
	elseif method == "textDocument/didOpen" or method == "textDocument/didChange" then
		local all, before = late, texts[uri]
		late = {}
		local text, version = message:match('"text":"([^"]*)"'), tonumber(message:match('"version":(%d+)'))
		texts[uri] = { text = text, version = version }
		if how ~= "is asked" and before then publish(uri, before.version, before.text) end
		for _, one in ipairs(all) do send(one) end
		-- One without versions leaves it at that for now, as if it was still busy with the new one.
		if how == "tells versions" or how == "tells" and not before then publish(uri, version, text) end
	elseif method == "textDocument/didClose" then
		-- What it said last comes once more with the next opening.
		texts[uri].is_closed = true
	elseif ANSWERS[method] then
		local own = texts[uri]
		local answer = '{"jsonrpc":"2.0","id":' .. id .. ',"result":' .. ANSWERS[method](uri, own.text) .. "}"
		if own.text:find("slow", 1, true) then late[#late + 1] = answer else send(answer) end
	end
end
