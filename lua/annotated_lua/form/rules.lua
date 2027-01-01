-- Rules of form: each refuses one way of writing something, and says what is written instead. They are records in
-- settings files, which are Lua data: a file returns a list of them.
--
--   { id, refuse, where?, write?, instead? }
--     id: its name, in messages. refuse: a pattern (patterns.lua). where: an expression of the language over the holes
--     of `refuse`, the facts below and the kinds of nodes, each under its name (`kind($x) == Table`): the rule only
--     refuses where it is true. A kind in quotes is a text like any other: nothing finds a mistake in it
--     write: the text to write instead, with the holes of `refuse`. instead: the same in words, where no text does it
--
-- What a `where` can call is in conditions.lua.
-- M.load(paths, outside) -> set, or nil and problems: all that is wrong with the rules, found without reading any
--   source. outside: { read, load_text, limited } of starting.lua
--   set = { rules, by_kind = { [kind of node] = rule[] }, failures }
--     rule = { id, file, refuse = pattern, accept?, pieces?, instead? }
--     failures: { rule, node, message }[]: each `where` that could not be told for a node, added while matching
--   problem = { file, message, source?, from?, to? }: file says where the rule is; from and to are bytes of `source`,
--     the text of the rule that is wrong
-- M.show(problem) -> its text for a terminal
-- M.try(rules, node, source, found): rules: set.by_kind[node.type], which exists. Calls found(rule, place, written)
--   for each that refuses the node or a run of statements in it, place: { from, to }; written: what `write` says to write there, or nil
--   conditions.set_source has to be told the source first
local conditions = require("annotated_lua.form.conditions")
local patterns = require("annotated_lua.form.patterns")
local source_file = require("annotated_lua.source_file")
local syntax = require("annotated_lua.syntax")
local pcall = pcall
local type = type

local M = {}

-- The rule and the node that are being tried.
local tried
local tried_node

local FIELDS = { id = "string", refuse = "string", where = "string", write = "string", instead = "string" }

