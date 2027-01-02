-- The composition root of the web page, as lua/pdog/startup/ is the one of the desktop: it chooses what implements each thing that browser_client.program
-- gets. page/pdog/start.js starts it.
--
--   main(browser, program_parts). program_parts: its new_pdf_viewer, window_replacements, find_item_containing_folder and dragged_items are set here; page/pdog/start.js still makes all the others
local browser_types = require("web.browser")
local create_find_item_containing_folder = require("pdog.find_item_containing_folder")
local dragged_items = require("pdog.dragged_items")
local program_part_types = require("browser_client.javascript_modules")
local pdf_viewers = require("browser_client.pdf")
local pdf_frames = require("browser_client.pdf_frame")
local resource = require("pdog.resource")
local start_program = require("browser_client.program")
local type_descriptions = require("web.type_descriptions")
local viewer_types = require("pdog.viewer")
local window_replacements = require("pdog.window_replacements")

return function(browser, program_parts)
	--: is(browser, browser_types.Window); is(program_parts, program_part_types.Parts)
	--: returns()
	local new_pdf_frame = pdf_frames(browser, program_parts.put_there)
	program_parts.new_pdf_viewer = function(types)
		--: is(types, type_descriptions.TypeDescriptions)
		--: returns(viewer_types.Viewer)
		return pdf_viewers.new(browser, new_pdf_frame, types)
	end
	program_parts.window_replacements = window_replacements.create_window_replacements()
	-- A page can't look up where a link leads. The computer refuses what would go wrong because of that (pdog.shared_folder).
	local find_item_containing_folder = create_find_item_containing_folder({ get_item_location = resource.strip_version, get_folder_location = resource.strip_version }, function() return nil end)
	program_parts.find_item_containing_folder = find_item_containing_folder
	program_parts.dragged_items = dragged_items.create_dragged_items({ find_item_containing_folder = find_item_containing_folder, item_list_formats = {} })
	start_program(browser, program_parts)
end
