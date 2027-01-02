-- The composition root of the web page, as lua/pdog/startup/ is the one of the desktop: it chooses what implements each thing that browser_client.program
-- gets. page/pdog/start.js starts it.
--
--   main(browser, program_parts). program_parts: its new_pdf_viewer is set here; page/pdog/start.js still makes all the others
local browser_types = require("web.browser")
local program_part_types = require("browser_client.javascript_modules")
local pdf_viewers = require("browser_client.pdf")
local pdf_frames = require("browser_client.pdf_frame")
local start_program = require("browser_client.program")
local type_descriptions = require("web.type_descriptions")
local viewer_types = require("pdog.viewer")

return function(browser, program_parts)
	--: is(browser, browser_types.Window); is(program_parts, program_part_types.Parts)
	--: returns()
	local new_pdf_frame = pdf_frames(browser, program_parts.put_there)
	program_parts.new_pdf_viewer = function(types)
		--: is(types, type_descriptions.TypeDescriptions)
		--: returns(viewer_types.Viewer)
		return pdf_viewers.new(browser, new_pdf_frame, types)
	end
	start_program(browser, program_parts)
end
