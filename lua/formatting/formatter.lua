-- Formats Lua as a style has it. The style is a value of formatting.style.
--
--   formatter.new(tools, style) -> formatter; or nil and the faults of the style
--   formatter.edits(source) -> the edits that format it, in the order of the text, and the text that comes out; none, and the same text, if it is as it should be. Or nil and why it can't be formatted
-- So an editor can apply each edit where it is, and keep what is selected.
--
-- Nothing comes out that isn't the same program: what would is read again, its tree, annotations and comments are compared, and so is the bytecode, and formatting it once more has to change nothing.
local comparing = require("formatting.comparing")
local edits = require("text.source_edits")
local layout = require("formatting.layout")
local places = require("formatting.places")
local programs = require("formatting.program")
local spelling = require("formatting.spelling")
local styles = require("formatting.style")

local M = {}

-- compile(source) -> LuaJIT's bytecode for it, without lines and names; or nil and why there is none
--: Tools = { reader = programs.Reader, compile = Function({ String }, { Optional(String), Optional(String) }) }
--: Formatter = { edits = Function({ String }, { Optional(List(edits.Edit)), String }) }

-- One respelling can make room for another, but not for so many.
local ROUNDS = 8

function M.new(tools, style)
	--: is(tools, Tools); is(style, styles.Style)
	local grammar, read = tools.reader.grammar, tools.reader.read
	local faults = styles.faults(style, places.questions(grammar, spelling.CHOICES))
	if #faults > 0 then return nil, faults end
	local tokens = programs.numbers(grammar)
	local lay_out, respell = layout.compile(style, grammar, places.listed(), spelling.looks(style)), spelling.compile(style, grammar)

	-- The edits in as many steps as it takes, the text that they make, or why there is none.
	local function format(source)
		--: is(source, String)
		local program, mistake = read(source, false)
		if not program then return nil, "it can't be read: " .. (mistake and mistake.message or "") end
		local all, text = {}, source --: is(all, List(edits.Edit))
		for round = 1, ROUNDS + 1 do
			local own = respell(program)
			if #own == 0 then break end
			if round > ROUNDS then return nil, "its spellings don't come to an end" end
			local both, new = edits.compose(source, all, own), edits.apply(text, own)
			if not both or not new then return nil, "the edits of its spellings overlap" end
			all, text = both, new
			program, mistake = read(text, false)
			if not program then return nil, "respelled, it can't be read: " .. (mistake and mistake.message or "") end
		end
		local own, problems = lay_out(program)
		if #problems > 0 then return nil, table.concat(problems, "; ") end
		if #own == 0 then return all, text end
		local both, new = edits.compose(source, all, own), edits.apply(text, own)
		if not both or not new then return nil, "the edits of its gaps overlap" end
		return both, new
	end
	--: is_function(format, { String }, { Optional(List(edits.Edit)), String })

	local function difference(source, new)
		--: is(source, String); is(new, String)
		local one, other = read(source, true), read(new, true)
		if not one or not other then return "it couldn't be read any more" end
		local found = comparing.difference(one, other, tokens)
		if found then return found end
		local code, trouble = tools.compile(source)
		local other_code, other_trouble = tools.compile(new)
		if not code or not other_code then return "LuaJIT doesn't compile it: " .. (trouble or other_trouble or "") end
		if code ~= other_code then return "its bytecode would be another one" end
		return nil
	end
	--: is_function(difference, { String, String }, { Optional(String) })

	return { edits = function(source)
		--: is(source, String)
		local all, new = format(source)
		if not all or new == source then return all, new end
		local changed = difference(source, new)
		if changed then return nil, "formatted, " .. changed end
		local again, last = format(new)
		if not again or last ~= new then return nil, "formatting it twice would change it twice" end
		return all, new
	end }, {}
end
--: is_function(M.new, { Tools, styles.Style }, { Optional(Formatter), List(styles.Fault) })

return M
