-- Reads the headers and claims of a library, and derives how its functions are called. Files are read by a function that is
-- passed in, so this works on any machine that has these files.
--
-- library(entry, read, platform) -> a Library, or nil and a Trouble. entry: see binding_cache.lua. read(path) -> the bytes of a file, or nil;
--   platform: a name of c_platform.lua
-- library:derive(names, version) -> a Derived, see call_plan_builder.lua. version?: the available one, or "" if unknown.
--   Without it, the version of the entry
-- library:callable() -> the names of all functions, cases of functions, and structs that can be used
-- library:teller() -> { name, before }: the function that reports the library's version, and the text before the number;
--   or nil
-- library:problems(derived, file, places) -> the missing facts, in the form of lua/annotated_lua/source_file.lua. file: the one that
--   requests the names, places: the position of each name in it
local comments = require("bind.comments")
local claims = require("bind.claims")
local declarations = require("bind.declarations")
local derive = require("bind.call_plan_builder")
local expressions = require("bind.expressions")
local kept = require("bind.binding_cache")
local platforms = require("bind.c_platform")
local preprocess = require("bind.preprocess")
local source_file = require("annotated_lua.source_file")

local resolve = expressions.resolve

--: local Entry = kept.Entry
--: local Type = expressions.Type
--: local Header = declarations.Header
--: local Claim = claims.Claim
--: local Derived = derive.Derived
--: local Missing = derive.Missing
--: Trouble = { file = String, at = Number, message = String }
--: local Span = kept.Span
--: local Where = source_file.CodePlace
--: local Problem = source_file.CodeProblem

local Library = {}
Library.__index = Library

-- Whether a type is `char **`, with or without `const`.
local function is_list_of_texts(type)
	--: is(type, Type)
	--: returns(Boolean)
	local inner = resolve(type).to
	local text = inner and resolve(inner).to
	return text ~= nil and resolve(text).kind == "integer" and resolve(text).size == 1
end

