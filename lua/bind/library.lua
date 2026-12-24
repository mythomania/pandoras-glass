-- From what is known of a library to how its functions are called: reads the headers and the claims, and derives. Files
-- are read by a function that is handed in, so this works on any machine with nothing but these files.
--
-- library(entry, read, architecture) -> a Library_, or nil and a Trouble. read(path) -> the bytes of a file, or nil;
--   architecture: "x86_64" or "aarch64"
-- library:derive(names, version) -> a Derived, see derive.lua. version?: which one is there, or "" if nothing says it.
--   Without it, the one that the entry is for
-- library:callable() -> the names of all functions, cases of functions, and structs that can be used
-- library:teller() -> the function that says the library's version, and what stands before the number there, or nil
-- library:problems(derived, file, places) -> what is missing, in the form of check/source_file.lua. file: the one that
--   asks for the names, places: where each name is in it
local comments = require("bind.comments")
local claims = require("bind.claims")
local declarations = require("bind.declarations")
local derive = require("bind.derive")
local expressions = require("bind.expressions")
local preprocess = require("bind.preprocess")

local resolve = expressions.resolve

--: Entry = { name = String, version = String, headers = List(String), directories = List(String),
--:     defines = Map(String, String), claims = List(String), root = String, kept = String,
--:     builds = Map(String, Map(String, String)) }
--   version: as claims name it, such as "harfbuzz 15.2.0". directories: each ends in "/", and "ARCH" in it stands for the
--     architecture. defines: what the build of the library defines. claims: paths of files. root: ends in "/"; the files
--     that are named here are below it. kept: the path of what was derived before, see kept.lua, with "ARCH", or "".
--     builds: for a library that can't say its version: by architecture and build id, or for a file by its digest
--: local Type = expressions.Type
--: local Header = declarations.Header
--: local Claim = claims.Claim
--: local Derived = derive.Derived
--: local Missing = derive.Missing
--: Trouble = { file = String, at = Number, message = String }
--: Span = { from = Number, to = Number }
--: Where = { file = Optional(String), from = Number, to = Number, text = Optional(String) }
--: Problem = { file = String, from = Number, to = Number, message = String, text = Optional(String), places = List(Where) }

-- What compilers define by themselves, for these two. __GNUC__ is old enough that headers use no extension for which
-- this one would be needed.
local DEFINES = { __GNUC__ = "4", __GNUC_MINOR__ = "2", __STDC__ = "1", __STDC_VERSION__ = "201112L", __LP64__ = "1",
	_LP64 = "1", __SIZEOF_LONG__ = "8", __CHAR_BIT__ = "8", __BYTE_ORDER__ = "1234", __ORDER_LITTLE_ENDIAN__ = "1234",
	__ORDER_BIG_ENDIAN__ = "4321", __linux__ = "1", __unix__ = "1", __STDC_HOSTED__ = "1" }

local Library = {}
Library.__index = Library

-- Whether a type is `char **`, with or without `const`.
local function is_list_of_texts(type)
	--: is(type, Type)
	local inner = resolve(type).to
	local text = inner and resolve(inner).to
	return text ~= nil and resolve(text).kind == "integer" and resolve(text).size == 1
end

-- Claims from comments in the header itself.
local function from_comments(header, list)
	--: is(header, Header); is(list, List(Claim))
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
	return derive({ header = self.header, claims = self.claims, version = version ?? self.entry.version, names = names })
end

-- All that somebody could ask for by name, but constants.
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
			return claim.subject, prefix.text
		end
	end
	return nil, nil
end

-- What to call the files in which a fact was looked for.
function Library:sources(header)
	--: is(header, Optional(String))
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
	local problems, by_name = {}, {}
	--: is(problems, List(Problem)); is(by_name, Map(String, Problem))
	local counts = {}
	--: is(counts, Map(String, Number))
	for _, missing in ipairs(derived.missing) do
		local problem = by_name[missing.name]
		local place = missing.from > 0 ? (self.header:place(missing.from, missing.to)) : nil
		-- Old claims explain what is missing, and aren't a fact of their own.
		local count = (counts[missing.name] or 0) + (missing.is_old ? 0 : 1)
		counts[missing.name] = count
		if not problem then
			local own = places[missing.name] or { from = 1, to = 1 }
			local new = { file = file, from = own.from, to = own.to, message = "`" .. missing.name
				.. "` can't be used: " .. missing.question, text = "looked in " .. self:sources(place and place.file), places = {} }
			--: is(new, Problem)
			problem = new
			by_name[missing.name] = new
			problems[#problems + 1] = new
		end
		local answers = missing.answers ~= "" and ": " .. missing.answers or ""
		if place then
			problem.places[#problem.places + 1] = { file = place.file, from = place.from, to = place.to,
				text = count == 1 and (answers ~= "" and "a claim that says it" .. answers or nil) or missing.question .. answers }
		end
		for index, claim in ipairs(missing.claims) do
			problem.places[#problem.places + 1] = { file = claim.file, from = claim.from, to = claim.to,
				text = index == 1 and missing.is_old and missing.question or nil }
		end
	end
	for name, problem in pairs(by_name) do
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
	local trouble = { file = file, at = at, message = message }
	--: is(trouble, Trouble)
	return trouble
end

return function(entry, read, architecture)
	--: is(entry, Entry); is(read, Function({ String }, { Optional(String) })); is(architecture, String)
	local is_unsigned = architecture == "aarch64"
	local defines, directories = { ["__" .. architecture .. "__"] = "1" }, {}
	for name, value in pairs(DEFINES) do
		defines[name] = value
	end
	for name, value in pairs(entry.defines) do
		defines[name] = value
	end
	if is_unsigned then
		defines["__CHAR_UNSIGNED__"] = "1"
	end
	for index, directory in ipairs(entry.directories) do
		directories[index] = directory:gsub("ARCH", architecture)
	end
	local headers, trouble = preprocess({ read = read, directories = directories, main = entry.headers, defines = defines,
		evaluate = declarations.evaluator(is_unsigned) })
	if not headers then
		return nil, trouble_of(trouble and trouble.file or "", trouble and trouble.at or 1, trouble and trouble.message or "")
	end
	local header = declarations.read(headers, is_unsigned)
	local list = {}
	--: is(list, List(Claim))
	for _, path in ipairs(entry.claims) do
		local text = read(path)
		if not text then
			return nil, trouble_of(path, 1, "this file of claims isn't there")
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
	return setmetatable({ entry = entry, header = header, claims = list }, Library), nil
end
