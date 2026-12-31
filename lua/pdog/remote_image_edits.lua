-- Changes pictures where their files are, for somebody who is far away, such as a web page: only the area travels, and not the picture.
--
--   PictureEdits:
--     look(file, told): what it is. jpeg: if its blocks can be copied. formats: the others that a copy can have here, besides PNG and JPEG
--     make(wanted, told): a new picture, which is kept here, not in a folder. part: of it, as it's seen; nil: all of it. is_bare: without metadata. is_png: it has to be a PNG. is_jpeg: it has to be a JPEG; format: or one of Look's formats; step, most_bytes, number: its quality (image.image_cropper). shapes: drawn over it, in units of the picture. enlarged_by: how many times as large, only for a picture without pixels (image.mipmap_tiles' enlargement); part stays in units of the picture
--       Made: id: what the others call it. is_png: whether it became one. said: what the user should know about it
--     read(id, told): its content
--     add(what, told): puts it into a folder, as a new file. Fails if the name is taken
--     replace(what, told): it becomes the content of a file. Before: id: what the file had, for undoing. is_in_trash: that was moved to the trash of that computer, too
-- Only the last ones are kept (pdog.image_editing).
local boards = require("boards.board")
local files = require("files.file")
local folders = require("folders.folder")
local results = require("results")

--: local Running = results.Operation
-- way, width, height: how it's stored (image.display_conversion). step_x, step_y: how large its blocks are there
--: Area = { x = Number, y = Number, width = Number, height = Number }
--: Jpeg = { exif_orientation = Number, width = Number, height = Number, step_x = Number, step_y = Number }
--: ImageFormatInfo = { is_png = Boolean, is_jpeg = Boolean, formats = Optional(List(String)), jpeg = Optional(Jpeg) }
--: Wanted = { file = files.File, crop_rectangle = Optional(Area), should_remove_metadata = Boolean, is_png = Boolean, is_jpeg = Optional(Boolean), format = Optional(String), quality_preset = Optional(String), most_bytes = Optional(Number), number = Optional(Number), enlarged_by = Optional(Number), shapes = Optional(List(boards.Item)) }
--: Made = { id = String, is_png = Boolean, format = Optional(String), message = Optional(String) }
--: ToAdd = { id = String, folder = folders.Folder, name = String }
--: ToReplace = { id = String, file = files.File }
--: Before = { id = String, is_in_trash = Boolean }
--: PictureEdits = { read_format_info = results.ImmutableResult(Function({ files.File, results.ResultCallback(ImageFormatInfo) }, { Running })), create_edited_image = Function({ Wanted, results.ResultCallback(Made) }, { Running }), read = results.ReadOnly(Function({ String, results.ResultCallback(results.Content(String)) }, { Running })), save_as_new_file = Function({ ToAdd, results.ResultCallback(results.NoValue) }, { Running }), replace = Function({ ToReplace, results.ResultCallback(Before) }, { Running }) }

return {}
