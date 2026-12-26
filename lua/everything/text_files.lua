-- What a text file has in it besides its text, and what of a file is a text. In a page, page/everything/text_files.js replaces this file, as texts have no bytes there.
--
--   text_files.is_text(bytes): UTF-8 without control characters that no text has. text_files.whole_letters(begins, most): the first `most` bytes of a file, or all if it has fewer, without a
--     character that is cut off at the end
--   text_files.read(bytes) -> its text with "\n" at the ends of lines, and its Form. text_files.read_as(bytes, form) -> its text, if it's known already how it's written. text_files.write(text, form) -> bytes
--     Form: mark: the byte order mark, or "". ends: "\r\n" if all lines end so, else "\n"
--   text_files.digest(text) -> a hash, to know the same text again
local hash = require("web.hash")
local json = require("web.json")

local M = {}

--: Form = { mark = String, ends = String }

local MARK = "\239\187\191"

function M.is_text(bytes)
	--: is(bytes, String)
	return json.is_utf8(bytes) and not bytes:find("[%z\1-\8\14-\26\28-\31]")
end
function M.whole_letters(begins, most)
	--: is(begins, String); is(most, Number)
	return #begins < most and begins or (begins:gsub("[\192-\255][\128-\191]*$", ""))
end
--: is_function(M.whole_letters, { String, Number }, { String })

function M.read(bytes)
	--: is(bytes, String)
	local mark = bytes:sub(1, 3) == MARK and MARK or ""
	local text = bytes:sub(#mark + 1)
	local _, crlf = text:gsub("\r\n", "")
	local _, lf = text:gsub("\n", "")
	local form = { mark = mark, ends = crlf > 0 and crlf == lf and "\r\n" or "\n" } --: is(form, Form)
	if form.ends == "\r\n" then text = text:gsub("\r\n", "\n") end
	return text, form
end
--: is_function(M.read, { String }, { String, Form })

function M.read_as(bytes, form)
	--: is(bytes, String); is(form, Form)
	local text = bytes:sub(1, 3) == MARK and bytes:sub(#MARK + 1) or bytes
	if form.ends == "\r\n" then text = text:gsub("\r\n", "\n") end
	return text
end
--: is_function(M.read_as, { String, Form }, { String })

function M.write(text, form)
	--: is(text, String); is(form, Form)
	return form.mark .. (form.ends == "\n" and text or text:gsub("\n", "\r\n"))
end
--: is_function(M.write, { String, Form }, { String })

local digested, digest_of_it = "", nil
--: is(digest_of_it, Optional(String))
-- The same text is asked for again and again.
function M.digest(text)
	--: is(text, String)
	local known = digest_of_it
	if known and digested == text then return known end
	local new = hash.hex(hash.sha256(text))
	digested, digest_of_it = text, new
	return new
end
--: is_function(M.digest, { String }, { String })

return M
