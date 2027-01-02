-- Draws subtitles onto a video frame.
local display_list = require("draw.display_list")
local video_reader = require("video.video_reader")
local text_layout = require("text.layout")

local M = {}

--: extends(text_layout.TextLayout, display_list.RecordableTextLayout)
-- The rectangle of the video frame, or its visible part, in logical pixels. `get_text_style` returns the style for a font size.
--: SubtitleRenderOptions = { x = Number, y = Number, width = Number, height = Number, get_text_style = Function({ Number }, { text_layout.TextStyle }) }
--: is_data_type(SubtitleRenderOptions)
--: SubtitleBlock = { text_layout = text_layout.TextLayout, line = video_reader.DecodedSubtitleLine }

-- The font size is this fraction of the height, within limits. A line takes at most MAX_WIDTH_FRACTION of the width.
local FONT_SIZE_FRACTION, MIN_FONT_SIZE, MAX_FONT_SIZE, MAX_WIDTH_FRACTION = 1 / 20, 13, 44, 0.9
local DEFAULT_TEXT_COLOR, BACKGROUND_COLOR = 0xffffffff, 0xa0000000
local floor, max, min = math.floor, math.max, math.min

function M.draw_subtitles(display_list_builder, subtitle_lines, options)
	--: is(display_list_builder, display_list.DisplayList); is(subtitle_lines, List(video_reader.DecodedSubtitleLine)); is(options, SubtitleRenderOptions)
	--: returns()
	local font_size = max(MIN_FONT_SIZE, min(MAX_FONT_SIZE, options.height * FONT_SIZE_FRACTION))
	-- The rows are bottom, middle and top.
	local blocks_by_row = { {}, {}, {} } --: is(blocks_by_row, List(List(SubtitleBlock)))
	for _, subtitle_line in ipairs(subtitle_lines) do
		-- Subtitle images state their own position.
		for _, subtitle_image in ipairs(subtitle_line.images) do
			local x, y, width, height = options.x + subtitle_image.left_fraction * options.width, options.y + subtitle_image.top_fraction * options.height, subtitle_image.width_fraction * options.width, subtitle_image.height_fraction * options.height
			display_list_builder:shape({ x = x, y = y, width = width, height = height }, { discriminator = "image", image = subtitle_image, x = x, y = y, width = width, height = height })
		end
		local row_blocks = blocks_by_row[floor((subtitle_line.numpad_alignment - 1) / 3) + 1]
		if subtitle_line.text ~= "" and row_blocks then
			local text_style, column = options.get_text_style(font_size), (subtitle_line.numpad_alignment - 1) % 3
			local line_layout = text_layout.create_layout(subtitle_line.text, { fonts = text_style.fonts, size = text_style.size, alignment = column == 0 and "left" or column == 1 and "center" or "right" })
			line_layout:set_width(options.width * MAX_WIDTH_FRACTION)
			row_blocks[#row_blocks + 1] = { text_layout = line_layout, line = subtitle_line }
		end
	end
	for row_number, row_blocks in ipairs(blocks_by_row) do
		local total_height = 0
		for _, subtitle_block in ipairs(row_blocks) do total_height = total_height + subtitle_block.text_layout.height end
		local y = options.y + (row_number == 1 and options.height - total_height - font_size / 2 or row_number == 2 and (options.height - total_height) / 2 or font_size / 2)
		for _, subtitle_block in ipairs(row_blocks) do
			local line_layout, text_width, x = subtitle_block.text_layout, 0, options.x + options.width * (1 - MAX_WIDTH_FRACTION) / 2
			for _, layout_line in ipairs(line_layout.lines) do text_width = max(text_width, layout_line.width) end
			local left = x + (options.width * MAX_WIDTH_FRACTION - text_width) * ((subtitle_block.line.numpad_alignment - 1) % 3) / 2
			display_list_builder:round_rect(left - font_size / 3, y, text_width + font_size * 2 / 3, line_layout.height, font_size / 6, BACKGROUND_COLOR)
			local first = subtitle_block.line.text_runs[1]
			display_list_builder:text(line_layout, x, y, first and first.color or DEFAULT_TEXT_COLOR)
			y = y + line_layout.height
		end
	end
end

return M
