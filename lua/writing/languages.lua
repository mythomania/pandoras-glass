-- The languages that texts can be in, as data: how one recognizes a text of each, and what there is to color it with.
--
--   languages.shipped(directory, libraries) -> those that come with the program. directory: data/languages; libraries: where their grammars are
--   languages.of(list, name, text) -> the first that a file with this name is in, by its ending or its whole name, or else by its first line ("#!/bin/sh"). nil if none is
--   languages.called(list, name) -> the one that has this name, or that a text calls so, as after ``` in Markdown
--
-- A person's own come before the shipped ones in a list, so theirs count. One takes a line of data; to be colored, also the library of a grammar for tree-sitter, and queries that name what is in it.
local M = {}

-- file: a library that has this function. queries: files that follow each other, for what is colored: of several patterns about the same place the last one counts, or the first one if first_wins says so.
-- inner: a file for parts in other languages, and within: the names of those that can occur there. is_shipped: whether somebody has looked at its code
--: Grammar = { file = String, symbol = String, queries = List(String), first_wins = Boolean, inner = Optional(String), within = List(String), is_shipped = Boolean }
-- name: what the program knows it by; label: for people. endings: of names of files, without the dot; files: whole names; programs: after "#!"; also: what else texts call it.
-- line: what makes the rest of a line a comment; around: what a comment is between. is_hidden: only for parts of others
--: Language = { name = String, label = String, endings = List(String), files = List(String), programs = List(String), also = List(String), line = Optional(String), around = Optional(List(String)), grammar = Optional(Grammar), is_hidden = Boolean }

--: Said = { name = String, label = String, endings = Optional(String), files = Optional(String), programs = Optional(String), also = Optional(String), line = Optional(String), around = Optional(List(String)), queries = String, first_wins = Optional(Boolean), inner = Optional(Boolean), within = Optional(String), is_hidden = Optional(Boolean) }
local ALL = "lua c javascript typescript tsx python rust nix bash html css json"
-- queries: "of" is of the language of that name.
local SAID = {
	{ name = "lua", label = "Lua", endings = "lua rockspec", programs = "lua luajit", line = "--", around = { "--[[", "]]" }, queries = "highlights ours" },
	{ name = "c", label = "C", endings = "c h", line = "//", around = { "/*", "*/" }, queries = "highlights ours" },
	{ name = "javascript", label = "JavaScript", endings = "js mjs cjs jsx", programs = "node bun deno", also = "js jsx", line = "//", around = { "/*", "*/" }, queries = "highlights highlights-jsx highlights-params ours" },
	{ name = "typescript", label = "TypeScript", endings = "ts mts cts", also = "ts", line = "//", around = { "/*", "*/" }, queries = "javascript/highlights javascript/ours highlights ours" },
	{ name = "tsx", label = "TypeScript with elements", endings = "tsx", line = "//", around = { "/*", "*/" }, queries = "javascript/highlights javascript/highlights-jsx javascript/ours typescript/highlights typescript/ours" },
	{ name = "python", label = "Python", endings = "py pyi pyw", files = "SConstruct SConscript", programs = "python python3", also = "py", line = "#", queries = "highlights ours" },
	{ name = "rust", label = "Rust", endings = "rs", also = "rs", line = "//", around = { "/*", "*/" }, queries = "highlights ours", inner = true, within = "rust" },
	{ name = "nix", label = "Nix", endings = "nix", line = "#", around = { "/*", "*/" }, queries = "ours highlights", first_wins = true, inner = true, within = "bash" },
	{ name = "bash", label = "Shell", endings = "sh bash zsh ksh", files = ".bashrc .bash_profile .profile .zshrc PKGBUILD APKBUILD", programs = "sh bash zsh ksh dash", also = "sh shell zsh", line = "#", queries = "highlights ours" },
	{ name = "html", label = "HTML", endings = "html htm xhtml", around = { "<!--", "-->" }, queries = "highlights ours", inner = true, within = "javascript css" },
	{ name = "css", label = "CSS", endings = "css", around = { "/*", "*/" }, queries = "highlights ours" },
	{ name = "json", label = "JSON", endings = "json jsonc webmanifest geojson", files = "flake.lock", also = "jsonc", queries = "highlights ours" },
	{ name = "markdown", label = "Markdown", endings = "md markdown", also = "md", queries = "highlights ours", inner = true, within = "markdown_inline " .. ALL },
	{ name = "markdown_inline", label = "Markdown", queries = "highlights ours", inner = true, within = "html", is_hidden = true },
}
--: is(SAID, List(Said))

local function words(text)
	--: is(text, Optional(String))
	local out = {} --: is(out, List(String))
	for word in (text or ""):gmatch("%S+") do out[#out + 1] = word end
	return out
end
--: is_function(words, { Optional(String) }, { List(String) })

function M.shipped(directory, libraries)
	--: is(directory, String); is(libraries, String)
	local out = {} --: is(out, List(Language))
	for i, said in ipairs(SAID) do
		local name = said.name
		local queries = words(said.queries)
		for j, query in ipairs(queries) do queries[j] = directory .. "/" .. (query:find("/", 1, true) and query or name .. "/" .. query) .. ".scm" end
		out[i] = { name = name, label = said.label, endings = words(said.endings), files = words(said.files), programs = words(said.programs), also = words(said.also), line = said.line, around = said.around,
			grammar = { file = libraries .. "/" .. name .. ".so", symbol = "tree_sitter_" .. name, queries = queries, first_wins = said.first_wins or false,
				inner = said.inner and directory .. "/" .. name .. "/injections.scm" or nil, within = words(said.within), is_shipped = true }, is_hidden = said.is_hidden or false }
	end
	return out
end
--: is_function(M.shipped, { String, String }, { List(Language) })

local function has(list, wanted)
	--: is(list, List(String)); is(wanted, String)
	for _, one in ipairs(list) do if one == wanted then return true end end
	return false
end

function M.of(list, name, text)
	--: is(list, List(Language)); is(name, String); is(text, String)
	name = name:match("[^/]*$") or name
	for _, one in ipairs(list) do if has(one.files, name) then return one end end
	-- The longest ending that somebody knows: "d.ts" before "ts".
	local at = name:find(".", 1, true)
	while at do
		local ending = name:sub(at + 1):lower()
		for _, one in ipairs(list) do if has(one.endings, ending) then return one end end
		at = name:find(".", at + 1, true)
	end
	local line = text:match("^#!([^\n]*)")
	if not line then return nil end
	-- "#!/usr/bin/env -S lua5.1 -e": the first that is neither env nor an option.
	for word in line:gmatch("%S+") do
		local program = word:match("[^/]*$") or word
		if program ~= "env" and not program:find("^%-") and not program:find("=", 1, true) then
			for _, one in ipairs(list) do if has(one.programs, program) or has(one.programs, (program:gsub("[%d.]+$", ""))) then return one end end
			return nil
		end
	end
	return nil
end
--: is_function(M.of, { List(Language), String, String }, { Optional(Language) })

function M.called(list, name)
	--: is(list, List(Language)); is(name, String)
	name = name:lower()
	for _, one in ipairs(list) do if one.name == name then return one end end
	for _, one in ipairs(list) do if has(one.also, name) then return one end end
	return nil
end
--: is_function(M.called, { List(Language), String }, { Optional(Language) })

return M
