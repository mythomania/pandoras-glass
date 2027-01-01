-- The formats that are told by a file's content, where its name doesn't say them: one list, which the Ways ask instead of each looking at the bytes itself.
-- Another format is one more entry of FORMATS.
--
--   recognized.FORMATS: each { id, check }. check(begins): whether the first recognized.MOST_BYTES bytes of a file (all, if it has fewer) are of that format. A file can
--     be of several: a PNG is "png" and "picture"
--   recognized.is(begins, id) -> whether that format's check holds
--   recognized.of(begins) -> the ids of all formats whose check holds
--   recognized.of_properties(properties) -> the ids that a file's properties name (files.file_search's ReadProperties, as the index and folders keep them): what is inside
--     a file beyond its beginning, such as a character card in a text chunk after a PNG's pixels. The reader of that container looks for it, within its own bounds
--     (image.metadata.metadata_segments reads the chunk table, not the pixels), and says it as a text property recognized.CONTAINS with the format's id
--   recognized.contains(id) -> that property
--   recognized.found_by(others) -> a files.file_search ReadProperties: of files named as JSON or JSON Lines, CONTAINS for the formats that their beginning shows, which
--     their name doesn't; of other files, what `others` reads. One read of MOST_BYTES per file
local cards = require("character_cards.card")
local file_finding = require("files.file_search")
local files = require("files.file")
local results = require("results")
local chats = require("chat_logs.sillytavern")
local property = require("search.property")
local recognizing = require("media.format_detection")

local M = {}

--: Format = {
--:   id = String,
--:   check = Function({ String }, { Boolean }),
--: }

local MOST_BYTES = recognizing.MAX_BYTES
M.MOST_BYTES = MOST_BYTES
M.CONTAINS = "contains"

M.FORMATS = {
	{ id = "picture", check = function(begins) return recognizing.detect_image_format(begins) ~= nil end },
	{ id = "film", check = function(begins) return recognizing.detect_video_format(begins) ~= nil end },
	{ id = "png", check = cards.is_png },
	{ id = "character_card", check = cards.begins_json },
	{ id = "sillytavern_chat", check = function(begins) return chats.matches_first_bytes(begins, MOST_BYTES) end },
} --: is(M.FORMATS, List(Format))

local by_id = {} --: is(by_id, Map(String, Format))
for _, one in ipairs(M.FORMATS) do by_id[one.id] = one end

function M.is(begins, id)
	--: is(begins, String); is(id, String)
	--: returns(Boolean)
	local one = by_id[id]
	if not one then error("no format " .. id .. " is recognized", 0) end
	return one.check(begins)
end

function M.of(begins)
	--: is(begins, String)
	--: returns(Set(String))
	local out = {} --: is(out, Set(String))
	for _, one in ipairs(M.FORMATS) do if one.check(begins) then out[one.id] = true end end
	return out
end

function M.of_properties(properties)
	--: is(properties, List(property.Property))
	--: returns(Set(String))
	local out = {} --: is(out, Set(String))
	for _, one in ipairs(properties) do
		local text = one.discriminator == "text" and one.name == M.CONTAINS and one.text
		if type(text) == "string" and by_id[text] then out[text] = true end
	end
	return out
end

function M.contains(id)
	--: is(id, String)
	--: returns(property.TextProperty)
	if not by_id[id] then error("no format " .. id .. " is recognized", 0) end
	local one = { discriminator = "text", name = M.CONTAINS, text = id } --: is(one, property.TextProperty)
	return one
end

-- The formats that a name doesn't tell, and the endings of the files that can be of them.
local INSIDE = { "character_card", "sillytavern_chat" }
local ENDINGS = { json = true, jsonl = true, ndjson = true } --: is(ENDINGS, Set(String))

function M.found_by(others)
	--: is(others, file_finding.PropertyReader)
	--: returns(file_finding.PropertyReader)
	local function read(file, name, told)
		--: is(file, files.File); is(name, Optional(String)); is(told, results.ResultCallback(Optional(List(property.Property))))
		if not name or not ENDINGS[(name:match("%.([^.]+)$") or ""):lower()] then return others.read_properties(file, name, told) end
		return file.read_part({ from_byte = 0, byte_count = MOST_BYTES }, function(part)
			-- Without them, the file can still be found by its name.
			if part.discriminator == "failed" then return told(results.success(nil)) end
			if part.discriminator ~= "done" then return told(part) end
			local out = {} --: is(out, List(property.Property))
			for _, id in ipairs(INSIDE) do if M.is(part.value, id) then out[#out + 1] = M.contains(id) end end
			told(results.success(#out > 0 and out or nil))
		end)
	end
	--: is(read, file_finding.ReadPropertiesFunction)
	-- Has to change when `read` returns something else for the same file.
	local own = { reader_version = others.reader_version .. ", recognized 1", read_properties = read } --: is(own, file_finding.PropertyReader)
	return own
end

return M
