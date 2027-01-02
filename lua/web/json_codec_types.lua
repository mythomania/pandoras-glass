-- The types of the JSON codecs that constructors are handed. A codec module implements the interfaces of what it reads, so only the
-- composition root loads it. This module has only types, so any module can require it.
--: local codec = require("web.codec")
--: local files = require("files.file")
--: local results = require("results")

--: FileByteRangeCodec = codec.JsonCodec(files.Range)
--: FileByteRangeCodecNeed = { file_byte_range_codec = FileByteRangeCodec }
--: is_data_type(FileByteRangeCodecNeed)

--: FileJsonCodec = codec.JsonCodec(files.File)
--: FileJsonCodecNeed = { file_json_codec = FileJsonCodec }
--: is_data_type(FileJsonCodecNeed)
--: ExpectedContentSizeJsonCodec = codec.JsonCodec(files.ExpectedContentSize)
--: ExpectedContentSizeJsonCodecNeed = { expected_content_size_json_codec = ExpectedContentSizeJsonCodec }
--: is_data_type(ExpectedContentSizeJsonCodecNeed)
--: DataLossJsonCodec = codec.JsonCodec(results.DataLoss)
--: DataLossJsonCodecNeed = { data_loss_json_codec = DataLossJsonCodec }
--: is_data_type(DataLossJsonCodecNeed)

return {}
