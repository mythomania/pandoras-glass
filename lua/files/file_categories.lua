-- What kind of content a file has, as far as its name says: for sorting, filtering and rules, where nobody wants to read each file.
--
--   kinds.of(name) -> the id of a kind, "other" if the ending isn't known. kinds.ending(name) -> the ending in small letters, without the dot, or ""
--   kinds.all: the kinds in the order in which they are listed. label: for people, in the plural
--   kinds.type_text(name) -> what a file is, for people, such as "PNG image"
local text_operations = require("unicode.text_operations")

local M = {}

-- one: for one file, after its ending. counted, counted_many: what one and several of the kind are called after their count: "1 image", "9 images"
--: Kind = { id = String, label = String, one = String, count_noun_singular = String, counted_many = String }

M.all_categories = {
	{ id = "folder", label = "Folders", one = "folder", count_noun_singular = "folder", counted_many = "folders" },
	{ id = "image", label = "Images", one = "image", count_noun_singular = "image", counted_many = "images" },
	{ id = "video", label = "Videos", one = "video", count_noun_singular = "video", counted_many = "videos" },
	{ id = "audio", label = "Audio", one = "audio", count_noun_singular = "audio file", counted_many = "audio files" },
	{ id = "document", label = "Documents", one = "document", count_noun_singular = "document", counted_many = "documents" },
	{ id = "table", label = "Spreadsheets and tables", one = "table", count_noun_singular = "table", counted_many = "tables" },
	{ id = "text", label = "Text and code", one = "file", count_noun_singular = "text file", counted_many = "text files" },
	{ id = "archive", label = "Archives", one = "archive", count_noun_singular = "archive", counted_many = "archives" },
	{ id = "model", label = "3D models", one = "3D model", count_noun_singular = "3D model", counted_many = "3D models" },
	{ id = "font", label = "Fonts", one = "font", count_noun_singular = "font", counted_many = "fonts" },
	{ id = "other", label = "Other files", one = "file", count_noun_singular = "other file", counted_many = "other files" },
}
--: is(M.all_categories, List(Kind))

local ENDINGS = {
	image = "png jpg jpeg jpe jfif gif webp avif jxl bmp svg svgz tif tiff ico heic heif psd psb xcf kra raw dng cr2 cr3 nef arw orf rw2 tga exr hdr qoi ora krz",
	video = "mp4 m4v mkv webm mov avi wmv flv mpg mpeg mts m2ts ogv 3gp vob",
	audio = "mp3 m4a m4b aac flac ogg oga opus wav wma aiff aif ape alac mid midi",
	document = "pdf doc docx docm odt rtf ppt pptx odp epub mobi azw3 djvu pages key",
	table = "xls xlsx xlsm ods csv tsv sqlite db numbers parquet",
	text = "txt md markdown log json jsonl yaml yml toml ini cfg conf env xml html htm css js mjs cjs ts tsx jsx lua luau c h cc cpp cxx hpp hh rs py rb go java kt swift cs php pl sh bash fish zsh ps1 bat nix sql tex bib rst org diff patch vue svelte zig hs ml ex exs erl clj scala dart r jl asm glsl hlsl wgsl cmake make mk lock srt vtt",
	archive = "zip tar gz tgz bz2 xz txz zst 7z rar cab iso img dmg deb rpm jar apk vsix",
	model = "glb gltf obj stl fbx blend 3mf ply step stp usdz dae vrm",
	font = "ttf otf woff woff2 ttc",
}
--: is(ENDINGS, Map(String, String))

local by_ending = {} --: is(by_ending, Map(String, String))
for id, endings in pairs(ENDINGS) do for one in endings:gmatch("%S+") do by_ending[one] = id end end

function M.file_extension_from_name(name)
	--: is(name, String)
	--: returns(String)
	-- What only begins with a dot has no ending.
	return text_operations.lowercase_ascii(name:match("^.+%.([^.%s]+)$") or "")
end

function M.category_id_from_file_name(name)
	--: is(name, String)
	--: returns(String)
	return by_ending[M.file_extension_from_name(name)] or "other"
end

local ones = {} --: is(ones, Map(String, String))
for _, one in ipairs(M.all_categories) do ones[one.id] = one.one end
-- string.upper counts bytes, which a page has none of.
local SMALL, LARGE = "abcdefghijklmnopqrstuvwxyz", "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
local large, capitals = {}, {} --: is(large, Map(String, String)); is(capitals, List(String))
for letter in LARGE:gmatch("%u") do capitals[#capitals + 1] = letter end
local at = 0
for letter in SMALL:gmatch("%l") do
	at = at + 1
	large[letter] = capitals[at] or letter
end
function M.type_text(name)
	--: is(name, String)
	--: returns(String)
	local ending, one = M.file_extension_from_name(name), ones[M.category_id_from_file_name(name)] or "file"
	if ending == "" then return "File" end
	if not ending:find("^%w+$") then return ending .. " " .. one end
	local out = {} --: is(out, List(String))
	for letter in ending:gmatch("%w") do out[#out + 1] = large[letter] or letter end
	return table.concat(out) .. " " .. one
end

return M
