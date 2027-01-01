-- The languages of texts: how to recognize them, and the tree-sitter grammars that highlight them.
--
-- In a list of languages, those of the user come before the built-in ones, so that they take precedence.
local line_edits = require("text.line_edits")
local built_in_languages = require("writing.shipped_languages")
local text_operations = require("unicode.text_operations")

local M = {}

-- library_path: The library with the parser, which can be compressed with gzip. function_name: Its function that returns the language.
-- highlight_query_paths: The existing files are concatenated. first_pattern_wins: If several patterns match the same node, use the first
-- one instead of the last one. injection_query_path: The query for parts in other languages, if the file exists.
-- commonly_injected_languages: The names of languages that most texts contain, so that they are loaded from the start.
-- is_shipped: The library comes with the app and its code was reviewed. Any other library is only loaded after the process has restricted
-- itself with Landlock and seccomp, so never on Windows.
-- single_line_string_quotes: The quotes of strings that have to end on their line although the grammar continues them; "" if there are
-- none. outline_query_path: The query for writing.outlines.
--: Grammar = { library_path = String, function_name = String, highlight_query_paths = List(String), first_pattern_wins = Boolean, injection_query_path = String, commonly_injected_languages = List(String), is_shipped = Boolean, single_line_string_quotes = Optional(String), outline_query_path = Optional(String) }
-- display_name: For the user. file_extensions: Without the first dot, such as "d.ts". interpreter_names: Programs in the first line of a
-- script. aliases: Other names, as they are used after ``` in Markdown. line_comment_marker: What starts a comment up to the end of the
-- line. block_comment_markers: The start and end of a comment. is_hidden: It's only used within other languages. is_template: Most texts
-- are templates for another language. block_words: nil if blocks are only written with brackets.
--: Language = { name = String, display_name = String, file_extensions = List(String), file_names = List(String), interpreter_names = List(String), aliases = List(String), line_comment_marker = Optional(String), block_comment_markers = Optional(List(String)), grammar = Optional(Grammar), is_hidden = Boolean, is_template = Boolean, block_words = Optional(line_edits.BlockWords) }


local function split_words(text)
	--: is(text, Optional(String))
	--: returns(List(String))
	local words = {} --: is(words, List(String))
	for word in (text or ""):gmatch("%S+") do words[#words + 1] = word end
	return words
end

-- queries_folder: The path of data/languages. libraries_folder: The folder of the grammars. library_extension: That of their files, with
-- the dot.
function M.list_built_in_languages(queries_folder, libraries_folder, library_extension)
	--: is(queries_folder, String); is(libraries_folder, String); is(library_extension, String)
	--: returns(List(Language))
	local languages = {} --: is(languages, List(Language))
	for i, built_in_language in ipairs(built_in_languages.languages) do
		local name = built_in_language.name
		local query_paths = split_words(built_in_language.query_file_words or "highlights ours")
		for j, query in ipairs(query_paths) do query_paths[j] = queries_folder .. "/" .. (query:find("/", 1, true) and query or name .. "/" .. query) .. ".scm" end
		languages[i] = { name = name, display_name = built_in_language.display_name, file_extensions = split_words(built_in_language.file_extension_words), file_names = split_words(built_in_language.file_name_words), interpreter_names = split_words(built_in_language.interpreter_name_words), aliases = split_words(built_in_language.alias_words), line_comment_marker = built_in_language.line_comment_marker, block_comment_markers = built_in_language.block_comment_markers,
			grammar = { library_path = libraries_folder .. "/" .. name .. library_extension, function_name = "tree_sitter_" .. name:gsub("%-", "_"), highlight_query_paths = query_paths, first_pattern_wins = built_in_language.first_pattern_wins or false,
				injection_query_path = queries_folder .. "/" .. name .. "/injections.scm", commonly_injected_languages = split_words(built_in_language.commonly_injected_language_words), is_shipped = true, single_line_string_quotes = built_in_language.single_line_string_quotes, outline_query_path = built_in_languages.languages_with_outline_query:find(" " .. name .. " ", 1, true) and queries_folder .. "/" .. (built_in_language.outline_language_name or name) .. "/outline.scm" or nil }, is_hidden = built_in_language.is_hidden or false, is_template = built_in_language.is_template or false,
			block_words = (built_in_language.opening_words or built_in_language.head_words or built_in_language.closing_words) and { block_opening_words = split_words(built_in_language.opening_words), block_head_words = split_words(built_in_language.head_words), block_closing_words = split_words(built_in_language.closing_words) } or nil }
	end
	return languages
end

local function contains(list, wanted_item)
	--: is(list, List(String)); is(wanted_item, String)
	--: returns(Boolean)
	for _, item in ipairs(list) do if item == wanted_item then return true end end
	return false
end

local function find_by_file_name(languages, file_name)
	--: is(languages, List(Language)); is(file_name, String)
	--: returns(Optional(Language), Optional(String))
	for _, language in ipairs(languages) do if contains(language.file_names, file_name) then return language, file_name:match("^(.+)%.[^.]*$") end end
	-- The longest known extension: "d.ts" before "ts".
	local stem, extension = file_name:match("^([^.]*)%.(.*)$")
	while stem and extension do
		local lowercase_extension = text_operations.lowercase_ascii(extension)
		for _, language in ipairs(languages) do if contains(language.file_extensions, lowercase_extension) then return language, stem end end
		local next_part, shorter_extension = extension:match("^([^.]*)%.(.*)$")
		stem, extension = next_part and stem .. "." .. next_part, shorter_extension
	end
	return nil, nil
end

-- Finds the language by the file name, or else by the first line, such as "#!/bin/sh". Also returns the language that a template is for if
-- its file name contains that: HTML for "page.html.j2".
function M.find_language_by_file(languages, path, text)
	--: is(languages, List(Language)); is(path, String); is(text, String)
	--: returns(Optional(Language), Optional(Language))
	local language, inner_file_name = find_by_file_name(languages, path:match("[^/]*$") or path)
	if language then return language, language.is_template and inner_file_name and find_by_file_name(languages, inner_file_name) or nil end
	local line = text:match("^#!([^\n]*)")
	if not line then return nil, nil end
	-- The first word that is neither env nor an option nor an assignment: "#!/usr/bin/env -S lua5.1 -e".
	for word in line:gmatch("%S+") do
		local program = word:match("[^/]*$") or word
		if program ~= "env" and not program:find("^%-") and not program:find("=", 1, true) then
			for _, other_language in ipairs(languages) do if contains(other_language.interpreter_names, program) or contains(other_language.interpreter_names, (program:gsub("[%d.]+$", ""))) then return other_language, nil end end
			return nil, nil
		end
	end
	return nil, nil
end

-- name: The name or an alias of the language, in any case.
function M.find_language_by_name(languages, name)
	--: is(languages, List(Language)); is(name, String)
	--: returns(Optional(Language))
	name = text_operations.lowercase_ascii(name)
	for _, language in ipairs(languages) do if language.name == name then return language end end
	for _, language in ipairs(languages) do if contains(language.aliases, name) then return language end end
	return nil
end

return M
