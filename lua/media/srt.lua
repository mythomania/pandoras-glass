-- Subtitles as SubRip writes them: a number, "00:00:01,500 --> 00:00:03,000", the lines, and an empty one.
--
--   srt.read(text) -> Lines (media.films). Tags such as <i> and {\an8} are left out. What isn't written like that is, too
--   srt.write(lines) -> a String. One without seconds is seen until the next, and the last for LAST seconds
local films = require("media.films")

local M = {}

local LAST = 5

local function seconds_of(hours, minutes, seconds, thousandths) return (tonumber(hours) or 0) * 3600 + (tonumber(minutes) or 0) * 60 + (tonumber(seconds) or 0) + (tonumber(thousandths) or 0) / 1000 end
--: is_function(seconds_of, { String, String, String, String }, { Number })

function M.read(text)
	--: is(text, String)
	local lines, now, words = {}, nil, {}
	--: is(lines, List(films.Line))
	--: is(now, Optional(films.Line))
	--: is(words, List(String))
	local function finish()
		local line = now
		if not line then return end
		-- The number of the next one, if there was no empty line before it, stays with this one: nobody can know.
		line.text = table.concat(words, "\n"):gsub("<[/%a][^>]*>", ""):gsub("{\\[^}]*}", ""):gsub("%s+$", "")
		lines[#lines + 1], now, words = line, nil, {}
	end
	--: is_function(finish, {}, {})
	for line in (text:gsub("^\239\187\191", ""):gsub("\r\n?", "\n") .. "\n"):gmatch("([^\n]*)\n") do
		local h1, m1, s1, t1, h2, m2, s2, t2 = line:match("^%s*(%d+):(%d%d):(%d%d)[,.](%d%d%d)%s*%-%->%s*(%d+):(%d%d):(%d%d)[,.](%d%d%d)")
		if h1 and m1 and s1 and t1 and h2 and m2 and s2 and t2 then
			finish()
			local from = seconds_of(h1, m1, s1, t1)
			now, words = { at_seconds = from, seconds = seconds_of(h2, m2, s2, t2) - from, text = "" }, {}
		elseif now and line ~= "" then words[#words + 1] = line
		elseif now then finish() end
	end
	finish()
	return lines
end
--: is_function(M.read, { String }, { List(films.Line) })

local function written(seconds)
	--: is(seconds, Number)
	local whole = math.floor(math.max(0, seconds) * 1000 + 0.5)
	return ("%02d:%02d:%02d,%03d"):format(math.floor(whole / 3600000), math.floor(whole / 60000) % 60, math.floor(whole / 1000) % 60, whole % 1000)
end
--: is_function(written, { Number }, { String })

function M.write(lines)
	--: is(lines, List(films.Line))
	local out = {} --: is(out, List(String))
	for i, line in ipairs(lines) do
		local following = lines[i + 1]
		local seconds = line.seconds or following and following.at_seconds - line.at_seconds or LAST
		-- An empty line would end it.
		out[#out + 1] = ("%d\n%s --> %s\n%s\n"):format(i, written(line.at_seconds), written(line.at_seconds + seconds), (line.text:gsub("\r\n?", "\n"):gsub("\n\n+", "\n")))
	end
	return table.concat(out, "\n")
end
--: is_function(M.write, { List(films.Line) }, { String })

return M
