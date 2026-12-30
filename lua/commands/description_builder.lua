-- Makes descriptions of what the readers of pages give (commands.blocks), for manual pages and --help alike.
--
--   reading(found, words, source) -> List(Command), or an empty one if nothing in it looks like a command: the first is what the
--     page is about, the others are commands below it that the same page describes. words: what it's called with, or {} to
--     take that from the page; source: named in the result
local blocks = require("commands.blocks")
local description = require("commands.description")
local heads = require("commands.option_syntax")
local plain = require("commands.help_text_reader")

--: local Command = description.Command
--: local Option = description.Option
--: local Value = description.Value
--: local Form = description.Form
--: local Block = blocks.Block

local function lower(text)
	--: is(text, String)
	--: returns(String)
	return (text:lower():gsub("%s+", " "))
end

-- Pages that were written as text, or that show what --help prints, have their columns in lines. These are read as --help is.
local function with_columns(found)
	--: is(found, blocks.Blocks)
	--: returns(blocks.Blocks)
	local out = {} --: is(out, blocks.Blocks)
	local at = 1
	local section = ""
	while true do
		local block = found[at]
		if not block then break end
		if block.kind == "heading" then section = lower(block.text) end
		local lines, last = {}, at
		while true do
			local line = found[last]
			if not line or line.kind ~= "line" or line.text:find("\t", 1, true) or line.fonts:find("I", 1, true) then break end
			lines[#lines + 1] = (" "):rep(line.depth) .. line.text
			last = last + 1
		end
		local options = 0
		for _, line in ipairs(lines) do
			if line:find("^%s+%-%-?[%w%?#][%w%-]*[%s,=%[]") then options = options + 1 end
		end
		if options >= 2 and not section:find("synopsis") and not section:find("example") then
			for _, more in ipairs(plain(table.concat(lines, "\n"))) do
				-- What looks like a heading in there is below the one it's in.
				if more.kind == "heading" then more.kind = "subheading" end
				out[#out + 1] = more
			end
			at = last
		else
			-- All that was looked at, or many lines would be looked at again for each of them.
			for index = at, math.max(at, last - 1) do out[#out + 1] = found[index] end
			at = math.max(at + 1, last)
		end
	end
	return out
end

-- The words of a synopsis. A bracket is a word of its own, and what is glued to the word before it says so.
--: Token = { text = String, font = String, glued = Boolean }
local function tokens(text, fonts)
	--: is(text, String)
	--: is(fonts, String)
	--: returns(List(Token))
	local found = {} --: is(found, List(Token))
	local at, glued = 1, false
	while at <= #text do
		local character = text:sub(at, at)
		if character == " " or character == "\t" then
			glued = false
			at = at + 1
		else
			local stop = at
			if text:sub(at, at + 2) == "..." then stop = at + 2
			elseif character == "<" then stop = heads.find_closing_bracket(text, at) or at
			elseif character:find("[%[%]{}%(%)|]") then stop = at
			else
				while stop < #text do
					local next_one = text:sub(stop + 1, stop + 1)
					if next_one:find("[%s%[%]{}%(%)|<]") or text:sub(stop + 1, stop + 3) == "..." then break end
					if fonts ~= "" and fonts:sub(at, at) == "B" and fonts:sub(stop + 1, stop + 1) == "I" then break end
					stop = stop + 1
				end
			end
			found[#found + 1] = { text = text:sub(at, stop), font = fonts:sub(at, at), glued = glued }
			glued = true
			at = stop + 1
		end
	end
	return found
end

-- Names that stand for things that are read elsewhere: "[OPTION]...", "COMMAND".
local function stands_for(name)
	--: is(name, String)
	name = lower(name):gsub("[%s_]", "-"):gsub("^<(.*)>$", "%1")
	if name:find("^[%w%-]*options?$") or name:find("^[%w%-]*flags?$") or name:find("^opts?$") or name == "switches" or name == "options..." then return "options" end
	if name == "command" or name == "subcommand" or name == "cmd" or name == "sub-command" or name == "commands" then return "command" end
	return "operand"
end

-- Reads one form of a synopsis, after the words of the command.
--: Synopsis = { form = Form, options = List(Option), has_command = Boolean }
local function synopsis(text, fonts, skip)
	--: is(text, String)
	--: is(fonts, String)
	--: is(skip, Number)
	--: returns(Synopsis)
	-- What isn't needed stands between "?" in the usage of Tcl and fossil.
	if fonts == "" then text = text:gsub("%f[%S]%?([%w%-][^%?]*)%?", "[%1]") end
	local list = tokens(text, fonts)
	local form = { text = text, operands = {}, ends_options = false } --: is(form, Form)
	local options = {} --: is(options, List(Option))
	local has_command = false
	local at = skip + 1
	-- Whether anything in this text shows which words are to be filled in.
	local has_marks = fonts:find("I", 1, true) ~= nil or text:find("<%a") ~= nil or text:find("%f[%w]%u%u+") ~= nil
	local function is_literal(token, depth)
		--: is(token, Token)
		--: is(depth, Number)
		--: returns(Boolean)
		if token.font == "I" or token.text:find("^<") then return false end
		if token.font == "B" then return true end
		if has_marks then return token.text:find("%l") ~= nil end
		return depth == 0 and false
	end
	local function sequence(depth, optional)
		--: is(depth, Number)
		--: is(optional, Boolean)
		--: returns()
		local pending = nil --: is(pending, Optional(description.Name))
		local previous = nil --: is(previous, Optional(Value))
		-- "a | b": the names on both sides are one operand.
		local either = false
		while true do
			local token = list[at]
			if not token then return end
			local character = token.text
			at = at + 1
			if character == "]" or character == "}" or character == ")" then return
			elseif character == "[" or character == "{" or character == "(" then
				local first = list[at]
				if character == "[" and first and pending and #pending.values == 0 and token.glued and not first.text:find("^%-") then
					-- "--color[=WHEN]"
					local name = {}
					while true do
						local part = list[at]
						at = at + 1
						if not part or part.text == "]" then break end
						name[#name + 1] = part.text
					end
					local inner = table.concat(name)
					pending.values = { heads.value((inner:gsub("^=", "")), true) }
					pending.how = inner:find("^=") and "equals" or "joined"
				elseif pending and #pending.values == 0 and first and not first.text:find("^%-") and character ~= "[" then
					local name = {}
					while true do
						local part = list[at]
						at = at + 1
						if not part or part.text == "}" or part.text == ")" then break end
						name[#name + 1] = part.text
					end
					pending.values = { heads.value("{" .. table.concat(name) .. "}", false) }
					pending.how = token.glued and "joined" or "next"
				else
					local before = #form.operands
					sequence(depth + 1, optional or character == "[")
					local after = list[at]
					if after and after.text == "..." then
						for index = before + 1, #form.operands do
							local operand = form.operands[index]
							if operand then operand.is_many = true end
						end
						at = at + 1
					end
					local added = form.operands[#form.operands]
					if #form.operands > before then previous = added end
				end
				pending = nil
				either = false
			elseif character == "|" then
				either = previous ~= nil
				pending = nil
			elseif character == "..." then
				if previous then previous.is_many = true end
			elseif character == "--" then
				form.ends_options = true
				pending = nil
			elseif character:find("^[%-%+][%w%-%?#@%%]") or character:find("^%-%-%[") then
				local names = heads.option(character, "", true)
				local name = names and names[1]
				if names and name then
					-- "-abc" are three, if they stand there as one word that is only letters. What the page lists decides: see below.
					options[#options + 1] = { names = names, text = "", section = "synopsis" }
					pending = #name.values == 0 and name or nil
					if name.how == "equals" and name.values[1] and name.values[1].name == "" then
						name.values, pending = {}, name
					end
				end
				previous, either = nil, false
			else
				local literal = is_literal(token, depth)
				local kind = stands_for(character)
				local value = heads.value(character, optional)
				if pending and #pending.values == 0 and not literal and (depth > 0 or token.glued or token.font == "I") then
					pending.values = { heads.value(character, false) }
					pending.how = pending.how == "equals" and "equals" or token.glued and "joined" or "next"
					pending = nil
				elseif kind == "options" then previous = nil
				elseif kind == "command" and not literal then
					has_command, previous = true, nil
				elseif character:find("^[%w<%[{@%%]") or character == "-" then
					pending = nil
					if literal then
						value.choices, value.is_closed, value.kind = { character }, true, "text"
					end
					if either and previous then
						-- The other choice for the same place.
						previous.name = previous.name .. "|" .. value.name
						if previous.is_closed and value.is_closed then previous.choices[#previous.choices + 1] = character
						else previous.choices, previous.is_closed = {}, false end
						if previous.kind ~= value.kind then previous.kind = "text" end
						if value.is_many then previous.is_many = true end
					else
						form.operands[#form.operands + 1] = value
						previous = value
					end
				end
				either = false
			end
		end
	end
	while at <= #list do sequence(0, false) end
	return { form = form, options = options, has_command = has_command }
end

-- What clap, argparse and others say of a value in the text of an option.
local function note_choices(option)
	--: is(option, Option)
	--: returns()
	local listed = option.text:match("%[possible values: ([^%]]+)%]") or option.text:match("%[choices: ([^%]]+)%]") or option.text:match("^{([%w%-_,]+)}")
	if not listed then return end
	local found = {}
	for word in listed:gmatch("[^,%s]+") do found[#found + 1] = (word:gsub("^[\"']", ""):gsub("[\"']$", "")) end
	for _, name in ipairs(option.names) do
		local value = name.values[1]
		if value and #value.choices == 0 then value.choices, value.is_closed, value.kind = found, true, "text" end
	end
end

local function statuses_in(text, into)
	--: is(text, String)
	--: is(into, List(description.Status))
	--: returns()
	for code, explained in (text .. "."):gmatch("%f[%w>](>?%d+)%f[^%w]%)?,?%s+(%a[^%.;,]+)") do
		if #code <= 4 and (explained:find("^if ") or explained:find("^when ") or explained:find("^means ") or explained:find("^on ") or explained:find("^for ") or explained:find("^indicates ")) then
			into[#into + 1] = { code = code, text = explained }
		end
	end
end

local function is_same(words, other)
	--: is(words, List(String))
	--: is(other, List(String))
	--: returns(Boolean)
	return table.concat(words, " ") == table.concat(other, " ")
end

-- "usage: svn commit [PATH...]", and "or: svn ci" below it.
local function begins_use(text)
	--: is(text, String)
	--: returns(Boolean)
	return text:find("^[Uu][Ss][Aa][Gg][Ee]:?%s") ~= nil or text:find("^or:? ") ~= nil and #text < 200
end

return function(given, words, source)
	--: is(given, blocks.Blocks)
	--: is(words, List(String))
	--: is(source, String)
	local found = with_columns(given)
	local commands = {} --: is(commands, List(Command))

	-- What the page is about. "git-log - Show commit logs", and "git log" in the synopsis.
	local section, name, summary = "", "", ""
	local uses = {} --: is(uses, blocks.Blocks)
	for _, block in ipairs(found) do
		if block.kind == "heading" then section = lower(block.text)
		elseif section == "name" and name == "" then
			local first, rest = block.text:match("^(%S+)%s+%-%-?%s+(.*)$")
			if not first then first, rest = block.text:match("^([^,]+),.-%s+%-%-?%s+(.*)$") end
			if not first then first, rest = block.text:match("^(%S+ %S+)%s+%-%-?%s+(.*)$") end
			name, summary = first or block.text:match("^%S+") or "", rest or ""
		elseif section == "synopsis" or section:find("^usage") then uses[#uses + 1] = block
		elseif begins_use(block.text) then
			local text = block.text:gsub("^%a+:?%s+", "")
			uses[#uses + 1] = blocks.new("text", block.depth, text, "", false)
		end
	end
	if #words == 0 and name ~= "" then
		words = {}
		for word in name:gmatch("%S+") do words[#words + 1] = word end
		local only = words[1]
		if #words == 1 and only and only:find("%w%-%w") then
			-- Whether the page itself writes it apart.
			local apart = {}
			for word in only:gmatch("[^%-]+") do apart[#apart + 1] = word end
			for _, use in ipairs(uses) do
				local text = use.text:gsub("%s+", " ")
				for count = #apart, 2, -1 do
					-- git-cherry-pick is `git cherry-pick`.
					local try = { apart[1] or "" }
					local joined = table.concat(apart, "-", 2)
					local spaced = table.concat(apart, " ")
					if text:sub(1, #spaced) == spaced then try = apart
					elseif text:sub(1, #(apart[1] or "") + 1 + #joined) == (apart[1] or "") .. " " .. joined then try[2] = joined
					elseif count > 2 then
						try = {}
						local first = table.concat(apart, " ", 1, count - 1)
						for index = 1, count - 1 do try[index] = apart[index] or "" end
						try[count] = table.concat(apart, "-", count)
						if text:sub(1, #first) ~= first or text:sub(#first + 2, #first + 1 + #(try[count] or "")) ~= try[count] then try = {} end
					end
					if #try > 1 then words = try break end
				end
				if #words > 1 then break end
			end
		end
	end
	if #words == 0 then return commands end
	local main = description.new(words, source)
	main.summary = summary
	commands[1] = main

	local program = words[1] or ""
	local function command_for(more)
		--: is(more, List(String))
		--: returns(Command)
		for _, command in ipairs(commands) do
			if is_same(command.command_path, more) then return command end
		end
		local new = description.new(more, source)
		commands[#commands + 1] = new
		return new
	end

	-- Whether the synopsis has a place for a command.
	local takes_command = false
	-- Adds what a synopsis says to a command, whose words it begins with.
	local function use(command, text, fonts)
		--: is(command, Command)
		--: is(text, String)
		--: is(fonts, String)
		--: returns(Boolean)
		local begins = text:gsub("^%$%s+", ""):gsub("^%d+%.%s+", ""):gsub("^%./", "")
		if fonts ~= "" then fonts = fonts:sub(#text - #begins + 1) end
		text = begins
		local skip, at = 0, 1
		for _, word in ipairs(command.command_path) do
			local after = text:match("^%s*()", at) or at
			if text:sub(after, after + #word - 1) ~= word or text:find("^[%w%-]", after + #word) then break end
			skip, at = skip + 1, after + #word
		end
		if skip == 0 and #command.command_path > 1 and source:find("%.help$") then
			-- "usage: commit [PATH...]" for `svn commit`
			local last = command.command_path[#command.command_path] or ""
			if text:sub(1, #last) == last then skip = 1 end
		end
		if skip == 0 then
			-- Called by a path, or by another name.
			if text:find("^[%w%./_%-]+") and (text:match("^%S+") or ""):match("[^/]*$") == command.command_path[1] then skip = 1 else return false end
		end
		-- "tar -c", but not "git add" on the page of git.
		local got = synopsis(text, fonts, skip)
		command.forms[#command.forms + 1] = got.form
		if got.has_command then takes_command = true end
		for _, option in ipairs(got.options) do
			local first = option.names[1]
			if first and not description.find_option(command, first.text) then command.options[#command.options + 1] = option end
		end
		return true
	end

	-- Which command the options belong to that come next, and below which depth that ends.
	local current, ends_at = main, -1
	--: is(current, Command)
	local page = main --: is(page, Command)
	section = ""
	local subsection = ""
	-- A head, or several after each other, that wait for their explanation.
	local open = {} --: is(open, List(Option))
	local open_depth, has_body = 0, false
	-- A tag that isn't an option.
	local item, item_depth = nil, 0 --: is(item, Optional(description.Named))
	local choice_of, choice_depth = nil, 0 --: is(choice_of, Optional(Option))
	-- "{build,run}", as Python's argparse has the commands, which it explains below that.
	local offered = ""

	for index, block in ipairs(found) do
		local text = block.text
		if block.kind == "heading" or block.kind == "subheading" then
			open, item, choice_of = {}, nil, nil
			if block.depth <= ends_at or block.kind == "heading" then current, ends_at = page, -1 end
			local low = lower(text)
			local first, second, more = low:match("^(%S+) ([%w%-_]+)(.*)$")
			if first == lower(program) and second and more == "" and block.kind == "heading" and second ~= "options" and second ~= "commands" and #words == 1 then
				-- "GM CONVERT" begins a page of its own.
				page = command_for({ program, second })
				current = page
			elseif block.kind == "subheading" and section:find("command") and (low:find("^[%l%d][%w%-_]+$") or first == lower(program) and more == "") and not low:find("options$") then
				local below = {}
				for _, word in ipairs(words) do below[#below + 1] = word end
				below[#below + 1] = first and second or low
				current = command_for(below)
				page.commands[#page.commands + 1] = { name = first and second or low, text = "" }
			elseif block.kind == "subheading" and #words == 1 and first == lower(program) and second and more and (more:find("^ [%[<]") or more:find("^ options")) and section:find("option") then
				-- "udevadm info [options] [devpath]" among the options, which are its own then.
				current = command_for({ program, second })
				use(current, text, block.fonts)
				local named = { name = second, text = "" } --: is(named, description.Named)
				if not description.named(page.commands, second) then page.commands[#page.commands + 1] = named end
			end
			if block.kind == "heading" then section, subsection = low, "" else subsection = low end
		elseif section == "name" or section:find("^see also") or section:find("^author") or section:find("^copyright") or section:find("^example") or subsection:find("^example") then
			-- What is shown there are uses, not what there is.
		elseif section == "synopsis" or section:find("^usage") or begins_use(text) then
			if begins_use(text) then
				local trimmed = text:gsub("^%a+:?%s+", "")
				use(page, trimmed, "")
			elseif not use(page, text, block.fonts) then
				-- The rest of a form that takes several lines.
				local last = page.forms[#page.forms]
				if last and (text:find("^%[") or text:find("^%-")) then
					local got = synopsis(text, block.fonts, 0)
					for _, operand in ipairs(got.form.operands) do last.operands[#last.operands + 1] = operand end
					last.text = last.text .. " " .. text
					if got.form.ends_options then last.ends_options = true end
					for _, option in ipairs(got.options) do
						local name_of = option.names[1]
						if name_of and not description.find_option(page, name_of.text) then page.options[#page.options + 1] = option end
					end
				end
			end
		elseif index <= 2 and source:find("%.help$") and #uses == 0 and text:sub(1, #table.concat(words, " ") + 2):find("^[^%[<]+ [%[<%u]") and use(page, text, "") then
			-- "sl commit [OPTION]... [FILE]...", without "usage:".
		else
			if block.depth <= ends_at then current, ends_at = page, -1 end
			local following = found[index + 1]
			local deeper = following and following.depth > block.depth and (following.kind == "text" or following.kind == "line")
			local cell, after = text:match("^([^\t]*)\t%s*(.*)$")
			local is_row = cell ~= nil and after ~= nil
			local head, head_fonts = cell or text, block.fonts:sub(1, #(cell or text))
			local names, prose = nil, nil --: is(names, Optional(List(description.Name))); is(prose, Optional(String))
			if head:find("^%s*[%-%+]") then
				local spaces = head:match("^%s*") or ""
				names, prose = heads.option(head:sub(#spaces + 1), head_fonts:sub(#spaces + 1), block.tag or deeper == true or is_row)
				-- A paragraph that begins with an option and says something of it.
				local is_tag = block.tag or deeper or is_row
				if names and not is_tag then
					local before = found[index - 1]
					local next_names = following and following.depth == block.depth and following.text:find("^%-") or before and before.depth == block.depth and before.text:find("^%-") and #open > 0
					local is_help = source:find("%.help$") and block.depth > 0
					if not (section:find("option") or subsection:find("option") or next_names or is_help) or #text > 200 then names = nil end
				end
				-- "-r 25" in a line of an example, not the name of a value.
				local value = names and not is_tag and names[1] and names[1].values[1]
				if value and value.name:find("^%d") then names = nil end
				if not names and block.tag and #current.problems < 50 then current.problems[#current.problems + 1] = "not read: " .. text:sub(1, 100) end
			end
			-- yargs says what the value is at the end: "--port  Which one  [number]"
			local only = names and #names > 0 and source:find("%.help$") and (following and following.depth > block.depth and following.text or prose or ""):match("%[(%l+)%][%s%[%]%w:\"]*$")
			if names and only and (only == "string" or only == "number") then
				for _, name_of in ipairs(names) do
					if #name_of.values == 0 then
						local value = description.value(only, false)
						value.kind = only == "number" and "number" or "text"
						name_of.values, name_of.how = { value }, "next"
					end
				end
			end
			if names then
				if #open > 0 and (has_body or open_depth ~= block.depth) then open = {} end
				local option = { names = names, text = after or prose or "", section = subsection ~= "" and subsection or section } --: is(option, Option)
				-- One that the synopsis had is replaced by what is said here.
				local first = names[1]
				local known = first and description.find_option(current, first.text)
				-- The same letter for something else, for another command on the same page.
				for _, name_of in ipairs(names) do
					if known and known.section ~= "synopsis" and description.find_option(current, name_of.text) ~= known then known = nil end
				end
				if known and known.section == "synopsis" then
					for place, other in ipairs(current.options) do
						if other == known then table.remove(current.options, place) break end
					end
					local name_of = names[1]
					local before = known.names[1]
					if name_of and before and #name_of.values == 0 and #before.values > 0 and before.values[1] and not before.values[1].is_optional then
						name_of.values, name_of.how = before.values, before.how
					end
				elseif known and #known.names >= #names then
					if known.text == "" then known.text = option.text else option = known end
				end
				if option ~= known then current.options[#current.options + 1] = option end
				open[#open + 1] = option
				open_depth, has_body, item, choice_of = block.depth, option.text ~= "", nil, nil
			elseif #open > 0 and block.depth > open_depth then
				-- What explains an option. A tag in it is one of its values.
				has_body = true
				local first_word = head:match("^[\"'`]?([%w%-_%.]+)[\"'`]?$") or head:match("^([%w%-_]+):%s") or block.tag and head:match("^([%w%-_]+) ?=")
				for _, option in ipairs(open) do
					if first_word and (block.tag or deeper or is_row) or head:find("^%* [%w%-]+:") then
						for _, name_of in ipairs(option.names) do
							local value = name_of.values[1]
							local is_known = first_word and (first_word:find("^%d+%.$") ~= nil)
							for _, choice in ipairs(value and value.choices or {}) do is_known = is_known or choice == first_word end
							if value and not value.is_closed and first_word and not is_known then value.choices[#value.choices + 1] = first_word end
						end
					end
					-- svn has ": " between both.
					option.text = option.text == "" and text:gsub("^: ", "") or option.text .. "\n" .. text
				end
			else
				open = {}
				if item and block.depth > item_depth then
					item.text = item.text == "" and text or item.text .. "\n" .. text
				else
					item = nil
					local is_tag = block.tag or deeper or is_row
					local place = subsection ~= "" and subsection .. " " .. section or section
					if place:find("exit") and (place:find("status") or place:find("code") or place:find("value")) or place:find("^return value") or place:find("^diagnostics") then
						local code = is_tag and head:match("^%s*([<>]?=?%s*%d+)%s*$")
						if code then
							local status = { name = code, text = after or "" } --: is(status, description.Named)
							page.statuses[#page.statuses + 1] = { code = code, text = after or following and following.text or "" }
							item, item_depth = status, block.depth
						else
							local line_code, meaning = text:match("^%s*(%d+)%s+[%-:]?%s*(%u.*)$")
							if line_code and meaning then
								local status = { code = line_code, text = meaning } --: is(status, description.Status)
								page.statuses[#page.statuses + 1] = status
							else
								statuses_in(text, page.statuses)
							end
						end
					elseif is_tag then
						local directive = head:match("^%s*(%%[%w%(%){}:%-%+@_<>]+)%s*$") or head:match("^%s*(%%[%w])[%s,]")
						local variable = head:match("^%s*%$?(%u[%u%d_]+)=?%S*%s*$")
						local word, rest = head:match("^([%l%d][%w%-_]*)(.*)$")
						local own_word = program ~= "" and head:sub(1, #program + 1) == program .. " " and head:match("^%S+ ([%l%d][%w%-_]*)")
						if head:find("^{[%w%-_,]+}$") then offered = "," .. head:sub(2, -2) .. "," end
						local is_offered = word ~= nil and rest == "" and offered:find("," .. word .. ",", 1, true) ~= nil
						if own_word then
							word, rest = own_word, head:match("^%S+ [%w%-_]+(.*)$")
						end
						local new = { name = "", text = after or "" } --: is(new, description.Named)
						if directive then
							new.name = directive
							page.directives[#page.directives + 1] = new
							item, item_depth = page.directives[#page.directives], block.depth
						elseif variable and (place:find("environ") or variable:find("_")) then
							new.name = variable
							page.variables[#page.variables + 1] = new
							item, item_depth = page.variables[#page.variables], block.depth
						elseif word and (place:find("command") or place:find("^subcommand") or own_word or is_offered
							or takes_command and (source:find("%.help$") and not place:find("argument") or place == "description" and rest and (rest:find("[%[<]") or head_fonts:find("^B+$")))) and not place:find("options") and block.depth <= 7 and (rest == "" or rest and rest:find("^[%s,]")) then
							new.name = word
							page.commands[#page.commands + 1] = new
							local own_fonts = head_fonts
							item, item_depth = page.commands[#page.commands], block.depth
							if rest and (rest:find("[%[<]") or head_fonts:find("I", 1, true) or rest:find("^%s+%u")) or following and following.text:find("^%-") then
								local below = {}
								for _, part in ipairs(page.command_path) do below[#below + 1] = part end
								below[#below + 1] = word
								current, ends_at = command_for(below), block.depth
								if not own_word then
									head = table.concat(page.command_path, " ") .. " " .. head
									if own_fonts ~= "" then own_fonts = ("B"):rep(#head - #own_fonts) .. own_fonts end
								end
								use(current, head, own_fonts)
							end
						end
					elseif block.kind == "line" and (place:find("command") or place:find("topic")) and source:find("%.help$") then
						-- Nothing but names: "add  commit  diff", "blame (praise, ann)".
						for word in text:gsub("%s*%b()", ""):gmatch("%S+") do
							local named = { name = word, text = "" } --: is(named, description.Named)
							page.commands[#page.commands + 1] = named
						end
					end
				end
			end
		end
	end

	for _, command in ipairs(commands) do
		-- "-abc" in a synopsis is -a, -b and -c if the page explains those, or if it's the way of the whole synopsis.
		local kept = {} --: is(kept, List(Option))
		local short, long = 0, 0
		for _, option in ipairs(command.options) do
			local first = option.names[1]
			if first and option.section ~= "synopsis" and first.text:find("^%-%w") then
				if #first.text == 2 then short = short + 1 else long = long + 1 end
			end
		end
		for _, option in ipairs(command.options) do
			local first = option.names[1]
			local letters = first and option.section == "synopsis" and #option.names == 1 and first.text:match("^%-(%w%w+)$")
			if letters and first and (short > long or short == 0 and long == 0) then
				for letter in letters:gmatch(".") do
					if not description.find_option(command, "-" .. letter) then
						kept[#kept + 1] = { names = { { text = "-" .. letter, how = "next", values = {}, suffix = nil } }, text = "", section = "synopsis" }
					end
				end
			else
				note_choices(option)
				kept[#kept + 1] = option
			end
		end
		command.options = kept
		if command ~= main and command.summary == "" then
			for _, named in ipairs(main.commands) do
				if named.name == command.command_path[#command.command_path] then command.summary = named.text:match("^[^\n]*") or "" end
			end
		end
	end
	return commands
end
