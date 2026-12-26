-- Pictures in the size that they are shown in, for who is far from the file: a phone gets a few KB of a photograph instead of all of it. picture.making_small has them.
--
--   Smalls: read(wanted, told): the picture as a file of its own, JPEG, or PNG if it's transparent somewhere, no larger than width and height (pixels), with the
--     sides as they are to each other. Never larger than it is
local files = require("files.file")
local results = require("results")

--: local File = files.File
--: local Running = results.Running
--: Wanted = { file = File, width = Number, height = Number }
--: Smalls = { read = results.ReadOnly(Function({ Wanted, results.Told(results.Content(String)) }, { Running })) }

return {}
