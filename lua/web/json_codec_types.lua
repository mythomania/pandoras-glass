-- The types of the JSON codecs that constructors are handed. A codec module implements the interfaces of what it reads, so only the
-- composition root loads it. This module has only types, so any module can require it.
--: local codec = require("web.codec")
--: local files = require("files.file")

--: FileByteRangeCodec = codec.JsonCodec(files.Range)
--: FileByteRangeCodecNeed = { file_byte_range_codec = FileByteRangeCodec }
--: is_data_type(FileByteRangeCodecNeed)

return {}
