-- From lua/sounds/sound_line.lua. Made by tools/watched/write.lua: don't change it here.
local sound_line = require("sounds.sound_line")
local results = require("results")
local watching = require("watching")

--: Line_follow = { does = "sound_line.Line.follow", on = sound_line.Line, heard = Optional(watching.Heard(sound_line.Happening)) }
--: Line_choose_delay = { does = "sound_line.Line.choose_delay", on = sound_line.Line, given = Number, result = Optional(results.Result(results.Nothing)) }
--: Line_close = { does = "sound_line.Line.close", on = sound_line.Line, result = Optional(results.Result(results.Nothing)) }
--: SoundLines_open = { does = "sound_line.SoundLines.open", on = sound_line.SoundLines, given = sound_line.Wanted, result = Optional(results.Result(sound_line.Line)) }
--: Call = OneOf(Line_follow, Line_choose_delay, Line_close, SoundLines_open)
--: Watcher = { began = watching.Began(Call) }
--: Visitor = { Line = Optional(Function({ sound_line.Line }, {})), SoundLines = Optional(Function({ sound_line.SoundLines }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Line_originals = weak_map() --: is(Line_originals, Map(sound_line.Line, sound_line.Line))
local SoundLines_originals = weak_map() --: is(SoundLines_originals, Map(sound_line.SoundLines, sound_line.SoundLines))

function kinds.Wanted(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Wanted, { Watcher }, { watching.Kind(sound_line.Wanted, sound_line.Wanted) })
function texts.Wanted(value)
	--: is(value, sound_line.Wanted)
	return watching.fields("Wanted", watching.field("channels", watching.number_text(value.channels)) .. watching.field("delay_ms", watching.number_text(value.delay_ms)))
end

function kinds.Room(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Room, { Watcher }, { watching.Kind(sound_line.Room, sound_line.Room) })
function texts.Room(value)
	--: is(value, sound_line.Room)
	return watching.fields("Room", watching.field("samples", watching.number_text(value.samples)))
end

function kinds.Missed(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Missed, { Watcher }, { watching.Kind(sound_line.Missed, sound_line.Missed) })
function texts.Missed(value)
	--: is(value, sound_line.Missed)
	return watching.fields("Missed", watching.field("lost_samples", watching.optional_text(watching.number_text)(value.lost_samples)))
end

function kinds.Recorded(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Recorded, { Watcher }, { watching.Kind(sound_line.Recorded, sound_line.Recorded) })
function texts.Recorded(value)
	--: is(value, sound_line.Recorded)
	return watching.fields("Recorded", watching.field("count", watching.number_text(value.count)))
end

function kinds.Happening(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Happening, { Watcher }, { watching.Kind(sound_line.Happening, sound_line.Happening) })
function texts.Happening(value)
	--: is(value, sound_line.Happening)
		if value.is == "room" then return texts.Room(value)
		elseif value.is == "missed" then return texts.Missed(value)
		else return texts.Recorded(value) end
end

function kinds.Line(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, sound_line.Line)
		return Line_originals[value] or value
	end
	--: is_function(unwrap, { sound_line.Line }, { sound_line.Line })
	local function wrap(value)
		--: is(value, sound_line.Line)
		local own_follow = value.follow
		local own_choose_delay = value.choose_delay
		local own_close = value.close
		local kept = {} --: is(kept, List(sound_line.Line))
		local function on() return kept[1] or value end
		local wrapped = {
			samples_per_second = value.samples_per_second,
			channels = value.channels,
			is_alone = value.is_alone,
			follow = watching.followed_in_part(own_follow, kinds.Happening(watcher), watcher.began, function(heard)
				local call = { does = "sound_line.Line.follow", on = on(), heard = heard } --: is(call, Line_follow)
				return call
			end, function(value) return value.is ~= "room" and value.is ~= "samples" end),
			write = value.write,
			find_delay_samples = value.find_delay_samples,
			choose_delay = own_choose_delay and function(given, told)
			local given_noted = watching.number.note(given)
			return watching.called(function(own_told) return own_choose_delay(watching.number.unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "sound_line.Line.choose_delay", on = on(), given = given_noted, result = result } --: is(call, Line_choose_delay)
				return call
			end)(told)
		end or nil,
			close = watching.ended(own_close, watcher.began, function(result)
				local call = { does = "sound_line.Line.close", on = on(), result = result } --: is(call, Line_close)
				return call
			end),
		} --: is(wrapped, sound_line.Line)
		kept[1] = wrapped
		Line_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { sound_line.Line }, { sound_line.Line })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Line, { Watcher }, { watching.Kind(sound_line.Line, sound_line.Line) })
function texts.Line(value)
	--: is(value, sound_line.Line)
	return watching.fields("Line", watching.field("samples_per_second", watching.number_text(value.samples_per_second)) .. watching.field("channels", watching.number_text(value.channels)) .. watching.field("is_alone", watching.boolean_text(value.is_alone)))
end
function walks.Line(value, visitor)
	--: is(value, sound_line.Line)
	--: is(visitor, Visitor)
	local take = visitor.Line
	if take then take(value) end
end

function kinds.SoundLines(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, sound_line.SoundLines)
		return SoundLines_originals[value] or value
	end
	--: is_function(unwrap, { sound_line.SoundLines }, { sound_line.SoundLines })
	local function wrap(value)
		--: is(value, sound_line.SoundLines)
		local own_open = value.open
		local kept = {} --: is(kept, List(sound_line.SoundLines))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			open = function(given, told)
			local given_noted = kinds.Wanted(watcher).note(given)
			return watching.called(function(own_told) return own_open(kinds.Wanted(watcher).unwrap(given), own_told) end, kinds.Line(watcher), watcher.began, function(result)
				local call = { does = "sound_line.SoundLines.open", on = on(), given = given_noted, result = result } --: is(call, SoundLines_open)
				return call
			end)(told)
		end,
		} --: is(wrapped, sound_line.SoundLines)
		kept[1] = wrapped
		SoundLines_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { sound_line.SoundLines }, { sound_line.SoundLines })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.SoundLines, { Watcher }, { watching.Kind(sound_line.SoundLines, sound_line.SoundLines) })
