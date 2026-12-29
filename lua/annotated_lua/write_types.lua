-- write_types.lua [--check] [--partly] [--say WHAT] <file>...: writes the types that the checker infers for the parameters and the results of functions into the files, as annotations.
--   The standard input lists all Lua files of the repository, each followed by a zero byte, as check.lua takes it.
--   --check: writes nothing, only says what it would write, and fails if there is anything
--   --partly: also says what it would write into files that the checker refuses all the same. It never writes those: nothing would hold what is written there against the code
--   --say all: also each place that it leaves out, with why. Otherwise it only counts them
--
-- It writes what isn't written yet, and only for functions that have a name. A function that is written as an argument or an item gets its types from there, and nothing can be written for it.
-- Locals are left alone, and so is all that is written already: where that no longer fits, the checker says so.
-- A type is only named, never made up: it is one that is declared in the file or in a file that it requires. inferred.lua says how it is found and when there is none.
-- What it writes is read by the checker as it is. If that finds anything wrong, it's taken out again, and it says so. So a second run finds nothing more to write.
local outside = ...
local checker = require("annotated_lua.checker")
local errors = require("annotated_lua.errors")
local find_signatures = require("annotated_lua.signatures")
local new_inferred = require("annotated_lua.inferred")
local source_file = require("annotated_lua.source_file")
local syntax = require("annotated_lua.syntax")
local repository = require("everything.conventions")
local source_edits = outside.library("text.source_edits")

