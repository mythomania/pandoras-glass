-- Changes pictures where their files are, for somebody who is far away, such as a web page: only the area travels, and not the picture.
--
--   PictureEdits:
--     look(file, told): what it is. jpeg: if its blocks can be copied. formats: the others that a copy can have here, besides PNG and JPEG
--     make(wanted, told): a new picture, which is kept here, not in a folder. part: of it, as it's seen; nil: all of it. is_bare: without metadata. is_png: it has to be a PNG. is_jpeg: it has to be a JPEG; format: or one of Look's formats; step, most_bytes, number: its quality (picture.crop_file). shapes: drawn over it, in units of the picture. enlarged_by: how many times as large, only for a picture without pixels (picture.steps' enlargement); part stays in units of the picture
--       Made: id: what the others call it. is_png: whether it became one. said: what the user should know about it
--     read(id, told): its content
--     add(what, told): puts it into a folder, as a new file. Fails if the name is taken
--     replace(what, told): it becomes the content of a file. Before: id: what the file had, for undoing. is_in_trash: that was moved to the trash of that computer, too
-- Only the last ones are kept (everything.editing_pictures).
local boards = require("boards.board")
local files = require("files.file")
local folders = require("folders.folder")
local results = require("results")

--: local Running = results.Running
-- way, width, height: how it's stored (picture.finish). step_x, step_y: how large its blocks are there
--: Area = { x = Number, y = Number, width = Number, height = Number }
--: Jpeg = { way = Number, width = Number, height = Number, step_x = Number, step_y = Number }
--: Look = { is_png = Boolean, is_jpeg = Boolean, formats = Optional(List(String)), jpeg = Optional(Jpeg) }
--: Wanted = { file = files.File, part = Optional(Area), is_bare = Boolean, is_png = Boolean, is_jpeg = Optional(Boolean), format = Optional(String), step = Optional(String), most_bytes = Optional(Number), number = Optional(Number), enlarged_by = Optional(Number), shapes = Optional(List(boards.Item)) }
--: Made = { id = String, is_png = Boolean, format = Optional(String), said = Optional(String) }
--: ToAdd = { id = String, folder = folders.Folder, name = String }
--: ToReplace = { id = String, file = files.File }
--: Before = { id = String, is_in_trash = Boolean }
--: PictureEdits = { look = results.Lasting(Function({ files.File, results.Told(Look) }, { Running })), make = Function({ Wanted, results.Told(Made) }, { Running }), read = results.ReadOnly(Function({ String, results.Told(results.Content(String)) }, { Running })), add = Function({ ToAdd, results.Told(results.Nothing) }, { Running }), replace = Function({ ToReplace, results.Told(Before) }, { Running }) }

return {}