function texts.SoundLines(value)
	--: is(value, sound_line.SoundLines)
	return watching.fields("SoundLines", watching.field("name", watching.quoted(value.name)))
end
function walks.SoundLines(value, visitor)
	--: is(value, sound_line.SoundLines)
	--: is(visitor, Visitor)
	local take = visitor.SoundLines
	if take then take(value) end
end

function M.Line(value, watcher)
	--: is(value, sound_line.Line)
	--: is(watcher, Watcher)
	return kinds.Line(watcher).wrap(value)
end
--: is_function(M.Line, { sound_line.Line, Watcher }, { sound_line.Line })

function M.SoundLines(value, watcher)
	--: is(value, sound_line.SoundLines)
	--: is(watcher, Watcher)
	return kinds.SoundLines(watcher).wrap(value)
end
--: is_function(M.SoundLines, { sound_line.SoundLines, Watcher }, { sound_line.SoundLines })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "sound_line.Line.follow" then
		walks.Line(call.on, visitor)
	elseif call.does == "sound_line.Line.choose_delay" then
		walks.Line(call.on, visitor)
	elseif call.does == "sound_line.Line.close" then
		walks.Line(call.on, visitor)
	else
		walks.SoundLines(call.on, visitor)
		watching.walk_result(walks.Line)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "sound_line.Line.follow" then
		return texts.Line(call.on) .. ": follow()" .. watching.heard_text(texts.Happening)(call.heard)
	elseif call.does == "sound_line.Line.choose_delay" then
		return texts.Line(call.on) .. ": choose_delay(" .. watching.number_text(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "sound_line.Line.close" then
		return texts.Line(call.on) .. ": close()" .. watching.result_text(watching.nothing_text)(call.result)
	else
		return texts.SoundLines(call.on) .. ": open(" .. texts.Wanted(call.given) .. ")" .. watching.result_text(texts.Line)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