local writes, is_partly, says_all, paths, known = true, false, false, {}, {}
for index, argument in ipairs(outside.arguments) do
	if argument == "--check" then
		writes = false
	elseif argument == "--partly" then
		is_partly = true
	elseif argument == "--say" then
		says_all = outside.arguments[index + 1] == "all"
	elseif outside.arguments[index - 1] ~= "--say" then
		paths[#paths + 1] = argument
	end
end
for path in outside.input():gmatch("[^%z]+") do
	known[#known + 1] = path:find("%.lua$") and path or nil
end

local start = outside.clock()
-- texts[path]: what counts instead of what the file has, while it is worked on and after that
local texts, sources, hashes = {}, {}, {}
local function read(path)
	if not sources[path] then
		sources[path] = outside.read(path)
		hashes[path] = outside.sha256(sources[path])
	end
	local own = texts[path]
	return own or sources[path], own and outside.sha256(own) or hashes[path]
end
local cache = outside.cache()
local target, facts = nil, nil
local check = checker(repository, outside.names, known, read, false, cache, {
	wants_facts = function(path) return path == target end,
	take_facts = function(path, found) facts = path == target and found or facts end,
	find_failed = function() end, keep_failed = function() end,
})
local types = check.types

local function type_named(path, name)
	local file = check.file(path)
	if not name then
		return file and file.type_names and file.type_names() or {}
	end
	return file and file.type_named(name)
end

-- Checks a file with this text. -> its errors, its facts
local function look(path, text)
	if check.is_done(path) then
		check.forget(path)
	end
	texts[path], target, facts = text, path, nil
	check(path)
	local own = {}
	for _, one in ipairs(check.errors()) do
		own[#own + 1] = one.file == path and one or nil
	end
	return own, facts
end

local function indentation(source, at)
	local line = source:sub(1, at - 1):match("[^\n]*$")
	return line:match("^[ \t]*")
end

-- The edits that write what is decided of each function: { params = { [place] = text }, results = text or nil, is_dropped }. Where all is known, the whole signature is stated behind
-- the function; where only parameters are, each is stated in its body.
-- places: gets { from, to, one } for each: where that is in the new text
local function edits_of(source, signatures, decided, for_now)
	local edits = {}
	for index, one in ipairs(signatures) do
		local own = decided[index]
		if own and not own.is_dropped then
			local all, list, new = own.results ~= nil, {}, {}
			if one.has_self then
				list[1] = own.self
				all = all and own.self ~= nil
			end
			for place, param in ipairs(one.params) do
				local text = param.stated or own.params[place]
				all = all and text ~= nil
				list[#list + 1] = text
				if own.params[place] then
					new[#new + 1] = "is(" .. param.name .. ", " .. own.params[place] .. ")"
				end
			end
			local at, text
			if all and not one.func.vararg then
				local line_end = source:find("\n", one.statement.to, true) or #source + 1
				at = line_end - 1
				text = "\n" .. indentation(source, one.statement.from) .. "--: is_function(" .. one.name .. ", "
					.. (#list > 0 and "{ " .. table.concat(list, ", ") .. " }" or "{}") .. ", " .. own.results .. ")"
				-- Another statement on that line would stand between them.
				local after = source:sub(one.statement.to + 1, line_end - 1)
				if after:find("^%s*;?%s*$") or after:find("^%s*%-%-[^:]") then
					edits[#edits + 1] = { from_byte = at, to_byte = at, replacement = text, of = index, is_whole = true }
				else
					own.no_place = true
				end
			elseif #new > 0 and not one.func.arrow then
				local first = one.func.body[1]
				local close = #one.func.params > 0 and source:find(")", one.func.params[#one.func.params].to, true) or source:find(")", one.func.from, true)
				if one.func.vararg then
					close = source:find(")", source:find("...", close and one.func.from or 1, true), true)
				end
				local line_end = source:find("\n", close, true) or #source + 1
				if first and first.from > line_end then
					local begins = source:find("[^\n]*$", 1) and first.from
					edits[#edits + 1] = { from_byte = line_end - 1, to_byte = line_end - 1,
						replacement = "\n" .. indentation(source, begins) .. "--: " .. table.concat(new, "; "), of = index }
				elseif for_now and first then
					edits[#edits + 1] = { from_byte = close, to_byte = close, replacement = "\n--: " .. table.concat(new, "; ") .. "\n", of = index }
				else
					own.no_place = true
				end
			end
		end
	end
	table.sort(edits, function(a, b)
		if a.from_byte ~= b.from_byte then
			return a.from_byte < b.from_byte
		end
		return a.of > b.of
	end)
	return edits
end

local function results_of(inferred, func_type)
	local pack, list = func_type.results, {}
	if pack.is_never then
		return "{}"
	end
	for index, type in ipairs(pack) do
		local text, why = inferred.given(type)
		if not text then
			return nil, why, index
		end
		list[index] = text
	end
	local rest = pack.rest
	if rest and rest.packs and #rest.packs == 0 then
		return nil, { is = "unknown" }, #pack + 1
	elseif rest and rest.kind ~= "top" then
		local text, why = inferred.given(rest)
		if not text then
			return nil, why, #pack + 1
		end
		list[#list + 1] = "Rest(" .. text:gsub("^Optional(%b())$", function(inner) return inner:sub(2, -2) end) .. ")"
	end
	return #list > 0 and "{ " .. table.concat(list, ", ") .. " }" or "{}"
end

local function letters_in(text, into)
	for letter in text:gmatch("%f[%w_.]%u%d?%f[^%w_]") do
		into[letter] = (into[letter] or 0) + 1
	end
	return into
end
-- The letters that annotations around a function use, which mean the same in it, and those that stand for a type. before: the function in the source, one: as it is now
local function letters_around(before, one, signatures, decided, source)
	local taken = {}
	for index, other in ipairs(signatures) do
		if other.from <= before.from and before.to <= other.to then
			if other.whole then
				letters_in(source:sub(other.whole.from, other.whole.to), taken)
			end
			for place, param in ipairs(other.params) do
				letters_in(param.stated or decided[index].params[place] or "", taken)
			end
			letters_in(decided[index].results or "", taken)
		end
	end
	for _, named in ipairs(one.scope()) do
		letters_in(named.name, taken)
	end
	return taken
end

-- What isn't known yet of each function, from the facts of a walk. -> whether there is anything new
-- A letter that is there only once says that anything would do, which is what a function looks like that says too little: then only calls can tell.
local function decide(found, signatures, decided, source)
	local now, has_new = find_signatures(found, function(name) return check.resolve(found.path, name) end, type_named, types.NIL), false
	for index, one in ipairs(now) do
		local before, own = signatures[index], decided[index]
		local func_type, offset = found.function_type(one.func), one.has_self and 1 or 0
		if not before.whole and not own.is_dropped and func_type then
			local taken = letters_around(before, one, signatures, decided, source)
			local inferred, texts = new_inferred(types, one.scope(), taken, function(site)
				return site.file == found.path and site.node ~= nil and site.node.from >= one.func.from and site.node.to <= one.func.to
			end), {}
			own.whys = {}
			if one.has_self and not own.self then
				own.self = inferred.given(func_type.params[1])
			end
			for place, param in ipairs(one.params) do
				texts[place], own.whys[place] = inferred.handed(found.demanded(param.id) or func_type.params[place + offset], one.calls[place])
			end
			local results, why = results_of(inferred, func_type)
			own.whys.results = why
			local function count()
				local all = letters_in(results or "", {})
				for place in ipairs(one.params) do
					letters_in(texts[place] or "", all)
				end
				return all
			end
			local function is_alone(text, all)
				for letter in pairs(letters_in(text or "", {})) do
					if all[letter] < 2 and not taken[letter] then
						return true
					end
				end
				return false
			end
			for place, param in ipairs(one.params) do
				if is_alone(texts[place], count()) then
					texts[place] = nil
					local by_calls = one.calls[place] and inferred.by_calls(one.calls[place])
					texts[place] = by_calls
					own.whys[place] = not by_calls and { is = "open" } or nil
				end
				if not before.params[place].stated and not own.params[place] and texts[place] then
					own.params[place], has_new = texts[place], true
					own.how = own.how or {}
					own.how[place] = found.demanded(param.id) and "fields" or "use"
				end
			end
			if is_alone(results, count()) then
				results, own.whys.results = nil, { is = "open" }
			end
			if not own.results and results then
				own.results, has_new = results, true
			end
		end
	end
	return has_new
end


-- That something has no type yet, and not that a type is wrong. A table or a function is told what it would have to be.
local function is_missing_type(problem)
	local message = problem.message
	return message:find("needs a type$") ~= nil or message:find("isn't declared as one", 1, true) ~= nil and message:find(" is used as an? ") ~= nil
		or message:find("is a function that isn't declared as one", 1, true) ~= nil
end

-- What an error of the new text is about: the function that it is in, or whose annotation it is in, of those that have an edit; the innermost
local function find_blamed(problem, edits, signatures)
	local shift, best = 0, nil
	for _, edit in ipairs(edits) do
		local from = edit.from_byte + shift + 1
		if problem.from >= from and problem.from <= from + #edit.replacement then
			return edit.of
		end
		shift = shift + #edit.replacement
		if from <= problem.from then
			-- What is behind this edit moved by it.
			problem.moved = shift
		end
	end
	local at = problem.from - (problem.moved or 0)
	for _, edit in ipairs(edits) do
		local one = signatures[edit.of]
		if one.from <= at and at <= one.to and (not best or signatures[best].from < one.from) then
			best = edit.of
		end
	end
	return best
end

local counts = { files = 0, functions = 0, written = 0, params = 0, results = 0, primitive = 0, unnamed = 0, stated = 0 }
local whys, places = {}, {}
local function work(path)
	local problems, found = look(path, nil)
	local source = read(path)
	if not found then
		return nil, problems
	end
	local first_count = #problems
	local signatures, unnamed = find_signatures(found, function(name) return check.resolve(path, name) end, type_named, types.NIL)
	local decided = {}
	for index in ipairs(signatures) do
		decided[index] = { params = {} }
	end
	-- Only errors that weren't there count against what is written: that a type is missing isn't one of them.
	local function key(problem)
		return (problem.message:gsub("%d+", "0"))
	end
	local known_before = {}
	for _, one in ipairs(problems) do
		known_before[key(one)] = (known_before[key(one)] or 0) + 1
	end
	local function new_errors(list)
		local seen, new = {}, {}
		for _, one in ipairs(list) do
			seen[key(one)] = (seen[key(one)] or 0) + 1
			if not (first_count > 0 and is_missing_type(one)) and seen[key(one)] > (known_before[key(one)] or 0) then
				new[#new + 1] = one
			end
		end
		return new
	end

	-- What is found is put in for the next look, as the results of a function and what it hands on can depend on it.
	local round, has_new = 0, decide(found, signatures, decided, source)
	local text = source
	while has_new and round < 8 do
		round = round + 1
		local edits = edits_of(source, signatures, decided, true)
		text = source_edits.apply(source, edits) or source
		local now
		problems, now = look(path, text)
		if not now then
			break
		end
		local has_refused = false
		for _, one in ipairs(new_errors(problems)) do
			local of = find_blamed(one, edits, signatures)
			local own = of and decided[of]
			if own and not own.is_dropped and not own.is_struck then
				-- It may have been found while less was known, so it is looked at once more.
				own.strikes = (own.strikes or 0) + 1
				has_refused, own.is_struck, own.is_dropped, own.dropped_for = true, true, own.strikes > 1, one.message
				own.params, own.results = {}, nil
			end
		end
		has_new = decide(now, signatures, decided, source) or has_refused
		for _, own in ipairs(decided) do
			own.is_struck = nil
		end
	end

	-- As it is written: what a look on the way took for possible has to hold without what can't be written.
	local edits
	for _ = 1, #signatures + 1 do
		edits = edits_of(source, signatures, decided, false)
		text = source_edits.apply(source, edits) or source
		problems = #edits > 0 and look(path, text) or look(path, nil)
		local wrong = new_errors(problems)
		if #wrong == 0 or #edits == 0 then
			break
		end
		local has_dropped = false
		for _, one in ipairs(wrong) do
			local of = find_blamed(one, edits, signatures)
			if of and not decided[of].is_dropped then
				has_dropped, decided[of].is_dropped, decided[of].dropped_for = true, true, one.message
			end
		end
		if not has_dropped then
			-- It shows somewhere else than in what it comes from, so the last half of what is left goes.
			for index = math.floor(#edits / 2) + 1, #edits do
				decided[edits[index].of].is_dropped, decided[edits[index].of].dropped_for = true, wrong[1].message
			end
		end
	end
	return { source = source, text = text, edits = edits, signatures = signatures, decided = decided, problems = problems, unnamed = unnamed, before = first_count }
end

local PRIMITIVE = { Number = true, String = true }
local function say(result, path)
	counts.unnamed = counts.unnamed + result.unnamed
	local is_edited, has_place = {}, {}
	for _, edit in ipairs(result.edits) do
		is_edited[edit.of], has_place[edit.of] = edit, true
		counts.written = counts.written + 1
		outside.print(("%s:%d: %s"):format(path, source_file.line(result.source, result.signatures[edit.of].from), (edit.replacement:gsub("^%s*", ""))))
	end
	for index, one in ipairs(result.signatures) do
		local own, edit = result.decided[index], is_edited[index]
		counts.functions = counts.functions + 1
		counts.stated = counts.stated + (one.whole and 1 or 0)
		local where = path .. ":" .. source_file.line(result.source, one.from) .. ": " .. one.name
		local bare = 0
		local function note(text)
			for word in text:gmatch("%a[%w_%.]*") do
				bare = bare + (PRIMITIVE[word] and 1 or 0)
			end
		end
		for place in ipairs(one.params) do
			if edit and own.params[place] then
				counts.params = counts.params + 1
				note(own.params[place])
			end
		end
		if edit and edit.is_whole and own.results ~= "{}" then
			counts.results = counts.results + 1
			note(own.results)
		end
		counts.primitive = counts.primitive + bare
		if bare >= 3 then
			places[#places + 1] = { bare = bare, text = where .. ": " .. edit.replacement:gsub("^%s*", "") }
		end
		local function leave(what, why)
			whys[why.is] = (whys[why.is] or 0) + 1
			if says_all then
				outside.print(("left  %s: %s: %s%s"):format(where, what, why.is, why.detail and ": " .. why.detail or ""))
			end
		end
		if not one.whole then
			if own.is_dropped then
				leave("all", { is = "refused", detail = own.dropped_for })
			else
				for place, param in ipairs(one.params) do
					if not param.stated and not own.params[place] then
						leave(param.name, own.whys and own.whys[place] or { is = "unknown" })
					end
				end
				if not own.results then
					leave("results", own.whys and own.whys.results or { is = "unknown" })
				end
				if own.no_place then
					leave("all", { is = "no place", detail = "it is written on one line, and not all of it is known" })
				end
			end
		end
	end
end

-- Those that a file requires come before it, as what is written there can say more of what it does.
local order, is_wanted, is_seen = {}, {}, {}
for _, path in ipairs(paths) do
	is_wanted[path] = true
end
local function visit(path)
	if is_seen[path] then
		return
	end
	is_seen[path] = true
	for _, one in ipairs(syntax.required(read(path)) or {}) do
		local other = check.resolve(path, one.name or one)
		if other then
			visit(other)
		end
	end
	order[#order + 1] = is_wanted[path] and path or nil
end
for _, path in ipairs(paths) do
	visit(path)
end

local failures, refused, changed = 0, {}, 0
for _, path in ipairs(order) do
	local result, problems = work(path)
	counts.files = counts.files + 1
	if not result then
		failures = failures + 1
		outside.print_error(path .. ": " .. (problems[1] and problems[1].message or "it can't be checked"))
	else
		local is_good = #result.problems == 0
		if is_good or is_partly then
			say(result, path)
		end
		if not is_good then
			refused[#refused + 1] = ("%s: %d errors, %d before"):format(path, #result.problems, result.before)
			if not is_partly then
				look(path, nil)
			end
		elseif #result.edits > 0 then
			changed = changed + 1
			if writes then
				local disk = outside.programs().files
				local good, why = source_edits.put(disk, outside.sha256, assert(disk.written(path)), hashes[path], result.text)
				if not good then
					failures = failures + 1
					outside.print_error(path .. ": " .. why)
				end
			end
		end
	end
end
if cache then
	cache.finish()
end
table.sort(places, function(a, b)
	if a.bare ~= b.bare then
		return a.bare > b.bare
	end
	return a.text < b.text
end)
for index = 1, says_all and math.min(#places, 60) or 0 do
	outside.print(("bare  %d %s"):format(places[index].bare, places[index].text))
end
for _, text in ipairs(refused) do
	outside.print("refused " .. text)
end
local reasons = {}
for is, count in require("annotated_lua.in_order")(whys) do
	reasons[#reasons + 1] = count .. " " .. is
end
outside.print(("types written: %d files, %d of them %s, %d refused; %d functions with a name, %d stated before, %d without a name; %d annotations, with %d parameters and %d results, and %d times Number or String; left out: %s; %.2f s"):format(
	counts.files, changed, writes and "changed" or "would change", #refused, counts.functions, counts.stated, counts.unnamed, counts.written, counts.params, counts.results, counts.primitive,
	#reasons > 0 and table.concat(reasons, ", ") or "nothing", outside.clock() - start))
return failures == 0 and (writes or changed == 0)
