-- What a text file has in it besides its text, and what of a file is a text. In a page, page/everything/text_files.js replaces this file, as texts have no bytes there.
--
--   text_files.recognized(bytes, language, most) -> the id of its encoding (unicode.encodings), and whether that is only a guess; or nil if it's no text. bytes: all, or its first `most` ones; nil: all. language: as encodings.guessed has it
--   text_files.encodings: those that there are. text_files.decoded(bytes, id) -> the same content in UTF-8, with its byte order mark and line ends, and what is to be known to write it (Written). text_files.encoded(content, written) -> its
--     bytes; or nil, the character that can't be written, and in which line it is, or nothing more if it's something else. text_files.unwritten(id) -> a Written for another encoding. text_files.sample(bytes) -> some of it, to see what other encodings make of it
--   All of these are about content in UTF-8:
--   text_files.is_text(bytes): UTF-8 without control characters that no text has. text_files.whole_letters(begins, most): the first `most` bytes of a file, or all if it has fewer, without a
--     character that is cut off at the end
--   text_files.read(bytes) -> its text with "\n" at the ends of lines, and its Form. text_files.read_as(bytes, form) -> its text, if it's known already how it's written. text_files.write(text, form) -> bytes
--     Form: mark: the byte order mark, or "". ends: "\r\n" if all lines end so, else "\n"
--   text_files.digest(text) -> a hash, to know the same text again
local encodings = require("unicode.encodings")
local hash = require("web.hash")
local json = require("web.json")

local M = {}

--: Form = { mark = String, ends = String }

--: local Written = encodings.Own

M.encodings = encodings.all
M.label = encodings.label
M.unwritten = encodings.new

local MARK = "\239\187\191"

local function is_text(bytes)
	--: is(bytes, String)
	return json.is_utf8(bytes) and not bytes:find("[%z\1-\8\14-\26\28-\31]")
end
M.is_text = is_text
function M.whole_letters(begins, most)
	--: is(begins, String); is(most, Number)
	return #begins < most and begins or (begins:gsub("[\192-\255][\128-\191]*$", ""))
end
--: is_function(M.whole_letters, { String, Number }, { String })

function M.recognized(bytes, language, most)
	--: is(bytes, String); is(language, Optional(String)); is(most, Optional(Number))
	local is_whole = not most or #bytes < most
	local marked = encodings.found(bytes)
	local begins = is_whole and bytes or marked and marked ~= "utf-8" and bytes:sub(1, #bytes - #bytes % 2) or bytes:gsub("[\192-\255][\128-\191]*$", "")
	if is_text(begins) then return "utf-8", false end
	if marked then return is_text((encodings.decoded(begins, marked))) and marked or nil, false end
	local has_zeros = begins:find("%z") ~= nil
	if not has_zeros and begins:find("[\1-\8\14-\26\28-\31]") then return nil, false end
	-- Below 0x30 there is always a character of its own, so none is cut off there.
	local id = encodings.guessed(is_whole and bytes or has_zeros and begins or bytes:match("^(.*[%z\1-\47])[\48-\255]*$") or bytes, language)
	if has_zeros and id ~= "utf-16le" and id ~= "utf-16be" then return nil, false end
	return id, id ~= "utf-8"
end
--: is_function(M.recognized, { String, Optional(String), Optional(Number) }, { Optional(String), Boolean })

function M.decoded(bytes, id)
	--: is(bytes, String); is(id, String)
	if id == "utf-8" and json.is_utf8(bytes) then return bytes, encodings.new(id) end
	return encodings.decoded(bytes, id)
end
--: is_function(M.decoded, { String, String }, { String, Written })

function M.encoded(content, written)
	--: is(content, String); is(written, Written)
	if written.id == "utf-8" and written.broken == 0 then return content, nil, nil end
	local bytes, letter = encodings.encoded(content, written)
	if not bytes then
		local _, before = content:sub(1, (content:find(letter or "", 1, true) or 1) - 1):gsub("\n", "")
		return nil, letter, before + 1
	end
	-- What was typed next to bytes that mean nothing can mean something together with them.
	return encodings.decoded(bytes, written.id) == content and bytes or nil, nil, nil
end
--: is_function(M.encoded, { String, Written }, { Optional(String), Optional(String), Optional(Number) })

-- From a place where no character is cut off.
local BEFORE, SAMPLE = 24, 72
function M.sample(bytes)
	--: is(bytes, String)
	if bytes:sub(1, 512):find("%z") then return bytes:sub(1, 2 * SAMPLE) end
	local at = bytes:find("[\128-\255]") or 1
	local from = at
	while from > 1 and at - from < BEFORE and not bytes:find("^[\r\n]", from - 1) do from = from - 1 end
	local some = bytes:sub(from, from + SAMPLE):match("^[^\r\n]*") or ""
	return #some > SAMPLE and some:match("^(.*[%z\1-\47])[\48-\255]*$") or some
end
--: is_function(M.sample, { String }, { String })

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
