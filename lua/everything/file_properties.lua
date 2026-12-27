-- What the app reads from inside files as properties (finding.property): one chain for the index, the search and the columns of folders, so that a value is the same wherever it's
-- shown or found, and the stamp of a file in an index says the same reader in each process. Another kind of file is one more link here.
--
--   file_properties.chain({ pictures, executables }) -> a files.finding ReadProperties. pictures: picture.metadata.reading's `properties`. executables: an executables.reading
--     Both are made by the process that reads: the one for the app's windows can decode images and look for a script's interpreter, the one that keeps indexes can't
local file_finding = require("files.finding")
local film_facts = require("film.facts")
local programs = require("executables.reading")
local recognized = require("everything.recognized")
local weights = require("weights.reading")

local M = {}

--: Parts = {
--:   pictures = file_finding.ReadProperties,
--:   executables = programs.Reading,
--: }

function M.chain(o)
	--: is(o, Parts)
	return recognized.found_by(o.executables.find_by(weights.find_by(film_facts.found_by(o.pictures))))
end
--: is_function(M.chain, { Parts }, { file_finding.ReadProperties })

return M
