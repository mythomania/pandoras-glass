-- A folder whose versions are kept, by whatever program.
--
--   Repository:
--     list_versions(told): the newest first, as far as this folder has gone through them. What has come in from elsewhere at once is one version
--     save_version(description, told): the Version. It has all files as they are now, but for those that the program is told to ignore. Fails if
--       nothing has changed since the newest
--   Version:
--     bring_back(description, told): a new Version, in which all files are as they were in this one, and so are those in the folder. No version is
--       lost by that, so it can be taken back the same way. Fails if something in the folder isn't saved, or if a file that is ignored is in the
--       way. If the files are as they were already, it's the newest version, and there is no new one
--     saved_at_unix_seconds: when it was first saved, wherever that was
--   Once something is being changed, stop() doesn't stop it any more. If a change fails, all files are as they were.
local results = require("results")

local M = {}

--: local Running = results.Running
--: Version = { description = String, author_name = String, saved_at_unix_seconds = Number, bring_back = Function({ String, results.Told(Version) }, { Running }) }
--: Repository = { list_versions = Function({ results.Told(results.Part(Version)) }, { Running }), save_version = Function({ String, results.Told(Version) }, { Running }) }

return M
