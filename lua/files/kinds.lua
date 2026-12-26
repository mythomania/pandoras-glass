-- What kind of content a file has, as far as its name says: for sorting, filtering and rules, where nobody wants to read each file.
--
--   kinds.of(name) -> the id of a kind, "other" if the ending isn't known. kinds.ending(name) -> the ending in small letters, without the dot, or ""
--   kinds.all: the kinds in the order in which they are listed. label: for people, in the plural
local texts = require("unicode.texts")

local M = {}

--: Kind = { id = String, label = String }

M.all = {
	{ id = "folder", label = "Folders" },
	{ id = "image", label = "Images" },
	{ id = "video", label = "Videos" },
	{ id = "audio", label = "Audio" },
	{ id = "document", label = "Documents" },
	{ id = "table", label = "Spreadsheets and tables" },
	{ id = "text", label = "Text and code" },
	{ id = "archive", label = "Archives" },
	{ id = "model", label = "3D models" },
	{ id = "font", label = "Fonts" },
	{ id = "other", label = "Other files" },
}
--: is(M.all, List(Kind))

local ENDINGS = {
	image = "png jpg jpeg jpe jfif gif webp avif jxl bmp svg svgz tif tiff ico heic heif psd psb xcf kra raw dng cr2 cr3 nef arw orf rw2 tga exr hdr qoi ora",
	video = "mp4 m4v mkv webm mov avi wmv flv mpg mpeg mts m2ts ogv 3gp vob",
	audio = "mp3 m4a m4b aac flac ogg oga opus wav wma aiff aif ape alac mid midi",
	document = "pdf doc docx docm odt rtf ppt pptx odp epub mobi azw3 djvu pages key",
	table = "xls xlsx xlsm ods csv tsv sqlite db numbers parquet",
	text = "txt md markdown log json jsonl yaml yml toml ini cfg conf env xml html htm css js mjs cjs ts tsx jsx lua luau c h cc cpp cxx hpp hh rs py rb go java kt swift cs php pl sh bash fish zsh ps1 bat nix sql tex bib rst org diff patch vue svelte zig hs ml ex exs erl clj scala dart r jl asm glsl hlsl wgsl cmake make mk lock srt vtt",
	archive = "zip tar gz tgz bz2 xz txz zst 7z rar cab iso img dmg deb rpm jar apk",
	model = "glb gltf obj stl fbx blend 3mf ply step stp usdz dae vrm",
	font = "ttf otf woff woff2 ttc",
}
--: is(ENDINGS, Map(String, String))

local by_ending = {} --: is(by_ending, Map(String, String))
for id, endings in pairs(ENDINGS) do for one in endings:gmatch("%S+") do by_ending[one] = id end end

function M.ending(name)
	--: is(name, String)
	-- What only begins with a dot has no ending.
	return texts.fold(name:match("^.+%.([^.%s]+)$") or "")
end
--: is_function(M.ending, { String }, { String })

function M.of(name)
	--: is(name, String)
	return by_ending[M.ending(name)] or "other"
end
--: is_function(M.of, { String }, { String })

return M
