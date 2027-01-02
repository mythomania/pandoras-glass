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
local codec = require("web.codec")
local file_codec = require("files.file_codec")
local folder_codec = require("folders.folder_codec")
local property_codec = require("search.property_codec")
local remote_files_codec = require("pdog.remote_files_codec")
--: local json_codec_types = require("web.json_codec_types")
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
	local endpoint = codec.DATA_ONLY_ENDPOINT
	local folder_change_json_codecs = { folder_json_codec = folder_codec.Folder(endpoint), folder_entry_destination_json_codec = folder_codec.EntryDestination(endpoint), new_file_json_codec = folder_codec.NewFile(endpoint),
		new_file_metadata_json_codec = folder_codec.NewFileMetadata(endpoint), new_link_json_codec = folder_codec.NewLink(endpoint), text_property_json_codec = property_codec.TextProperty(endpoint) } --: is(folder_change_json_codecs, json_codec_types.FolderChangeJsonCodecs)
	local remote_files_json_codecs = { move_to_trash_request_json_codec = remote_files_codec.What(endpoint), move_to_trash_result_json_codec = remote_files_codec.Put(endpoint), remote_copy_request_json_codec = remote_files_codec.ToCopy(endpoint),
		remote_copy_result_json_codec = remote_files_codec.Copied(endpoint), data_loss_json_codec = codec.data_loss } --: is(remote_files_json_codecs, json_codec_types.RemoteFilesJsonCodecs)
	local json_codecs = { folder_change_json_codecs = folder_change_json_codecs, remote_files_json_codecs = remote_files_json_codecs, file_byte_range_codec = file_codec.Range(endpoint),
		expected_content_size_json_codec = file_codec.ExpectedContentSize(endpoint) } --: is(json_codecs, json_codec_types.PageProgramJsonCodecs)
	start_program(json_codecs, browser, program_parts)
end