-- Claims from comments in the header itself.
local function from_comments(header, list)
	--: is(header, Header); is(list, List(Claim))
	--: returns()
	for _, file in ipairs(header.files) do
		local reader = file.reader
		for _, comment in ipairs(reader and reader.comments or {}) do
			local text = file.text:sub(comment.from + 3, comment.to - 2)
			local name = comments.name(text)
			local fn = name and header.functions[name]
			if name and fn then
				local params, lists = {}, {}
				--: is(lists, Map(String, Boolean))
				for index, param in ipairs(fn.type.params or {}) do
					params[index] = param.name or "_" .. index
					lists[param.name or ""] = is_list_of_texts(param.type)
				end
				local result = fn.type.to
				lists["result"] = result ~= nil and is_list_of_texts(result)
				local lines = { "--: function c." .. name .. "(" .. table.concat(params, ", ") .. ")",
					"--: from(\"the header's comments\", \"" .. (file.path:match("[^/]*$") or "") .. "\")" }
				for _, line in ipairs(comments.read(text, params, lists)) do
					if not line:find("?", 1, true) then
						lines[#lines + 1] = "--: " .. line
					end
				end
				lines[#lines + 1] = "--: end"
				for _, claim in ipairs(claims.read(file.path, table.concat(lines, "\n")) or {}) do
					list[#list + 1] = claim
				end
			end
		end
	end
end

function Library:derive(names, version)
	--: is(names, List(String)); is(version, Optional(String))
	--: returns(Derived)
	return derive({ header = self.header, claims = self.claims, version = version ?? self.entry.version, names = names,
		platform = self.platform })
end

-- Everything that can be requested by name, except constants.
function Library:names()
	local seen, names = {}, {}
	for name in pairs(self.header.functions) do
		seen[name] = true
	end
	for _, claim in ipairs(self.claims) do
		if claim.subject:find(".", 1, true) then
			seen[claim.subject] = true
		end
	end
	for _, name in ipairs(self:derive({}).fields()) do
		seen[name] = true
	end
	for name in pairs(seen) do
		names[#names + 1] = name
	end
	table.sort(names)
	return names
end

function Library:callable()
	local derived = self:derive(self:names())
	local is_missing, names = {}, {}
	--: is(is_missing, Map(String, Boolean))
	for _, missing in ipairs(derived.missing) do
		is_missing[missing.name] = true
	end
	for _, name in ipairs(self:names()) do
		if not is_missing[name] then
			names[#names + 1] = name
		end
	end
	return names
end

function Library:teller()
	for _, claim in ipairs(self.claims) do
		local prefix = claim.arguments[2]
		if claim.name == "tells_version" and prefix then
			return { name = claim.subject, before = prefix.text }
		end
	end
	return nil
end

-- How messages name the places where a fact was looked for.
function Library:sources(header)
	--: is(header, Optional(String))
	--: returns(String)
	local names = {}
	if header then
		names[1] = header:match("[^/]*$")
	else
		for index, path in ipairs(self.entry.headers) do
			names[index] = path
		end
	end
	for _, path in ipairs(self.entry.claims) do
		names[#names + 1] = path:match("[^/]*$") or path
	end
	return #names > 0 and table.concat(names, ", ") or "nothing"
end

function Library:problems(derived, file, places)
	--: is(derived, Derived); is(file, String); is(places, Map(String, Span))
	--: returns(List(Problem))
	-- places_of: the places of each problem, by the missing name
	local problems, by_name, places_of = {}, {}, {}
	--: is(problems, List(Problem)); is(by_name, Map(String, Problem)); is(places_of, Map(String, List(Where)))
	local counts = {}
	--: is(counts, Map(String, Number))
	for _, missing in ipairs(derived.missing) do
		local name = missing.name
		local found = places_of[name]
		local place = missing.from > 0 ? (self.header:place(missing.from, missing.to)) : nil
		-- Claims for other versions only explain what is missing.
		local count = (counts[missing.name] or 0) + (missing.is_old ? 0 : 1)
		counts[missing.name] = count
		if not found then
			local own = places[missing.name] or { from = 1, to = 1 }
			local new = { file = file, from = own.from, to = own.to, message = "`" .. missing.name
				.. "` can't be used: " .. missing.question, text = "looked in " .. self:sources(place and place.file) }
			--: is(new, Problem)
			by_name[name] = new
			places_of[name] = {}
			found = places_of[name]
			problems[#problems + 1] = new
		end
		local answers = missing.answers ~= "" and ": " .. missing.answers or ""
		if place then
			found[#found + 1] = { file = place.file, from = place.from, to = place.to,
				text = count == 1 and (answers ~= "" and "a claim that says it" .. answers or nil) or missing.question .. answers }
		end
		for index, claim in ipairs(missing.claims) do
			local where = { file = claim.file, from = claim.from, to = claim.to,
				text = index == 1 and missing.is_old and missing.question or nil }
			--: is(where, Where)
			found[#found + 1] = where
		end
	end
	for name, problem in pairs(by_name) do
		problem.places = places_of[name]
		local more = (counts[name] or 1) - 1
		if more > 0 then
			problem.message = problem.message .. ", and " .. more .. (more == 1 and " more fact is" or " more facts are")
				.. " missing"
		end
	end
	return problems
end

local function trouble_of(file, at, message)
	--: is(file, String); is(at, Number); is(message, String)
	--: returns(Trouble)
	local trouble = { file = file, at = at, message = message }
	--: is(trouble, Trouble)
	return trouble
end

return function(entry, read, platform_name)
	--: is(entry, Entry); is(read, Function({ String }, { Optional(String) })); is(platform_name, String)
	local platform = platforms.get(platform_name)
	local defines, directories = {}, {}
	--: is(defines, Map(String, String)); is(directories, List(String))
	for name, value in pairs(platform.defines) do
		defines[name] = value
	end
	for name, value in pairs(entry.defines) do
		defines[name] = value
	end
	for _, directory in ipairs(entry.directories) do
		-- The C library's headers, which differ between platforms.
		local before = directory:match("^(.*)LIBC/$")
		for _, own in ipairs(before and platform.directories or {}) do
			directories[#directories + 1] = (before or "") .. own
		end
		if not before then
			directories[#directories + 1] = directory:gsub("ARCH", platform.architecture)
		end
	end
	local headers, trouble = preprocess({ read = read, directories = directories, main = entry.headers, defines = defines,
		evaluate = declarations.evaluator(platform) })
	if not headers then
		return nil, trouble_of(trouble and trouble.file or "", trouble and trouble.at or 1, trouble and trouble.message or "")
	end
	local header = declarations.read(headers, platform)
	local list = {}
	--: is(list, List(Claim))
	for _, path in ipairs(entry.claims) do
		local text = read(path)
		if not text then
			return nil, trouble_of(path, 1, "this file of claims doesn't exist")
		end
		local own, wrong = claims.read(path, text)
		if not own then
			return nil, trouble_of(path, wrong and wrong.at or 1, wrong and wrong.message or "")
		end
		for _, claim in ipairs(own) do
			list[#list + 1] = claim
		end
	end
	from_comments(header, list)
	return setmetatable({ entry = entry, header = header, claims = list, platform = platform.name }, Library), nil
end
