-- The languages that texts can be in, as data: how one recognizes a text of each, and what there is to color it with.
--
--   languages.shipped(directory, libraries, ending) -> those that come with the program. directory: data/languages; libraries: where their grammars are, each a file named like its language with this ending
--   languages.of(list, name, text) -> the first that a file with this name is in, by its ending or its whole name, or else by its first line ("#!/bin/sh"). nil if none is. Then the one around it, if
--     its name tells that, too: "page.html.j2" is a template for HTML
--   languages.called(list, name) -> the one that has this name, or that a text calls so, as after ``` in Markdown
--
-- A person's own come before the shipped ones in a list, so theirs count. One takes a line of data; to be colored, also the library of a grammar for tree-sitter, and queries that name what is in it.
local line_edits = require("text.line_edits")
local shipped = require("writing.shipped_languages")
local texts = require("unicode.texts")

local M = {}

-- file: a library that has this function, as it is or packed by gzip. queries: those there are of these files that follow each other, for what is colored: of several patterns about the same place the last one counts, or the first one if first_wins says so.
-- inner: a file, if it's there, for parts in other languages, and within: the names of those that nearly every text has, so that they are there from the start. is_shipped: whether somebody has looked at its code
-- outline: a file with a query for the names of what a text defines (writing.outlines)
-- short_strings: the quotes of strings that end on their line, though the grammar reads on; "" if there are none
--: Grammar = { file = String, symbol = String, queries = List(String), first_wins = Boolean, inner = String, within = List(String), is_shipped = Boolean, short_strings = Optional(String), outline = Optional(String) }
-- name: what the program knows it by; label: for people. endings: of names of files, without the dot; files: whole names; programs: after "#!"; also: what else texts call it.
-- blocks: how they are written, nil: only with brackets. line: what makes the rest of a line a comment; around: what a comment is between. is_hidden: only for parts of others. is_template: a text in it is mostly one in another language
--: Language = { name = String, label = String, endings = List(String), files = List(String), programs = List(String), also = List(String), line = Optional(String), around = Optional(List(String)), grammar = Optional(Grammar), is_hidden = Boolean, is_template = Boolean, blocks = Optional(line_edits.Blocks) }


local function words(text)
	--: is(text, Optional(String))
	local out = {} --: is(out, List(String))
	for word in (text or ""):gmatch("%S+") do out[#out + 1] = word end
	return out
end
--: is_function(words, { Optional(String) }, { List(String) })

function M.shipped(directory, libraries, ending)
	--: is(directory, String); is(libraries, String); is(ending, String)
	local out = {} --: is(out, List(Language))
	for i, said in ipairs(shipped.all) do
		local name = said.name
		local queries = words(said.queries or "highlights ours")
		for j, query in ipairs(queries) do queries[j] = directory .. "/" .. (query:find("/", 1, true) and query or name .. "/" .. query) .. ".scm" end
		out[i] = { name = name, label = said.label, endings = words(said.endings), files = words(said.files), programs = words(said.programs), also = words(said.also), line = said.line, around = said.around,
			grammar = { file = libraries .. "/" .. name .. ending, symbol = "tree_sitter_" .. name:gsub("%-", "_"), queries = queries, first_wins = said.first_wins or false,
				inner = directory .. "/" .. name .. "/injections.scm", within = words(said.within), is_shipped = true, short_strings = said.short_strings, outline = shipped.outlined:find(" " .. name .. " ", 1, true) and directory .. "/" .. (said.outline or name) .. "/outline.scm" or nil }, is_hidden = said.is_hidden or false, is_template = said.is_template or false,
			blocks = (said.opens or said.heads or said.closes) and { opens = words(said.opens), heads = words(said.heads), closes = words(said.closes) } or nil }
	end
	return out
end
--: is_function(M.shipped, { String, String, String }, { List(Language) })

local function has(list, wanted)
	--: is(list, List(String)); is(wanted, String)
	for _, one in ipairs(list) do if one == wanted then return true end end
	return false
end

local function by_name(list, name)
	--: is(list, List(Language)); is(name, String)
	for _, one in ipairs(list) do if has(one.files, name) then return one, name:match("^(.+)%.[^.]*$") end end
	-- The longest ending that somebody knows: "d.ts" before "ts".
	local before, after = name:match("^([^.]*)%.(.*)$")
	while before and after do
		local ending = texts.fold(after)
		for _, one in ipairs(list) do if has(one.endings, ending) then return one, before end end
		local more, rest = after:match("^([^.]*)%.(.*)$")
		before, after = more and before .. "." .. more, rest
	end
	return nil, nil
end
--: is_function(by_name, { List(Language), String }, { Optional(Language), Optional(String) })

function M.of(list, name, text)
	--: is(list, List(Language)); is(name, String); is(text, String)
	local language, rest = by_name(list, name:match("[^/]*$") or name)
	if language then return language, language.is_template and rest and by_name(list, rest) or nil end
	local line = text:match("^#!([^\n]*)")
	if not line then return nil, nil end
	-- "#!/usr/bin/env -S lua5.1 -e": the first that is neither env nor an option.
	for word in line:gmatch("%S+") do
		local program = word:match("[^/]*$") or word
		if program ~= "env" and not program:find("^%-") and not program:find("=", 1, true) then
			for _, one in ipairs(list) do if has(one.programs, program) or has(one.programs, (program:gsub("[%d.]+$", ""))) then return one, nil end end
			return nil, nil
		end
	end
	return nil, nil
end
--: is_function(M.of, { List(Language), String, String }, { Optional(Language), Optional(Language) })

function M.called(list, name)
	--: is(list, List(Language)); is(name, String)
	name = texts.fold(name)
	for _, one in ipairs(list) do if one.name == name then return one end end
	for _, one in ipairs(list) do if has(one.also, name) then return one end end
	return nil
end
--: is_function(M.called, { List(Language), String }, { Optional(Language) })

return M
