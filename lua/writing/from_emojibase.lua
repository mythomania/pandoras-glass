-- Writes data/emoji_shortcodes/joypixels_emoji_shortcodes.txt.gz from emojibase-data's English JoyPixels shortcodes, which are close to Discord's, as writing.emoji_shortcode_list
-- reads it. Of the names of a skin tone only the short ones, such as "thumbsup_tone1", are kept. See licenses/emojibase.txt.
--
--   bin/luajit lua/writing/from_emojibase.lua
--
-- Each update adds about 20 KB to the history of the repository. Needs: curl, gzip.
local VERSION = "18.0.0"
local ROOT = arg[0]:match("^(.*)/lua/writing/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local programs = dofile(ROOT .. "/lua/script_host.lua")(ROOT, modules)
local json = modules.require("web.json")

programs.run_main_and_exit("from_emojibase.lua", function()
	local base = "https://cdn.jsdelivr.net/npm/emojibase-data@" .. VERSION .. "/en/"
	local function download_emojibase_json(name)
		--: is(name, String)
		local text = programs.run_or_fail({ "curl", "-sSf", "--max-time", "120", base .. name }, { output = "text" })
		return (assert(json.parse(text)))
	end
	local emojis, shortcodes = download_emojibase_json("data.json"), download_emojibase_json("shortcodes/joypixels.json")
	local emoji_lines, shortcode_count = {}, 0
	local function add_emoji_line(emoji)
		local named = shortcodes.fields[emoji.fields.hexcode]
		if not named then return end
		local names, has_tone = {}, emoji.fields.tone ~= nil
		-- One name is written as a string, several as a list.
		for _, name in ipairs(type(named) == "string" and { named } or named.items) do
			assert(name:find("^[a-z0-9_+%-]+$"), "an unexpected shortcode: " .. name)
			if not (has_tone and name:find("skin_tone")) then names[#names + 1] = name end
		end
		if #names == 0 then return end
		emoji_lines[#emoji_lines + 1] = emoji.fields.emoji .. " " .. table.concat(names, " ")
		shortcode_count = shortcode_count + #names
	end
	for _, emoji in ipairs(emojis.items) do
		add_emoji_line(emoji)
		local skins = emoji.fields.skins
		for _, skin in ipairs(skins and skins.items or {}) do add_emoji_line(skin) end
	end
	assert(shortcode_count > 3000, "too few shortcodes: " .. shortcode_count)
	local emoji_shortcode_file_text = "# Emoji and their shortcodes: " .. base .. "shortcodes/joypixels.json (MIT). See licenses/emojibase.txt\n" .. table.concat(emoji_lines, "\n") .. "\n"
	-- -n: the same list always gives the same bytes.
	programs.replace_file(programs.root .. "/data/emoji_shortcodes/joypixels_emoji_shortcodes.txt.gz", programs.run_or_fail({ "gzip", "-9nc" }, { input = emoji_shortcode_file_text, output = "text" }))
end)