local function load_rule(record, place, outside, problems)
	local function add(problem)
		problem.file = problem.file or place
		problems[#problems + 1] = problem
	end
	if type(record) ~= "table" then
		add({ message = "a rule is a record, and this is a " .. type(record) })
		return nil
	end
	local good = true
	local fields = {}
	for name in pairs(record) do
		fields[#fields + 1] = name
	end
	table.sort(fields, function(a, b)
		return tostring(a) < tostring(b)
	end)
	for _, name in ipairs(fields) do
		if not FIELDS[name] then
			add({ message = "a rule has no '" .. tostring(name) .. "'" })
			good = false
		elseif type(record[name]) ~= FIELDS[name] then
			add({ message = "'" .. name .. "' is a text, and this is a " .. type(record[name]) })
			good = false
		end
	end
	for _, name in ipairs({ "id", "refuse" }) do
		if record[name] == nil then
			add({ message = "'" .. name .. "' is missing" })
			good = false
		end
	end
	if record.write == nil and record.instead == nil then
		add({ message = "neither 'write' nor 'instead' says what to write" })
		good = false
	end
	if not good then
		return nil
	end

	local rule = { id = record.id, file = place, instead = record.instead }
	local refuse, problem = patterns.read(record.refuse)
	if not refuse then
		add({ file = place .. ", refuse", source = record.refuse, from = problem.from, to = problem.to, message = problem.message })
		return nil
	elseif refuse.is_run and not refuse.node.body[1] then
		add({ file = place .. ", refuse", source = record.refuse, from = 1, to = #record.refuse, message = "there is nothing in this" })
		return nil
	elseif not refuse.kind and not refuse.is_run then
		add({
			file = place .. ", refuse", source = record.refuse, from = 1, to = #record.refuse,
			message = "this is only a hole, which is every node: a rule refuses nodes of one kind",
		})
		return nil
	end
	rule.refuse = refuse
	if record.where then
		local told, wrong = conditions.read(record.where, refuse, {}, outside, place .. ", where")
		for _, one in ipairs(told and {} or wrong) do
			add(one)
		end
		good = told ~= nil
		rule.told = told
	end
	if record.write then
		local write
		write, problem = patterns.read(record.write)
		if not write then
			add({ file = place .. ", write", source = record.write, from = problem.from, to = problem.to, message = problem.message })
			return nil
		end
		local pieces, hole = patterns.cut(write, refuse.index_of)
		if not pieces then
			add({
				file = place .. ", write", source = record.write, from = hole.from, to = hole.to,
				message = "'refuse' has no hole " .. record.write:sub(hole.from, hole.to),
			})
			return nil
		end
		rule.write = write
		rule.pieces = pieces
	end
	return good and rule or nil
end

-- The records of a rule file, or nil.
local function read_file(path, outside, problems)
	local text
	if not outside.limited(1000, function()
		text = outside.read(path)
	end) then
		problems[#problems + 1] = { file = path, message = "cannot be read" }
		return nil
	end
	local chunk, problem = syntax.parse(text)
	if not chunk then
		problems[#problems + 1] = { file = path, source = text, from = problem.from, to = problem.to, message = problem.message }
		return nil
	end
	local records
	-- A rule file is data: it finds no name, and what it does is little.
	local good, message = outside.limited(100000, function()
		records = outside.load_text(text, "rules", {})()
	end)
	if not good then
		problems[#problems + 1] = { file = path, message = "gives no rules: " .. tostring(message) }
		return nil
	elseif type(records) ~= "table" then
		problems[#problems + 1] = { file = path, message = "a rule file returns a list of rules, and this returns a " .. type(records) }
		return nil
	end
	return records
end

function M.try(rules, node, text, found)
	for index = 1, #rules do
		local rule = rules[index]
		tried = rule
		tried_node = node
		local function refused(place, bound)
			found(rule, place, rule.pieces and patterns.fill(rule.pieces, bound, text) or nil)
		end
		if rule.refuse.is_run then
			patterns.each_run(rule.refuse, node, text, rule.accept, nil, refused)
		else
			local bound = patterns.match(rule.refuse, node, text, rule.accept)
			if bound then
				refused(node, bound)
			end
		end
	end
end

function M.load(paths, outside)
	local problems = {}
	local set = { rules = {}, by_kind = {}, failures = {} }
	local by_id = {}
	for _, path in ipairs(paths) do
		local records = read_file(path, outside, problems) or {}
		local count = 0
		for _ in pairs(records) do
			count = count + 1
		end
		if count ~= #records then
			problems[#problems + 1] = { file = path, message = "a rule file returns a list of rules, and this has other fields than 1 to " .. #records }
		end
		for index, record in ipairs(records) do
			local place = path .. ", rule " .. index
			if type(record) == "table" and type(record.id) == "string" then
				place = place .. " '" .. record.id .. "'"
			end
			local rule = load_rule(record, place, outside, problems)
			if rule then
				if by_id[rule.id] then
					problems[#problems + 1] = { file = place, message = "this name is taken by " .. by_id[rule.id].file }
				else
					by_id[rule.id] = rule
					set.rules[#set.rules + 1] = rule
					for kind in pairs(rule.refuse.is_run and patterns.has_statements or { [rule.refuse.kind] = true }) do
						local same = set.by_kind[kind] or {}
						set.by_kind[kind] = same
						same[#same + 1] = rule
					end
					local told = rule.told
					rule.accept = told and function(bound)
						local good, result = pcall(told, bound)
						if good and type(result) == "boolean" then
							return result
						end
						set.failures[#set.failures + 1] = {
							rule = tried, node = tried_node,
							message = good and "gives a " .. type(result) .. ", which is neither true nor false" or tostring(result),
						}
						return false
					end
				end
			end
		end
	end
	if problems[1] then
		return nil, problems
	end

	-- What a rule says to write, with nothing for its sequences and its other holes as they are, no rule may refuse.
	-- A `where` that is about a hole of what is written is true of some code and false of other: that refuses nothing.
	for _, rule in ipairs(set.rules) do
		if rule.write then
			local text = rule.write.text
			local function has_hole(one)
				local from = one.from
				local to = one.to
				if not one.type then
					if one.size == 0 then
						return false
					end
					from = one.list[one.first].from
					to = one.list[one.first + one.size - 1].to
				end
				for _, hole in ipairs(rule.write.holes) do
					if hole.from >= from and hole.to <= to then
						return true
					end
				end
				return false
			end
			local written = patterns.without_sequences(rule.write)
			conditions.set_source(text, written)
			patterns.walk(written, function(node)
				for _, other in ipairs(set.by_kind[node.type] or {}) do
					tried = other
					tried_node = node
					local function accept(bound)
						for index = 1, #other.refuse.names do
							if has_hole(bound[index]) then
								return false
							end
						end
						return not other.accept or other.accept(bound)
					end
					local function refused(place)
						problems[#problems + 1] = {
							file = rule.file .. ", write", source = text, from = place.from, to = place.to,
							message = "this is what '" .. other.id .. "' refuses (" .. other.file .. ")",
						}
					end
					if other.refuse.is_run then
						patterns.each_run(other.refuse, node, text, accept, nil, refused)
					elseif patterns.match(other.refuse, node, text, accept) then
						refused(node)
					end
				end
			end)
			for _, failure in ipairs(set.failures) do
				problems[#problems + 1] = {
					file = rule.file .. ", write", source = text, from = failure.node.from, to = failure.node.to,
					message = "'where' of '" .. failure.rule.id .. "' cannot be told here: " .. failure.message,
				}
			end
			set.failures = {}
		end
	end
	if problems[1] then
		return nil, problems
	end
	return set
end

function M.show(problem)
	if not problem.source then
		return problem.file .. ": error: " .. problem.message
	end
	return source_file.show(problem, function()
		return problem.source
	end)
end

return M
