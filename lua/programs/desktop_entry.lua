-- Reading one .desktop file (Desktop Entry Specification 1.5), for whoever lists the programs or the games of a desktop's menu.
--
--   desktop_entry.read(text) -> the keys of its group "Desktop Entry", with escapes resolved. Names in a language are keys of their own: "Name[de]"
--   desktop_entry.words(exec) -> the words of an Exec key without its field codes, as no file is given (section "The Exec key"); nil if a quote isn't closed
local M = {}

local ESCAPES = { s = " ", n = "\n", t = "\t", r = "\r", ["\\"] = "\\" }
--: is(ESCAPES, Map(String, String))

function M.read(text)
	--: is(text, String)
	local all, is_own = {}, false
	--: is(all, Map(String, String))
	for line in text:gmatch("[^\r\n]+") do
		local group = line:match("^%[(.*)%]%s*$")
		if group then is_own = group == "Desktop Entry"
		elseif is_own and not line:find("^%s*#") then
			local key, value = line:match("^([%w@_.%[%]-]+)%s*=%s*(.-)%s*$")
			if key and value then all[key] = value:gsub("\\(.)", ESCAPES) end
		end
	end
	return all
end
--: is_function(M.read, { String }, { Map(String, String) })

-- The words of Exec, without its field codes, as no file is given (section "The Exec key").
function M.words(exec)
	--: is(exec, String)
	local all, word, is_quoted, at = {}, nil, false, 1
	--: is(all, List(String)); is(word, Optional(String))
	while at <= #exec do
		local sign = exec:sub(at, at)
		if is_quoted then
			if sign == '"' then is_quoted = false
			elseif sign == "\\" then
				at = at + 1
				word = (word or "") .. exec:sub(at, at)
			else word = (word or "") .. sign end
		elseif sign == '"' then word, is_quoted = word or "", true
		elseif sign == "%" then
			at = at + 1
			if exec:sub(at, at) == "%" then word = (word or "") .. "%" end
		elseif sign:find("%s") then
			if word then all[#all + 1] = word end
			word = nil
		else word = (word or "") .. sign end
		at = at + 1
	end
	if is_quoted then return nil end
	if word then all[#all + 1] = word end
	return all
end
--: is_function(M.words, { String }, { Optional(List(String)) })

return M
