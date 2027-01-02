-- The composition root of the web page, as lua/pdog/startup/ is the one of the desktop: it chooses what implements each thing that browser_client.program
-- gets. page/pdog/start.js starts it.
--
--   main(browser, program_parts). program_parts: its colorer, new_pdf_viewer and font_specimen are set here; page/pdog/start.js still makes all the others
local browser_types = require("web.browser")
local browser_font_specimen = require("browser_client.browser_font_specimen")
local program_part_types = require("browser_client.javascript_modules")
local remote_syntax_highlighter = require("browser_client.remote_syntax_highlighter")
local pdf_viewers = require("browser_client.pdf")
local pdf_frames = require("browser_client.pdf_frame")
local start_program = require("browser_client.program")
local type_descriptions = require("web.type_descriptions")
local viewer_types = require("pdog.viewer")

return function(browser, program_parts)
	--: is(browser, browser_types.Window); is(program_parts, program_part_types.Parts)
	--: returns()
	program_parts.colorer = remote_syntax_highlighter
	program_parts.font_specimen = browser_font_specimen(browser, program_parts.put_there)
	local new_pdf_frame = pdf_frames(browser, program_parts.put_there)
	program_parts.new_pdf_viewer = function(types)
		--: is(types, type_descriptions.TypeDescriptions)
		--: returns(viewer_types.Viewer)
		return pdf_viewers.new(browser, new_pdf_frame, types)
	end
	start_program(browser, program_parts)
end
