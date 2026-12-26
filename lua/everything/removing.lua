-- The trash of a computer, for who only knows its files from far away, such as a web page.
--
--   Removing:
--     put(what, told): moves what has that name in the folder to the trash of that computer. Fails if it isn't the one with this told_by (folders.folder)
-- What was moved there is in a folder beside it, each under the name that `put` gave. Its `move_to` brings it back.
-- everything.shared_folder has them.
local folders = require("folders.folder")
local results = require("results")

--: What = { folder = folders.Folder, name = String, told_by = String }
--: Put = { name = String }
--: Removing = { put = Function({ What, results.Told(Put) }, { results.Running }) }

return {}
