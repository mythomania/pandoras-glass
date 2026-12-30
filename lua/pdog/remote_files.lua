-- What a computer does with its files for somebody who only knows them from far away, such as a web page: so that content doesn't travel there and back.
--
--   RemoteFiles:
--     put_in_trash(what, told): moves what has that name in the folder to the trash of that computer. Fails if it isn't the one with this entity_tag (folders.folder)
--     copy(what, told): a copy with the name `to_name` in the folder `to`, of a folder with everything in it. Fails if that name is taken, or as put_in_trash does. What of a folder is there after a stop or failure is called NAME.part
-- What was moved to the trash is in a folder of its own, each under the name that `put_in_trash` gave. Its `move_to` brings it back.
-- pdog.shared_folder has them.
local folders = require("folders.folder")
local results = require("results")

--: What = { folder = folders.Folder, name = String, entity_tag = String }
--: Put = { name = String }
--: ToCopy = { folder = folders.Folder, name = String, entity_tag = String, to = folders.Folder, to_name = String }
--: Copied = { losses = List(results.DataLoss) }
--: RemoteFiles = { put_in_trash = Function({ What, results.ResultCallback(Put) }, { results.Operation }), copy = Function({ ToCopy, results.ResultCallback(Copied) }, { results.Operation }) }

return {}
