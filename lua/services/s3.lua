-- From s3.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: AbortMultipartUpload_arguments = { Bucket = String, ExpectedBucketOwner = Optional(String), IfMatchInitiatedTime = Optional(String), Key = String, RequestPayer = Optional(String), UploadId = String }
--: AbortMultipartUpload_result = { RequestCharged = Optional(String), VersionId = Optional(String) }
--: CompletedPart = { ChecksumCRC32 = Optional(String), ChecksumCRC32C = Optional(String), ChecksumCRC64NVME = Optional(String), ChecksumMD5 = Optional(String), ChecksumSHA1 = Optional(String), ChecksumSHA256 = Optional(String), ChecksumSHA512 = Optional(String), ChecksumXXHASH128 = Optional(String), ChecksumXXHASH3 = Optional(String), ChecksumXXHASH64 = Optional(String), ETag = Optional(String), PartNumber = Optional(Number) }
--: CompletedMultipartUpload = { Parts = Optional(List(CompletedPart)) }
--: CompleteMultipartUpload_arguments = { Bucket = String, ChecksumCRC32 = Optional(String), ChecksumCRC32C = Optional(String), ChecksumCRC64NVME = Optional(String), ChecksumMD5 = Optional(String), ChecksumSHA1 = Optional(String), ChecksumSHA256 = Optional(String), ChecksumSHA512 = Optional(String), ChecksumType = Optional(OneOf("COMPOSITE", "FULL_OBJECT")), ChecksumXXHASH128 = Optional(String), ChecksumXXHASH3 = Optional(String), ChecksumXXHASH64 = Optional(String), ExpectedBucketOwner = Optional(String), IfMatch = Optional(String), IfNoneMatch = Optional(String), Key = String, MpuObjectSize = Optional(Number), MultipartUpload = Optional(CompletedMultipartUpload), RequestPayer = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKey = Optional(String), SSECustomerKeyMD5 = Optional(String), UploadId = String }
--: CompleteMultipartUpload_result = { Bucket = Optional(String), BucketKeyEnabled = Optional(Boolean), ChecksumCRC32 = Optional(String), ChecksumCRC32C = Optional(String), ChecksumCRC64NVME = Optional(String), ChecksumMD5 = Optional(String), ChecksumSHA1 = Optional(String), ChecksumSHA256 = Optional(String), ChecksumSHA512 = Optional(String), ChecksumType = Optional(String), ChecksumXXHASH128 = Optional(String), ChecksumXXHASH3 = Optional(String), ChecksumXXHASH64 = Optional(String), ETag = Optional(String), Expiration = Optional(String), Key = Optional(String), Location = Optional(String), RequestCharged = Optional(String), SSEKMSKeyId = Optional(String), ServerSideEncryption = Optional(String), VersionId = Optional(String) }
--: CreateMultipartUpload_arguments = { ACL = Optional(OneOf("authenticated-read", "aws-exec-read", "bucket-owner-full-control", "bucket-owner-read", "private", "public-read", "public-read-write")), Bucket = String, BucketKeyEnabled = Optional(Boolean), CacheControl = Optional(String), ChecksumAlgorithm = Optional(OneOf("CRC32", "CRC32C", "CRC64NVME", "MD5", "SHA1", "SHA256", "SHA512", "XXHASH128", "XXHASH3", "XXHASH64")), ChecksumType = Optional(OneOf("COMPOSITE", "FULL_OBJECT")), ContentDisposition = Optional(String), ContentEncoding = Optional(String), ContentLanguage = Optional(String), ContentType = Optional(String), ExpectedBucketOwner = Optional(String), Expires = Optional(String), GrantFullControl = Optional(String), GrantRead = Optional(String), GrantReadACP = Optional(String), GrantWriteACP = Optional(String), Key = String, Metadata = Optional(Map(String, String)), ObjectLockEventHold = Optional(OneOf("OFF", "ON")), ObjectLockEventHoldDurationDays = Optional(Number), ObjectLockEventHoldDurationYears = Optional(Number), ObjectLockLegalHoldStatus = Optional(OneOf("OFF", "ON")), ObjectLockMode = Optional(OneOf("COMPLIANCE", "GOVERNANCE")), ObjectLockRetainUntilDate = Optional(String), RequestPayer = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKey = Optional(String), SSECustomerKeyMD5 = Optional(String), SSEKMSEncryptionContext = Optional(String), SSEKMSKeyId = Optional(String), ServerSideEncryption = Optional(OneOf("AES256", "aws:backup", "aws:fsx", "aws:kms", "aws:kms:dsse")), StorageClass = Optional(OneOf("AWS_BACKUP_LOW_COST_WARM", "AWS_BACKUP_WARM", "DEEP_ARCHIVE", "EXPRESS_ONEZONE", "FSX_ONTAP", "FSX_OPENZFS", "GLACIER", "GLACIER_IR", "INTELLIGENT_TIERING", "ONEZONE_IA", "OUTPOSTS", "REDUCED_REDUNDANCY", "SNOW", "STANDARD", "STANDARD_IA")), Tagging = Optional(String), WebsiteRedirectLocation = Optional(String) }
--: CreateMultipartUpload_result = { AbortDate = Optional(String), AbortRuleId = Optional(String), Bucket = Optional(String), BucketKeyEnabled = Optional(Boolean), ChecksumAlgorithm = Optional(String), ChecksumType = Optional(String), Key = Optional(String), RequestCharged = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKeyMD5 = Optional(String), SSEKMSEncryptionContext = Optional(String), SSEKMSKeyId = Optional(String), ServerSideEncryption = Optional(String), UploadId = Optional(String), VersionId = Optional(String) }
--: DeleteObject_arguments = { Bucket = String, BypassGovernanceRetention = Optional(Boolean), ExpectedBucketOwner = Optional(String), IfMatch = Optional(String), IfMatchLastModifiedTime = Optional(String), IfMatchSize = Optional(Number), Key = String, MFA = Optional(String), RequestPayer = Optional(String), VersionId = Optional(String) }
--: DeleteObject_result = { DeleteMarker = Optional(Boolean), RequestCharged = Optional(String), VersionId = Optional(String) }
--: GetObject_arguments = { Bucket = String, ChecksumMode = Optional(String), ExpectedBucketOwner = Optional(String), IfMatch = Optional(String), IfModifiedSince = Optional(String), IfNoneMatch = Optional(String), IfUnmodifiedSince = Optional(String), Key = String, PartNumber = Optional(Number), Range = Optional(String), RequestPayer = Optional(String), ResponseCacheControl = Optional(String), ResponseContentDisposition = Optional(String), ResponseContentEncoding = Optional(String), ResponseContentLanguage = Optional(String), ResponseContentType = Optional(String), ResponseExpires = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKey = Optional(String), SSECustomerKeyMD5 = Optional(String), VersionId = Optional(String) }
--: GetObject_result = { AcceptRanges = Optional(String), Body = Optional(String), BucketKeyEnabled = Optional(Boolean), CacheControl = Optional(String), ChecksumCRC32 = Optional(String), ChecksumCRC32C = Optional(String), ChecksumCRC64NVME = Optional(String), ChecksumMD5 = Optional(String), ChecksumSHA1 = Optional(String), ChecksumSHA256 = Optional(String), ChecksumSHA512 = Optional(String), ChecksumType = Optional(String), ChecksumXXHASH128 = Optional(String), ChecksumXXHASH3 = Optional(String), ChecksumXXHASH64 = Optional(String), ContentDisposition = Optional(String), ContentEncoding = Optional(String), ContentLanguage = Optional(String), ContentLength = Optional(Number), ContentRange = Optional(String), ContentType = Optional(String), DeleteMarker = Optional(Boolean), ETag = Optional(String), Expiration = Optional(String), Expires = Optional(String), LastModified = Optional(String), Metadata = Optional(Map(String, String)), MissingMeta = Optional(Number), ObjectLockEventHold = Optional(String), ObjectLockEventHoldDurationDays = Optional(Number), ObjectLockEventHoldDurationYears = Optional(Number), ObjectLockLegalHoldStatus = Optional(String), ObjectLockMode = Optional(String), ObjectLockRetainUntilDate = Optional(String), PartsCount = Optional(Number), ReplicationStatus = Optional(String), RequestCharged = Optional(String), Restore = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKeyMD5 = Optional(String), SSEKMSKeyId = Optional(String), ServerSideEncryption = Optional(String), StorageClass = Optional(String), TagCount = Optional(Number), VersionId = Optional(String), WebsiteRedirectLocation = Optional(String) }
--: GetObjectTagging_arguments = { Bucket = String, ExpectedBucketOwner = Optional(String), Key = String, RequestPayer = Optional(String), VersionId = Optional(String) }
--: Tag = { Key = String, Value = String }
--: GetObjectTagging_result = { TagSet = List(Tag), VersionId = Optional(String) }
--: HeadObject_arguments = { Bucket = String, ChecksumMode = Optional(String), ExpectedBucketOwner = Optional(String), IfMatch = Optional(String), IfModifiedSince = Optional(String), IfNoneMatch = Optional(String), IfUnmodifiedSince = Optional(String), Key = String, PartNumber = Optional(Number), Range = Optional(String), RequestPayer = Optional(String), ResponseCacheControl = Optional(String), ResponseContentDisposition = Optional(String), ResponseContentEncoding = Optional(String), ResponseContentLanguage = Optional(String), ResponseContentType = Optional(String), ResponseExpires = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKey = Optional(String), SSECustomerKeyMD5 = Optional(String), VersionId = Optional(String) }
--: HeadObject_result = { AcceptRanges = Optional(String), ArchiveStatus = Optional(String), BucketKeyEnabled = Optional(Boolean), CacheControl = Optional(String), ChecksumCRC32 = Optional(String), ChecksumCRC32C = Optional(String), ChecksumCRC64NVME = Optional(String), ChecksumMD5 = Optional(String), ChecksumSHA1 = Optional(String), ChecksumSHA256 = Optional(String), ChecksumSHA512 = Optional(String), ChecksumType = Optional(String), ChecksumXXHASH128 = Optional(String), ChecksumXXHASH3 = Optional(String), ChecksumXXHASH64 = Optional(String), ContentDisposition = Optional(String), ContentEncoding = Optional(String), ContentLanguage = Optional(String), ContentLength = Optional(Number), ContentRange = Optional(String), ContentType = Optional(String), DeleteMarker = Optional(Boolean), ETag = Optional(String), Expiration = Optional(String), Expires = Optional(String), LastModified = Optional(String), Metadata = Optional(Map(String, String)), MissingMeta = Optional(Number), ObjectLockEventHold = Optional(String), ObjectLockEventHoldDurationDays = Optional(Number), ObjectLockEventHoldDurationYears = Optional(Number), ObjectLockLegalHoldStatus = Optional(String), ObjectLockMode = Optional(String), ObjectLockRetainUntilDate = Optional(String), PartsCount = Optional(Number), ReplicationStatus = Optional(String), RequestCharged = Optional(String), Restore = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKeyMD5 = Optional(String), SSEKMSKeyId = Optional(String), ServerSideEncryption = Optional(String), StorageClass = Optional(String), TagCount = Optional(Number), VersionId = Optional(String), WebsiteRedirectLocation = Optional(String) }
--: ListObjectsV2_arguments = { Bucket = String, ContinuationToken = Optional(String), Delimiter = Optional(String), EncodingType = Optional(String), ExpectedBucketOwner = Optional(String), FetchOwner = Optional(Boolean), MaxKeys = Optional(Number), OptionalObjectAttributes = Optional(List(String)), Prefix = Optional(String), RequestPayer = Optional(String), StartAfter = Optional(String) }
--: CommonPrefix = { Prefix = Optional(String) }
--: Owner = { DisplayName = Optional(String), ID = Optional(String) }
--: RestoreStatus = { IsRestoreInProgress = Optional(Boolean), RestoreExpiryDate = Optional(String) }
--: Object = { ChecksumAlgorithm = Optional(List(String)), ChecksumType = Optional(String), ETag = Optional(String), Key = Optional(String), LastModified = Optional(String), Owner = Optional(Owner), RestoreStatus = Optional(RestoreStatus), Size = Optional(Number), StorageClass = Optional(String) }
--: ListObjectsV2_result = { CommonPrefixes = Optional(List(CommonPrefix)), Contents = Optional(List(Object)), ContinuationToken = Optional(String), Delimiter = Optional(String), EncodingType = Optional(String), IsTruncated = Optional(Boolean), KeyCount = Optional(Number), MaxKeys = Optional(Number), Name = Optional(String), NextContinuationToken = Optional(String), Prefix = Optional(String), RequestCharged = Optional(String), StartAfter = Optional(String) }
--: PutObject_arguments = { ACL = Optional(OneOf("authenticated-read", "aws-exec-read", "bucket-owner-full-control", "bucket-owner-read", "private", "public-read", "public-read-write")), Body = Optional(String), Bucket = String, BucketKeyEnabled = Optional(Boolean), CacheControl = Optional(String), ChecksumAlgorithm = Optional(OneOf("CRC32", "CRC32C", "CRC64NVME", "MD5", "SHA1", "SHA256", "SHA512", "XXHASH128", "XXHASH3", "XXHASH64")), ChecksumCRC32 = Optional(String), ChecksumCRC32C = Optional(String), ChecksumCRC64NVME = Optional(String), ChecksumMD5 = Optional(String), ChecksumSHA1 = Optional(String), ChecksumSHA256 = Optional(String), ChecksumSHA512 = Optional(String), ChecksumXXHASH128 = Optional(String), ChecksumXXHASH3 = Optional(String), ChecksumXXHASH64 = Optional(String), ContentDisposition = Optional(String), ContentEncoding = Optional(String), ContentLanguage = Optional(String), ContentLength = Optional(Number), ContentMD5 = Optional(String), ContentType = Optional(String), ExpectedBucketOwner = Optional(String), Expires = Optional(String), GrantFullControl = Optional(String), GrantRead = Optional(String), GrantReadACP = Optional(String), GrantWriteACP = Optional(String), IfMatch = Optional(String), IfNoneMatch = Optional(String), Key = String, Metadata = Optional(Map(String, String)), ObjectLockEventHold = Optional(OneOf("OFF", "ON")), ObjectLockEventHoldDurationDays = Optional(Number), ObjectLockEventHoldDurationYears = Optional(Number), ObjectLockLegalHoldStatus = Optional(OneOf("OFF", "ON")), ObjectLockMode = Optional(OneOf("COMPLIANCE", "GOVERNANCE")), ObjectLockRetainUntilDate = Optional(String), RequestPayer = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKey = Optional(String), SSECustomerKeyMD5 = Optional(String), SSEKMSEncryptionContext = Optional(String), SSEKMSKeyId = Optional(String), ServerSideEncryption = Optional(OneOf("AES256", "aws:backup", "aws:fsx", "aws:kms", "aws:kms:dsse")), StorageClass = Optional(OneOf("AWS_BACKUP_LOW_COST_WARM", "AWS_BACKUP_WARM", "DEEP_ARCHIVE", "EXPRESS_ONEZONE", "FSX_ONTAP", "FSX_OPENZFS", "GLACIER", "GLACIER_IR", "INTELLIGENT_TIERING", "ONEZONE_IA", "OUTPOSTS", "REDUCED_REDUNDANCY", "SNOW", "STANDARD", "STANDARD_IA")), Tagging = Optional(String), WebsiteRedirectLocation = Optional(String), WriteOffsetBytes = Optional(Number) }
--: PutObject_result = { BucketKeyEnabled = Optional(Boolean), ChecksumCRC32 = Optional(String), ChecksumCRC32C = Optional(String), ChecksumCRC64NVME = Optional(String), ChecksumMD5 = Optional(String), ChecksumSHA1 = Optional(String), ChecksumSHA256 = Optional(String), ChecksumSHA512 = Optional(String), ChecksumType = Optional(String), ChecksumXXHASH128 = Optional(String), ChecksumXXHASH3 = Optional(String), ChecksumXXHASH64 = Optional(String), ETag = Optional(String), Expiration = Optional(String), RequestCharged = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKeyMD5 = Optional(String), SSEKMSEncryptionContext = Optional(String), SSEKMSKeyId = Optional(String), ServerSideEncryption = Optional(String), Size = Optional(Number), VersionId = Optional(String) }
--: Tagging = { TagSet = List(Tag) }
--: PutObjectTagging_arguments = { Bucket = String, ChecksumAlgorithm = Optional(OneOf("CRC32", "CRC32C", "CRC64NVME", "MD5", "SHA1", "SHA256", "SHA512", "XXHASH128", "XXHASH3", "XXHASH64")), ContentMD5 = Optional(String), ExpectedBucketOwner = Optional(String), Key = String, RequestPayer = Optional(String), Tagging = Tagging, VersionId = Optional(String) }
--: PutObjectTagging_result = { VersionId = Optional(String) }
--: UploadPart_arguments = { Body = Optional(String), Bucket = String, ChecksumAlgorithm = Optional(OneOf("CRC32", "CRC32C", "CRC64NVME", "MD5", "SHA1", "SHA256", "SHA512", "XXHASH128", "XXHASH3", "XXHASH64")), ChecksumCRC32 = Optional(String), ChecksumCRC32C = Optional(String), ChecksumCRC64NVME = Optional(String), ChecksumMD5 = Optional(String), ChecksumSHA1 = Optional(String), ChecksumSHA256 = Optional(String), ChecksumSHA512 = Optional(String), ChecksumXXHASH128 = Optional(String), ChecksumXXHASH3 = Optional(String), ChecksumXXHASH64 = Optional(String), ContentLength = Optional(Number), ContentMD5 = Optional(String), ExpectedBucketOwner = Optional(String), Key = String, PartNumber = Number, RequestPayer = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKey = Optional(String), SSECustomerKeyMD5 = Optional(String), UploadId = String }
--: UploadPart_result = { BucketKeyEnabled = Optional(Boolean), ChecksumCRC32 = Optional(String), ChecksumCRC32C = Optional(String), ChecksumCRC64NVME = Optional(String), ChecksumMD5 = Optional(String), ChecksumSHA1 = Optional(String), ChecksumSHA256 = Optional(String), ChecksumSHA512 = Optional(String), ChecksumXXHASH128 = Optional(String), ChecksumXXHASH3 = Optional(String), ChecksumXXHASH64 = Optional(String), ETag = Optional(String), RequestCharged = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKeyMD5 = Optional(String), SSEKMSKeyId = Optional(String), ServerSideEncryption = Optional(String), VersionId = Optional(String) }

function M.is_not_null(value)
	--: is(value, Optional(Json))
	--: returns(Boolean)
	return value ~= nil and not (type(value) == "table" and value.discriminator == "null")
end
function M.json_from_any(value)
	--: is(value, Json)
	--: returns(Json)
	return value
end
function M.any_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Json))
	return value
end
function M.json_from_text(value)
	--: is(value, String)
	--: returns(Json)
	return value
end
M.text_from_json = schema.text_from_json
function M.json_from_number(value)
	--: is(value, Number)
	--: returns(Json)
	return value
end
M.number_from_json = schema.number_from_json
function M.json_from_boolean(value)
	--: is(value, Boolean)
	--: returns(Json)
	return value
end
function M.boolean_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Boolean))
	if type(value) == "boolean" then return value end
	return nil
end

function M.json_from_AbortMultipartUpload_result(value)
	--: is(value, AbortMultipartUpload_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.RequestCharged
	if value_1 ~= nil then fields.RequestCharged = M.json_from_text(value_1) end
	local value_2 = value.VersionId
	if value_2 ~= nil then fields.VersionId = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.AbortMultipartUpload_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(AbortMultipartUpload_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.RequestCharged)
	if value_1 == nil and M.is_not_null(fields.RequestCharged) then return nil end
	local value_2 = M.text_from_json(fields.VersionId)
	if value_2 == nil and M.is_not_null(fields.VersionId) then return nil end
	return { RequestCharged = value_1, VersionId = value_2 }
end

function M.json_from_CompletedPart(value)
	--: is(value, CompletedPart)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.ChecksumCRC32
	if value_1 ~= nil then fields.ChecksumCRC32 = M.json_from_text(value_1) end
	local value_2 = value.ChecksumCRC32C
	if value_2 ~= nil then fields.ChecksumCRC32C = M.json_from_text(value_2) end
	local value_3 = value.ChecksumCRC64NVME
	if value_3 ~= nil then fields.ChecksumCRC64NVME = M.json_from_text(value_3) end
	local value_4 = value.ChecksumMD5
	if value_4 ~= nil then fields.ChecksumMD5 = M.json_from_text(value_4) end
	local value_5 = value.ChecksumSHA1
	if value_5 ~= nil then fields.ChecksumSHA1 = M.json_from_text(value_5) end
	local value_6 = value.ChecksumSHA256
	if value_6 ~= nil then fields.ChecksumSHA256 = M.json_from_text(value_6) end
	local value_7 = value.ChecksumSHA512
	if value_7 ~= nil then fields.ChecksumSHA512 = M.json_from_text(value_7) end
	local value_8 = value.ChecksumXXHASH128
	if value_8 ~= nil then fields.ChecksumXXHASH128 = M.json_from_text(value_8) end
	local value_9 = value.ChecksumXXHASH3
	if value_9 ~= nil then fields.ChecksumXXHASH3 = M.json_from_text(value_9) end
	local value_10 = value.ChecksumXXHASH64
	if value_10 ~= nil then fields.ChecksumXXHASH64 = M.json_from_text(value_10) end
	local value_11 = value.ETag
	if value_11 ~= nil then fields.ETag = M.json_from_text(value_11) end
	local value_12 = value.PartNumber
	if value_12 ~= nil then fields.PartNumber = M.json_from_number(value_12) end
	return { discriminator = "object", fields = fields }
end
function M.CompletedPart_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(CompletedPart))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.ChecksumCRC32)
	if value_1 == nil and M.is_not_null(fields.ChecksumCRC32) then return nil end
	local value_2 = M.text_from_json(fields.ChecksumCRC32C)
	if value_2 == nil and M.is_not_null(fields.ChecksumCRC32C) then return nil end
	local value_3 = M.text_from_json(fields.ChecksumCRC64NVME)
	if value_3 == nil and M.is_not_null(fields.ChecksumCRC64NVME) then return nil end
	local value_4 = M.text_from_json(fields.ChecksumMD5)
	if value_4 == nil and M.is_not_null(fields.ChecksumMD5) then return nil end
	local value_5 = M.text_from_json(fields.ChecksumSHA1)
	if value_5 == nil and M.is_not_null(fields.ChecksumSHA1) then return nil end
	local value_6 = M.text_from_json(fields.ChecksumSHA256)
	if value_6 == nil and M.is_not_null(fields.ChecksumSHA256) then return nil end
	local value_7 = M.text_from_json(fields.ChecksumSHA512)
	if value_7 == nil and M.is_not_null(fields.ChecksumSHA512) then return nil end
	local value_8 = M.text_from_json(fields.ChecksumXXHASH128)
	if value_8 == nil and M.is_not_null(fields.ChecksumXXHASH128) then return nil end
	local value_9 = M.text_from_json(fields.ChecksumXXHASH3)
	if value_9 == nil and M.is_not_null(fields.ChecksumXXHASH3) then return nil end
	local value_10 = M.text_from_json(fields.ChecksumXXHASH64)
	if value_10 == nil and M.is_not_null(fields.ChecksumXXHASH64) then return nil end
	local value_11 = M.text_from_json(fields.ETag)
	if value_11 == nil and M.is_not_null(fields.ETag) then return nil end
	local value_12 = M.number_from_json(fields.PartNumber)
	if value_12 == nil and M.is_not_null(fields.PartNumber) then return nil end
	return { ChecksumCRC32 = value_1, ChecksumCRC32C = value_2, ChecksumCRC64NVME = value_3, ChecksumMD5 = value_4, ChecksumSHA1 = value_5, ChecksumSHA256 = value_6, ChecksumSHA512 = value_7, ChecksumXXHASH128 = value_8, ChecksumXXHASH3 = value_9, ChecksumXXHASH64 = value_10, ETag = value_11, PartNumber = value_12 }
end

function M.json_from_List_of_CompletedPart(value)
	--: is(value, List(CompletedPart))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_CompletedPart(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_CompletedPart_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(CompletedPart)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(CompletedPart))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.CompletedPart_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_CompletedMultipartUpload(value)
	--: is(value, CompletedMultipartUpload)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.Parts
	if value_1 ~= nil then fields.Parts = M.json_from_List_of_CompletedPart(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.CompletedMultipartUpload_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(CompletedMultipartUpload))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_CompletedPart_from_json(fields.Parts)
	if value_1 == nil and M.is_not_null(fields.Parts) then return nil end
	return { Parts = value_1 }
end

function M.json_from_CompleteMultipartUpload_result(value)
	--: is(value, CompleteMultipartUpload_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.Bucket
	if value_1 ~= nil then fields.Bucket = M.json_from_text(value_1) end
	local value_2 = value.BucketKeyEnabled
	if value_2 ~= nil then fields.BucketKeyEnabled = M.json_from_boolean(value_2) end
	local value_3 = value.ChecksumCRC32
	if value_3 ~= nil then fields.ChecksumCRC32 = M.json_from_text(value_3) end
	local value_4 = value.ChecksumCRC32C
	if value_4 ~= nil then fields.ChecksumCRC32C = M.json_from_text(value_4) end
	local value_5 = value.ChecksumCRC64NVME
	if value_5 ~= nil then fields.ChecksumCRC64NVME = M.json_from_text(value_5) end
	local value_6 = value.ChecksumMD5
	if value_6 ~= nil then fields.ChecksumMD5 = M.json_from_text(value_6) end
	local value_7 = value.ChecksumSHA1
	if value_7 ~= nil then fields.ChecksumSHA1 = M.json_from_text(value_7) end
	local value_8 = value.ChecksumSHA256
	if value_8 ~= nil then fields.ChecksumSHA256 = M.json_from_text(value_8) end
	local value_9 = value.ChecksumSHA512
	if value_9 ~= nil then fields.ChecksumSHA512 = M.json_from_text(value_9) end
	local value_10 = value.ChecksumType
	if value_10 ~= nil then fields.ChecksumType = M.json_from_text(value_10) end
	local value_11 = value.ChecksumXXHASH128
	if value_11 ~= nil then fields.ChecksumXXHASH128 = M.json_from_text(value_11) end
	local value_12 = value.ChecksumXXHASH3
	if value_12 ~= nil then fields.ChecksumXXHASH3 = M.json_from_text(value_12) end
	local value_13 = value.ChecksumXXHASH64
	if value_13 ~= nil then fields.ChecksumXXHASH64 = M.json_from_text(value_13) end
	local value_14 = value.ETag
	if value_14 ~= nil then fields.ETag = M.json_from_text(value_14) end
	local value_15 = value.Expiration
	if value_15 ~= nil then fields.Expiration = M.json_from_text(value_15) end
	local value_16 = value.Key
	if value_16 ~= nil then fields.Key = M.json_from_text(value_16) end
	local value_17 = value.Location
	if value_17 ~= nil then fields.Location = M.json_from_text(value_17) end
	local value_18 = value.RequestCharged
	if value_18 ~= nil then fields.RequestCharged = M.json_from_text(value_18) end
	local value_19 = value.SSEKMSKeyId
	if value_19 ~= nil then fields.SSEKMSKeyId = M.json_from_text(value_19) end
	local value_20 = value.ServerSideEncryption
	if value_20 ~= nil then fields.ServerSideEncryption = M.json_from_text(value_20) end
	local value_21 = value.VersionId
	if value_21 ~= nil then fields.VersionId = M.json_from_text(value_21) end
	return { discriminator = "object", fields = fields }
end
function M.CompleteMultipartUpload_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(CompleteMultipartUpload_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.Bucket)
	if value_1 == nil and M.is_not_null(fields.Bucket) then return nil end
	local value_2 = M.boolean_from_json(fields.BucketKeyEnabled)
	if value_2 == nil and M.is_not_null(fields.BucketKeyEnabled) then return nil end
	local value_3 = M.text_from_json(fields.ChecksumCRC32)
	if value_3 == nil and M.is_not_null(fields.ChecksumCRC32) then return nil end
	local value_4 = M.text_from_json(fields.ChecksumCRC32C)
	if value_4 == nil and M.is_not_null(fields.ChecksumCRC32C) then return nil end
	local value_5 = M.text_from_json(fields.ChecksumCRC64NVME)
	if value_5 == nil and M.is_not_null(fields.ChecksumCRC64NVME) then return nil end
	local value_6 = M.text_from_json(fields.ChecksumMD5)
	if value_6 == nil and M.is_not_null(fields.ChecksumMD5) then return nil end
	local value_7 = M.text_from_json(fields.ChecksumSHA1)
	if value_7 == nil and M.is_not_null(fields.ChecksumSHA1) then return nil end
	local value_8 = M.text_from_json(fields.ChecksumSHA256)
	if value_8 == nil and M.is_not_null(fields.ChecksumSHA256) then return nil end
	local value_9 = M.text_from_json(fields.ChecksumSHA512)
	if value_9 == nil and M.is_not_null(fields.ChecksumSHA512) then return nil end
	local value_10 = M.text_from_json(fields.ChecksumType)
	if value_10 == nil and M.is_not_null(fields.ChecksumType) then return nil end
	local value_11 = M.text_from_json(fields.ChecksumXXHASH128)
	if value_11 == nil and M.is_not_null(fields.ChecksumXXHASH128) then return nil end
	local value_12 = M.text_from_json(fields.ChecksumXXHASH3)
	if value_12 == nil and M.is_not_null(fields.ChecksumXXHASH3) then return nil end
	local value_13 = M.text_from_json(fields.ChecksumXXHASH64)
	if value_13 == nil and M.is_not_null(fields.ChecksumXXHASH64) then return nil end
	local value_14 = M.text_from_json(fields.ETag)
	if value_14 == nil and M.is_not_null(fields.ETag) then return nil end
	local value_15 = M.text_from_json(fields.Expiration)
	if value_15 == nil and M.is_not_null(fields.Expiration) then return nil end
	local value_16 = M.text_from_json(fields.Key)
	if value_16 == nil and M.is_not_null(fields.Key) then return nil end
	local value_17 = M.text_from_json(fields.Location)
	if value_17 == nil and M.is_not_null(fields.Location) then return nil end
	local value_18 = M.text_from_json(fields.RequestCharged)
	if value_18 == nil and M.is_not_null(fields.RequestCharged) then return nil end
	local value_19 = M.text_from_json(fields.SSEKMSKeyId)
	if value_19 == nil and M.is_not_null(fields.SSEKMSKeyId) then return nil end
	local value_20 = M.text_from_json(fields.ServerSideEncryption)
	if value_20 == nil and M.is_not_null(fields.ServerSideEncryption) then return nil end
	local value_21 = M.text_from_json(fields.VersionId)
	if value_21 == nil and M.is_not_null(fields.VersionId) then return nil end
	return { Bucket = value_1, BucketKeyEnabled = value_2, ChecksumCRC32 = value_3, ChecksumCRC32C = value_4, ChecksumCRC64NVME = value_5, ChecksumMD5 = value_6, ChecksumSHA1 = value_7, ChecksumSHA256 = value_8, ChecksumSHA512 = value_9, ChecksumType = value_10, ChecksumXXHASH128 = value_11, ChecksumXXHASH3 = value_12, ChecksumXXHASH64 = value_13, ETag = value_14, Expiration = value_15, Key = value_16, Location = value_17, RequestCharged = value_18, SSEKMSKeyId = value_19, ServerSideEncryption = value_20, VersionId = value_21 }
end

function M.json_from_Map_of_text(value)
	--: is(value, Map(String, String))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_text(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_text_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, String)))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, String))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.text_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_CreateMultipartUpload_result(value)
	--: is(value, CreateMultipartUpload_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.AbortDate
	if value_1 ~= nil then fields.AbortDate = M.json_from_text(value_1) end
	local value_2 = value.AbortRuleId
	if value_2 ~= nil then fields.AbortRuleId = M.json_from_text(value_2) end
	local value_3 = value.Bucket
	if value_3 ~= nil then fields.Bucket = M.json_from_text(value_3) end
	local value_4 = value.BucketKeyEnabled
	if value_4 ~= nil then fields.BucketKeyEnabled = M.json_from_boolean(value_4) end
	local value_5 = value.ChecksumAlgorithm
	if value_5 ~= nil then fields.ChecksumAlgorithm = M.json_from_text(value_5) end
	local value_6 = value.ChecksumType
	if value_6 ~= nil then fields.ChecksumType = M.json_from_text(value_6) end
	local value_7 = value.Key
	if value_7 ~= nil then fields.Key = M.json_from_text(value_7) end
	local value_8 = value.RequestCharged
	if value_8 ~= nil then fields.RequestCharged = M.json_from_text(value_8) end
	local value_9 = value.SSECustomerAlgorithm
	if value_9 ~= nil then fields.SSECustomerAlgorithm = M.json_from_text(value_9) end
	local value_10 = value.SSECustomerKeyMD5
	if value_10 ~= nil then fields.SSECustomerKeyMD5 = M.json_from_text(value_10) end
	local value_11 = value.SSEKMSEncryptionContext
	if value_11 ~= nil then fields.SSEKMSEncryptionContext = M.json_from_text(value_11) end
	local value_12 = value.SSEKMSKeyId
	if value_12 ~= nil then fields.SSEKMSKeyId = M.json_from_text(value_12) end
	local value_13 = value.ServerSideEncryption
	if value_13 ~= nil then fields.ServerSideEncryption = M.json_from_text(value_13) end
	local value_14 = value.UploadId
	if value_14 ~= nil then fields.UploadId = M.json_from_text(value_14) end
	local value_15 = value.VersionId
	if value_15 ~= nil then fields.VersionId = M.json_from_text(value_15) end
	return { discriminator = "object", fields = fields }
end
function M.CreateMultipartUpload_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(CreateMultipartUpload_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.AbortDate)
	if value_1 == nil and M.is_not_null(fields.AbortDate) then return nil end
	local value_2 = M.text_from_json(fields.AbortRuleId)
	if value_2 == nil and M.is_not_null(fields.AbortRuleId) then return nil end
	local value_3 = M.text_from_json(fields.Bucket)
	if value_3 == nil and M.is_not_null(fields.Bucket) then return nil end
	local value_4 = M.boolean_from_json(fields.BucketKeyEnabled)
	if value_4 == nil and M.is_not_null(fields.BucketKeyEnabled) then return nil end
	local value_5 = M.text_from_json(fields.ChecksumAlgorithm)
	if value_5 == nil and M.is_not_null(fields.ChecksumAlgorithm) then return nil end
	local value_6 = M.text_from_json(fields.ChecksumType)
	if value_6 == nil and M.is_not_null(fields.ChecksumType) then return nil end
	local value_7 = M.text_from_json(fields.Key)
	if value_7 == nil and M.is_not_null(fields.Key) then return nil end
	local value_8 = M.text_from_json(fields.RequestCharged)
	if value_8 == nil and M.is_not_null(fields.RequestCharged) then return nil end
	local value_9 = M.text_from_json(fields.SSECustomerAlgorithm)
	if value_9 == nil and M.is_not_null(fields.SSECustomerAlgorithm) then return nil end
	local value_10 = M.text_from_json(fields.SSECustomerKeyMD5)
	if value_10 == nil and M.is_not_null(fields.SSECustomerKeyMD5) then return nil end
	local value_11 = M.text_from_json(fields.SSEKMSEncryptionContext)
	if value_11 == nil and M.is_not_null(fields.SSEKMSEncryptionContext) then return nil end
	local value_12 = M.text_from_json(fields.SSEKMSKeyId)
	if value_12 == nil and M.is_not_null(fields.SSEKMSKeyId) then return nil end
	local value_13 = M.text_from_json(fields.ServerSideEncryption)
	if value_13 == nil and M.is_not_null(fields.ServerSideEncryption) then return nil end
	local value_14 = M.text_from_json(fields.UploadId)
	if value_14 == nil and M.is_not_null(fields.UploadId) then return nil end
	local value_15 = M.text_from_json(fields.VersionId)
	if value_15 == nil and M.is_not_null(fields.VersionId) then return nil end
	return { AbortDate = value_1, AbortRuleId = value_2, Bucket = value_3, BucketKeyEnabled = value_4, ChecksumAlgorithm = value_5, ChecksumType = value_6, Key = value_7, RequestCharged = value_8, SSECustomerAlgorithm = value_9, SSECustomerKeyMD5 = value_10, SSEKMSEncryptionContext = value_11, SSEKMSKeyId = value_12, ServerSideEncryption = value_13, UploadId = value_14, VersionId = value_15 }
end

function M.json_from_DeleteObject_result(value)
	--: is(value, DeleteObject_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.DeleteMarker
	if value_1 ~= nil then fields.DeleteMarker = M.json_from_boolean(value_1) end
	local value_2 = value.RequestCharged
	if value_2 ~= nil then fields.RequestCharged = M.json_from_text(value_2) end
	local value_3 = value.VersionId
	if value_3 ~= nil then fields.VersionId = M.json_from_text(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.DeleteObject_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DeleteObject_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.DeleteMarker)
	if value_1 == nil and M.is_not_null(fields.DeleteMarker) then return nil end
	local value_2 = M.text_from_json(fields.RequestCharged)
	if value_2 == nil and M.is_not_null(fields.RequestCharged) then return nil end
	local value_3 = M.text_from_json(fields.VersionId)
	if value_3 == nil and M.is_not_null(fields.VersionId) then return nil end
	return { DeleteMarker = value_1, RequestCharged = value_2, VersionId = value_3 }
end

function M.json_from_GetObject_result(value)
	--: is(value, GetObject_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.AcceptRanges
	if value_1 ~= nil then fields.AcceptRanges = M.json_from_text(value_1) end
	local value_2 = value.Body
	if value_2 ~= nil then fields.Body = M.json_from_text(value_2) end
	local value_3 = value.BucketKeyEnabled
	if value_3 ~= nil then fields.BucketKeyEnabled = M.json_from_boolean(value_3) end
	local value_4 = value.CacheControl
	if value_4 ~= nil then fields.CacheControl = M.json_from_text(value_4) end
	local value_5 = value.ChecksumCRC32
	if value_5 ~= nil then fields.ChecksumCRC32 = M.json_from_text(value_5) end
	local value_6 = value.ChecksumCRC32C
	if value_6 ~= nil then fields.ChecksumCRC32C = M.json_from_text(value_6) end
	local value_7 = value.ChecksumCRC64NVME
	if value_7 ~= nil then fields.ChecksumCRC64NVME = M.json_from_text(value_7) end
	local value_8 = value.ChecksumMD5
	if value_8 ~= nil then fields.ChecksumMD5 = M.json_from_text(value_8) end
	local value_9 = value.ChecksumSHA1
	if value_9 ~= nil then fields.ChecksumSHA1 = M.json_from_text(value_9) end
	local value_10 = value.ChecksumSHA256
	if value_10 ~= nil then fields.ChecksumSHA256 = M.json_from_text(value_10) end
	local value_11 = value.ChecksumSHA512
	if value_11 ~= nil then fields.ChecksumSHA512 = M.json_from_text(value_11) end
	local value_12 = value.ChecksumType
	if value_12 ~= nil then fields.ChecksumType = M.json_from_text(value_12) end
	local value_13 = value.ChecksumXXHASH128
	if value_13 ~= nil then fields.ChecksumXXHASH128 = M.json_from_text(value_13) end
	local value_14 = value.ChecksumXXHASH3
	if value_14 ~= nil then fields.ChecksumXXHASH3 = M.json_from_text(value_14) end
	local value_15 = value.ChecksumXXHASH64
	if value_15 ~= nil then fields.ChecksumXXHASH64 = M.json_from_text(value_15) end
	local value_16 = value.ContentDisposition
	if value_16 ~= nil then fields.ContentDisposition = M.json_from_text(value_16) end
	local value_17 = value.ContentEncoding
	if value_17 ~= nil then fields.ContentEncoding = M.json_from_text(value_17) end
	local value_18 = value.ContentLanguage
	if value_18 ~= nil then fields.ContentLanguage = M.json_from_text(value_18) end
	local value_19 = value.ContentLength
	if value_19 ~= nil then fields.ContentLength = M.json_from_number(value_19) end
	local value_20 = value.ContentRange
	if value_20 ~= nil then fields.ContentRange = M.json_from_text(value_20) end
	local value_21 = value.ContentType
	if value_21 ~= nil then fields.ContentType = M.json_from_text(value_21) end
	local value_22 = value.DeleteMarker
	if value_22 ~= nil then fields.DeleteMarker = M.json_from_boolean(value_22) end
	local value_23 = value.ETag
	if value_23 ~= nil then fields.ETag = M.json_from_text(value_23) end
	local value_24 = value.Expiration
	if value_24 ~= nil then fields.Expiration = M.json_from_text(value_24) end
	local value_25 = value.Expires
	if value_25 ~= nil then fields.Expires = M.json_from_text(value_25) end
	local value_26 = value.LastModified
	if value_26 ~= nil then fields.LastModified = M.json_from_text(value_26) end
	local value_27 = value.Metadata
	if value_27 ~= nil then fields.Metadata = M.json_from_Map_of_text(value_27) end
	local value_28 = value.MissingMeta
	if value_28 ~= nil then fields.MissingMeta = M.json_from_number(value_28) end
	local value_29 = value.ObjectLockEventHold
	if value_29 ~= nil then fields.ObjectLockEventHold = M.json_from_text(value_29) end
	local value_30 = value.ObjectLockEventHoldDurationDays
	if value_30 ~= nil then fields.ObjectLockEventHoldDurationDays = M.json_from_number(value_30) end
	local value_31 = value.ObjectLockEventHoldDurationYears
	if value_31 ~= nil then fields.ObjectLockEventHoldDurationYears = M.json_from_number(value_31) end
	local value_32 = value.ObjectLockLegalHoldStatus
	if value_32 ~= nil then fields.ObjectLockLegalHoldStatus = M.json_from_text(value_32) end
	local value_33 = value.ObjectLockMode
	if value_33 ~= nil then fields.ObjectLockMode = M.json_from_text(value_33) end
	local value_34 = value.ObjectLockRetainUntilDate
	if value_34 ~= nil then fields.ObjectLockRetainUntilDate = M.json_from_text(value_34) end
	local value_35 = value.PartsCount
	if value_35 ~= nil then fields.PartsCount = M.json_from_number(value_35) end
	local value_36 = value.ReplicationStatus
	if value_36 ~= nil then fields.ReplicationStatus = M.json_from_text(value_36) end
	local value_37 = value.RequestCharged
	if value_37 ~= nil then fields.RequestCharged = M.json_from_text(value_37) end
	local value_38 = value.Restore
	if value_38 ~= nil then fields.Restore = M.json_from_text(value_38) end
	local value_39 = value.SSECustomerAlgorithm
	if value_39 ~= nil then fields.SSECustomerAlgorithm = M.json_from_text(value_39) end
	local value_40 = value.SSECustomerKeyMD5
	if value_40 ~= nil then fields.SSECustomerKeyMD5 = M.json_from_text(value_40) end
	local value_41 = value.SSEKMSKeyId
	if value_41 ~= nil then fields.SSEKMSKeyId = M.json_from_text(value_41) end
	local value_42 = value.ServerSideEncryption
	if value_42 ~= nil then fields.ServerSideEncryption = M.json_from_text(value_42) end
	local value_43 = value.StorageClass
	if value_43 ~= nil then fields.StorageClass = M.json_from_text(value_43) end
	local value_44 = value.TagCount
	if value_44 ~= nil then fields.TagCount = M.json_from_number(value_44) end
	local value_45 = value.VersionId
	if value_45 ~= nil then fields.VersionId = M.json_from_text(value_45) end
	local value_46 = value.WebsiteRedirectLocation
	if value_46 ~= nil then fields.WebsiteRedirectLocation = M.json_from_text(value_46) end
	return { discriminator = "object", fields = fields }
end
function M.GetObject_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetObject_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.AcceptRanges)
	if value_1 == nil and M.is_not_null(fields.AcceptRanges) then return nil end
	local value_2 = M.text_from_json(fields.Body)
	if value_2 == nil and M.is_not_null(fields.Body) then return nil end
	local value_3 = M.boolean_from_json(fields.BucketKeyEnabled)
	if value_3 == nil and M.is_not_null(fields.BucketKeyEnabled) then return nil end
	local value_4 = M.text_from_json(fields.CacheControl)
	if value_4 == nil and M.is_not_null(fields.CacheControl) then return nil end
	local value_5 = M.text_from_json(fields.ChecksumCRC32)
	if value_5 == nil and M.is_not_null(fields.ChecksumCRC32) then return nil end
	local value_6 = M.text_from_json(fields.ChecksumCRC32C)
	if value_6 == nil and M.is_not_null(fields.ChecksumCRC32C) then return nil end
	local value_7 = M.text_from_json(fields.ChecksumCRC64NVME)
	if value_7 == nil and M.is_not_null(fields.ChecksumCRC64NVME) then return nil end
	local value_8 = M.text_from_json(fields.ChecksumMD5)
	if value_8 == nil and M.is_not_null(fields.ChecksumMD5) then return nil end
	local value_9 = M.text_from_json(fields.ChecksumSHA1)
	if value_9 == nil and M.is_not_null(fields.ChecksumSHA1) then return nil end
	local value_10 = M.text_from_json(fields.ChecksumSHA256)
	if value_10 == nil and M.is_not_null(fields.ChecksumSHA256) then return nil end
	local value_11 = M.text_from_json(fields.ChecksumSHA512)
	if value_11 == nil and M.is_not_null(fields.ChecksumSHA512) then return nil end
	local value_12 = M.text_from_json(fields.ChecksumType)
	if value_12 == nil and M.is_not_null(fields.ChecksumType) then return nil end
	local value_13 = M.text_from_json(fields.ChecksumXXHASH128)
	if value_13 == nil and M.is_not_null(fields.ChecksumXXHASH128) then return nil end
	local value_14 = M.text_from_json(fields.ChecksumXXHASH3)
	if value_14 == nil and M.is_not_null(fields.ChecksumXXHASH3) then return nil end
	local value_15 = M.text_from_json(fields.ChecksumXXHASH64)
	if value_15 == nil and M.is_not_null(fields.ChecksumXXHASH64) then return nil end
	local value_16 = M.text_from_json(fields.ContentDisposition)
	if value_16 == nil and M.is_not_null(fields.ContentDisposition) then return nil end
	local value_17 = M.text_from_json(fields.ContentEncoding)
	if value_17 == nil and M.is_not_null(fields.ContentEncoding) then return nil end
	local value_18 = M.text_from_json(fields.ContentLanguage)
	if value_18 == nil and M.is_not_null(fields.ContentLanguage) then return nil end
	local value_19 = M.number_from_json(fields.ContentLength)
	if value_19 == nil and M.is_not_null(fields.ContentLength) then return nil end
	local value_20 = M.text_from_json(fields.ContentRange)
	if value_20 == nil and M.is_not_null(fields.ContentRange) then return nil end
	local value_21 = M.text_from_json(fields.ContentType)
	if value_21 == nil and M.is_not_null(fields.ContentType) then return nil end
	local value_22 = M.boolean_from_json(fields.DeleteMarker)
	if value_22 == nil and M.is_not_null(fields.DeleteMarker) then return nil end
	local value_23 = M.text_from_json(fields.ETag)
	if value_23 == nil and M.is_not_null(fields.ETag) then return nil end
	local value_24 = M.text_from_json(fields.Expiration)
	if value_24 == nil and M.is_not_null(fields.Expiration) then return nil end
	local value_25 = M.text_from_json(fields.Expires)
	if value_25 == nil and M.is_not_null(fields.Expires) then return nil end
	local value_26 = M.text_from_json(fields.LastModified)
	if value_26 == nil and M.is_not_null(fields.LastModified) then return nil end
	local value_27 = M.Map_of_text_from_json(fields.Metadata)
	if value_27 == nil and M.is_not_null(fields.Metadata) then return nil end
	local value_28 = M.number_from_json(fields.MissingMeta)
	if value_28 == nil and M.is_not_null(fields.MissingMeta) then return nil end
	local value_29 = M.text_from_json(fields.ObjectLockEventHold)
	if value_29 == nil and M.is_not_null(fields.ObjectLockEventHold) then return nil end
	local value_30 = M.number_from_json(fields.ObjectLockEventHoldDurationDays)
	if value_30 == nil and M.is_not_null(fields.ObjectLockEventHoldDurationDays) then return nil end
	local value_31 = M.number_from_json(fields.ObjectLockEventHoldDurationYears)
	if value_31 == nil and M.is_not_null(fields.ObjectLockEventHoldDurationYears) then return nil end
	local value_32 = M.text_from_json(fields.ObjectLockLegalHoldStatus)
	if value_32 == nil and M.is_not_null(fields.ObjectLockLegalHoldStatus) then return nil end
	local value_33 = M.text_from_json(fields.ObjectLockMode)
	if value_33 == nil and M.is_not_null(fields.ObjectLockMode) then return nil end
	local value_34 = M.text_from_json(fields.ObjectLockRetainUntilDate)
	if value_34 == nil and M.is_not_null(fields.ObjectLockRetainUntilDate) then return nil end
	local value_35 = M.number_from_json(fields.PartsCount)
	if value_35 == nil and M.is_not_null(fields.PartsCount) then return nil end
	local value_36 = M.text_from_json(fields.ReplicationStatus)
	if value_36 == nil and M.is_not_null(fields.ReplicationStatus) then return nil end
	local value_37 = M.text_from_json(fields.RequestCharged)
	if value_37 == nil and M.is_not_null(fields.RequestCharged) then return nil end
	local value_38 = M.text_from_json(fields.Restore)
	if value_38 == nil and M.is_not_null(fields.Restore) then return nil end
	local value_39 = M.text_from_json(fields.SSECustomerAlgorithm)
	if value_39 == nil and M.is_not_null(fields.SSECustomerAlgorithm) then return nil end
	local value_40 = M.text_from_json(fields.SSECustomerKeyMD5)
	if value_40 == nil and M.is_not_null(fields.SSECustomerKeyMD5) then return nil end
	local value_41 = M.text_from_json(fields.SSEKMSKeyId)
	if value_41 == nil and M.is_not_null(fields.SSEKMSKeyId) then return nil end
	local value_42 = M.text_from_json(fields.ServerSideEncryption)
	if value_42 == nil and M.is_not_null(fields.ServerSideEncryption) then return nil end
	local value_43 = M.text_from_json(fields.StorageClass)
	if value_43 == nil and M.is_not_null(fields.StorageClass) then return nil end
	local value_44 = M.number_from_json(fields.TagCount)
	if value_44 == nil and M.is_not_null(fields.TagCount) then return nil end
	local value_45 = M.text_from_json(fields.VersionId)
	if value_45 == nil and M.is_not_null(fields.VersionId) then return nil end
	local value_46 = M.text_from_json(fields.WebsiteRedirectLocation)
	if value_46 == nil and M.is_not_null(fields.WebsiteRedirectLocation) then return nil end
	return { AcceptRanges = value_1, Body = value_2, BucketKeyEnabled = value_3, CacheControl = value_4, ChecksumCRC32 = value_5, ChecksumCRC32C = value_6, ChecksumCRC64NVME = value_7, ChecksumMD5 = value_8, ChecksumSHA1 = value_9, ChecksumSHA256 = value_10, ChecksumSHA512 = value_11, ChecksumType = value_12, ChecksumXXHASH128 = value_13, ChecksumXXHASH3 = value_14, ChecksumXXHASH64 = value_15, ContentDisposition = value_16, ContentEncoding = value_17, ContentLanguage = value_18, ContentLength = value_19, ContentRange = value_20, ContentType = value_21, DeleteMarker = value_22, ETag = value_23, Expiration = value_24, Expires = value_25, LastModified = value_26, Metadata = value_27, MissingMeta = value_28, ObjectLockEventHold = value_29, ObjectLockEventHoldDurationDays = value_30, ObjectLockEventHoldDurationYears = value_31, ObjectLockLegalHoldStatus = value_32, ObjectLockMode = value_33, ObjectLockRetainUntilDate = value_34, PartsCount = value_35, ReplicationStatus = value_36, RequestCharged = value_37, Restore = value_38, SSECustomerAlgorithm = value_39, SSECustomerKeyMD5 = value_40, SSEKMSKeyId = value_41, ServerSideEncryption = value_42, StorageClass = value_43, TagCount = value_44, VersionId = value_45, WebsiteRedirectLocation = value_46 }
end

function M.json_from_Tag(value)
	--: is(value, Tag)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.Key = M.json_from_text(value.Key)
	fields.Value = M.json_from_text(value.Value)
	return { discriminator = "object", fields = fields }
end
function M.Tag_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Tag))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.Key)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.Value)
	if value_2 == nil then return nil end
	return { Key = value_1, Value = value_2 }
end

function M.json_from_List_of_Tag(value)
	--: is(value, List(Tag))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Tag(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Tag_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Tag)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Tag))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Tag_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_GetObjectTagging_result(value)
	--: is(value, GetObjectTagging_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.TagSet = M.json_from_List_of_Tag(value.TagSet)
	local value_2 = value.VersionId
	if value_2 ~= nil then fields.VersionId = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.GetObjectTagging_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetObjectTagging_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Tag_from_json(fields.TagSet)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.VersionId)
	if value_2 == nil and M.is_not_null(fields.VersionId) then return nil end
	return { TagSet = value_1, VersionId = value_2 }
end

function M.json_from_HeadObject_result(value)
	--: is(value, HeadObject_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.AcceptRanges
	if value_1 ~= nil then fields.AcceptRanges = M.json_from_text(value_1) end
	local value_2 = value.ArchiveStatus
	if value_2 ~= nil then fields.ArchiveStatus = M.json_from_text(value_2) end
	local value_3 = value.BucketKeyEnabled
	if value_3 ~= nil then fields.BucketKeyEnabled = M.json_from_boolean(value_3) end
	local value_4 = value.CacheControl
	if value_4 ~= nil then fields.CacheControl = M.json_from_text(value_4) end
	local value_5 = value.ChecksumCRC32
	if value_5 ~= nil then fields.ChecksumCRC32 = M.json_from_text(value_5) end
	local value_6 = value.ChecksumCRC32C
	if value_6 ~= nil then fields.ChecksumCRC32C = M.json_from_text(value_6) end
	local value_7 = value.ChecksumCRC64NVME
	if value_7 ~= nil then fields.ChecksumCRC64NVME = M.json_from_text(value_7) end
	local value_8 = value.ChecksumMD5
	if value_8 ~= nil then fields.ChecksumMD5 = M.json_from_text(value_8) end
	local value_9 = value.ChecksumSHA1
	if value_9 ~= nil then fields.ChecksumSHA1 = M.json_from_text(value_9) end
	local value_10 = value.ChecksumSHA256
	if value_10 ~= nil then fields.ChecksumSHA256 = M.json_from_text(value_10) end
	local value_11 = value.ChecksumSHA512
	if value_11 ~= nil then fields.ChecksumSHA512 = M.json_from_text(value_11) end
	local value_12 = value.ChecksumType
	if value_12 ~= nil then fields.ChecksumType = M.json_from_text(value_12) end
	local value_13 = value.ChecksumXXHASH128
	if value_13 ~= nil then fields.ChecksumXXHASH128 = M.json_from_text(value_13) end
	local value_14 = value.ChecksumXXHASH3
	if value_14 ~= nil then fields.ChecksumXXHASH3 = M.json_from_text(value_14) end
	local value_15 = value.ChecksumXXHASH64
	if value_15 ~= nil then fields.ChecksumXXHASH64 = M.json_from_text(value_15) end
	local value_16 = value.ContentDisposition
	if value_16 ~= nil then fields.ContentDisposition = M.json_from_text(value_16) end
	local value_17 = value.ContentEncoding
	if value_17 ~= nil then fields.ContentEncoding = M.json_from_text(value_17) end
	local value_18 = value.ContentLanguage
	if value_18 ~= nil then fields.ContentLanguage = M.json_from_text(value_18) end
	local value_19 = value.ContentLength
	if value_19 ~= nil then fields.ContentLength = M.json_from_number(value_19) end
	local value_20 = value.ContentRange
	if value_20 ~= nil then fields.ContentRange = M.json_from_text(value_20) end
	local value_21 = value.ContentType
	if value_21 ~= nil then fields.ContentType = M.json_from_text(value_21) end
	local value_22 = value.DeleteMarker
	if value_22 ~= nil then fields.DeleteMarker = M.json_from_boolean(value_22) end
	local value_23 = value.ETag
	if value_23 ~= nil then fields.ETag = M.json_from_text(value_23) end
	local value_24 = value.Expiration
	if value_24 ~= nil then fields.Expiration = M.json_from_text(value_24) end
	local value_25 = value.Expires
	if value_25 ~= nil then fields.Expires = M.json_from_text(value_25) end
	local value_26 = value.LastModified
	if value_26 ~= nil then fields.LastModified = M.json_from_text(value_26) end
	local value_27 = value.Metadata
	if value_27 ~= nil then fields.Metadata = M.json_from_Map_of_text(value_27) end
	local value_28 = value.MissingMeta
	if value_28 ~= nil then fields.MissingMeta = M.json_from_number(value_28) end
	local value_29 = value.ObjectLockEventHold
	if value_29 ~= nil then fields.ObjectLockEventHold = M.json_from_text(value_29) end
	local value_30 = value.ObjectLockEventHoldDurationDays
	if value_30 ~= nil then fields.ObjectLockEventHoldDurationDays = M.json_from_number(value_30) end
	local value_31 = value.ObjectLockEventHoldDurationYears
	if value_31 ~= nil then fields.ObjectLockEventHoldDurationYears = M.json_from_number(value_31) end
	local value_32 = value.ObjectLockLegalHoldStatus
	if value_32 ~= nil then fields.ObjectLockLegalHoldStatus = M.json_from_text(value_32) end
	local value_33 = value.ObjectLockMode
	if value_33 ~= nil then fields.ObjectLockMode = M.json_from_text(value_33) end
	local value_34 = value.ObjectLockRetainUntilDate
	if value_34 ~= nil then fields.ObjectLockRetainUntilDate = M.json_from_text(value_34) end
	local value_35 = value.PartsCount
	if value_35 ~= nil then fields.PartsCount = M.json_from_number(value_35) end
	local value_36 = value.ReplicationStatus
	if value_36 ~= nil then fields.ReplicationStatus = M.json_from_text(value_36) end
	local value_37 = value.RequestCharged
	if value_37 ~= nil then fields.RequestCharged = M.json_from_text(value_37) end
	local value_38 = value.Restore
	if value_38 ~= nil then fields.Restore = M.json_from_text(value_38) end
	local value_39 = value.SSECustomerAlgorithm
	if value_39 ~= nil then fields.SSECustomerAlgorithm = M.json_from_text(value_39) end
	local value_40 = value.SSECustomerKeyMD5
	if value_40 ~= nil then fields.SSECustomerKeyMD5 = M.json_from_text(value_40) end
	local value_41 = value.SSEKMSKeyId
	if value_41 ~= nil then fields.SSEKMSKeyId = M.json_from_text(value_41) end
	local value_42 = value.ServerSideEncryption
	if value_42 ~= nil then fields.ServerSideEncryption = M.json_from_text(value_42) end
	local value_43 = value.StorageClass
	if value_43 ~= nil then fields.StorageClass = M.json_from_text(value_43) end
	local value_44 = value.TagCount
	if value_44 ~= nil then fields.TagCount = M.json_from_number(value_44) end
	local value_45 = value.VersionId
	if value_45 ~= nil then fields.VersionId = M.json_from_text(value_45) end
	local value_46 = value.WebsiteRedirectLocation
	if value_46 ~= nil then fields.WebsiteRedirectLocation = M.json_from_text(value_46) end
	return { discriminator = "object", fields = fields }
end
function M.HeadObject_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(HeadObject_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.AcceptRanges)
	if value_1 == nil and M.is_not_null(fields.AcceptRanges) then return nil end
	local value_2 = M.text_from_json(fields.ArchiveStatus)
	if value_2 == nil and M.is_not_null(fields.ArchiveStatus) then return nil end
	local value_3 = M.boolean_from_json(fields.BucketKeyEnabled)
	if value_3 == nil and M.is_not_null(fields.BucketKeyEnabled) then return nil end
	local value_4 = M.text_from_json(fields.CacheControl)
	if value_4 == nil and M.is_not_null(fields.CacheControl) then return nil end
	local value_5 = M.text_from_json(fields.ChecksumCRC32)
	if value_5 == nil and M.is_not_null(fields.ChecksumCRC32) then return nil end
	local value_6 = M.text_from_json(fields.ChecksumCRC32C)
	if value_6 == nil and M.is_not_null(fields.ChecksumCRC32C) then return nil end
	local value_7 = M.text_from_json(fields.ChecksumCRC64NVME)
	if value_7 == nil and M.is_not_null(fields.ChecksumCRC64NVME) then return nil end
	local value_8 = M.text_from_json(fields.ChecksumMD5)
	if value_8 == nil and M.is_not_null(fields.ChecksumMD5) then return nil end
	local value_9 = M.text_from_json(fields.ChecksumSHA1)
	if value_9 == nil and M.is_not_null(fields.ChecksumSHA1) then return nil end
	local value_10 = M.text_from_json(fields.ChecksumSHA256)
	if value_10 == nil and M.is_not_null(fields.ChecksumSHA256) then return nil end
	local value_11 = M.text_from_json(fields.ChecksumSHA512)
	if value_11 == nil and M.is_not_null(fields.ChecksumSHA512) then return nil end
	local value_12 = M.text_from_json(fields.ChecksumType)
	if value_12 == nil and M.is_not_null(fields.ChecksumType) then return nil end
	local value_13 = M.text_from_json(fields.ChecksumXXHASH128)
	if value_13 == nil and M.is_not_null(fields.ChecksumXXHASH128) then return nil end
	local value_14 = M.text_from_json(fields.ChecksumXXHASH3)
	if value_14 == nil and M.is_not_null(fields.ChecksumXXHASH3) then return nil end
	local value_15 = M.text_from_json(fields.ChecksumXXHASH64)
	if value_15 == nil and M.is_not_null(fields.ChecksumXXHASH64) then return nil end
	local value_16 = M.text_from_json(fields.ContentDisposition)
	if value_16 == nil and M.is_not_null(fields.ContentDisposition) then return nil end
	local value_17 = M.text_from_json(fields.ContentEncoding)
	if value_17 == nil and M.is_not_null(fields.ContentEncoding) then return nil end
	local value_18 = M.text_from_json(fields.ContentLanguage)
	if value_18 == nil and M.is_not_null(fields.ContentLanguage) then return nil end
	local value_19 = M.number_from_json(fields.ContentLength)
	if value_19 == nil and M.is_not_null(fields.ContentLength) then return nil end
	local value_20 = M.text_from_json(fields.ContentRange)
	if value_20 == nil and M.is_not_null(fields.ContentRange) then return nil end
	local value_21 = M.text_from_json(fields.ContentType)
	if value_21 == nil and M.is_not_null(fields.ContentType) then return nil end
	local value_22 = M.boolean_from_json(fields.DeleteMarker)
	if value_22 == nil and M.is_not_null(fields.DeleteMarker) then return nil end
	local value_23 = M.text_from_json(fields.ETag)
	if value_23 == nil and M.is_not_null(fields.ETag) then return nil end
	local value_24 = M.text_from_json(fields.Expiration)
	if value_24 == nil and M.is_not_null(fields.Expiration) then return nil end
	local value_25 = M.text_from_json(fields.Expires)
	if value_25 == nil and M.is_not_null(fields.Expires) then return nil end
	local value_26 = M.text_from_json(fields.LastModified)
	if value_26 == nil and M.is_not_null(fields.LastModified) then return nil end
	local value_27 = M.Map_of_text_from_json(fields.Metadata)
	if value_27 == nil and M.is_not_null(fields.Metadata) then return nil end
	local value_28 = M.number_from_json(fields.MissingMeta)
	if value_28 == nil and M.is_not_null(fields.MissingMeta) then return nil end
	local value_29 = M.text_from_json(fields.ObjectLockEventHold)
	if value_29 == nil and M.is_not_null(fields.ObjectLockEventHold) then return nil end
	local value_30 = M.number_from_json(fields.ObjectLockEventHoldDurationDays)
	if value_30 == nil and M.is_not_null(fields.ObjectLockEventHoldDurationDays) then return nil end
	local value_31 = M.number_from_json(fields.ObjectLockEventHoldDurationYears)
	if value_31 == nil and M.is_not_null(fields.ObjectLockEventHoldDurationYears) then return nil end
	local value_32 = M.text_from_json(fields.ObjectLockLegalHoldStatus)
	if value_32 == nil and M.is_not_null(fields.ObjectLockLegalHoldStatus) then return nil end
	local value_33 = M.text_from_json(fields.ObjectLockMode)
	if value_33 == nil and M.is_not_null(fields.ObjectLockMode) then return nil end
	local value_34 = M.text_from_json(fields.ObjectLockRetainUntilDate)
	if value_34 == nil and M.is_not_null(fields.ObjectLockRetainUntilDate) then return nil end
	local value_35 = M.number_from_json(fields.PartsCount)
	if value_35 == nil and M.is_not_null(fields.PartsCount) then return nil end
	local value_36 = M.text_from_json(fields.ReplicationStatus)
	if value_36 == nil and M.is_not_null(fields.ReplicationStatus) then return nil end
	local value_37 = M.text_from_json(fields.RequestCharged)
	if value_37 == nil and M.is_not_null(fields.RequestCharged) then return nil end
	local value_38 = M.text_from_json(fields.Restore)
	if value_38 == nil and M.is_not_null(fields.Restore) then return nil end
	local value_39 = M.text_from_json(fields.SSECustomerAlgorithm)
	if value_39 == nil and M.is_not_null(fields.SSECustomerAlgorithm) then return nil end
	local value_40 = M.text_from_json(fields.SSECustomerKeyMD5)
	if value_40 == nil and M.is_not_null(fields.SSECustomerKeyMD5) then return nil end
	local value_41 = M.text_from_json(fields.SSEKMSKeyId)
	if value_41 == nil and M.is_not_null(fields.SSEKMSKeyId) then return nil end
	local value_42 = M.text_from_json(fields.ServerSideEncryption)
	if value_42 == nil and M.is_not_null(fields.ServerSideEncryption) then return nil end
	local value_43 = M.text_from_json(fields.StorageClass)
	if value_43 == nil and M.is_not_null(fields.StorageClass) then return nil end
	local value_44 = M.number_from_json(fields.TagCount)
	if value_44 == nil and M.is_not_null(fields.TagCount) then return nil end
	local value_45 = M.text_from_json(fields.VersionId)
	if value_45 == nil and M.is_not_null(fields.VersionId) then return nil end
	local value_46 = M.text_from_json(fields.WebsiteRedirectLocation)
	if value_46 == nil and M.is_not_null(fields.WebsiteRedirectLocation) then return nil end
	return { AcceptRanges = value_1, ArchiveStatus = value_2, BucketKeyEnabled = value_3, CacheControl = value_4, ChecksumCRC32 = value_5, ChecksumCRC32C = value_6, ChecksumCRC64NVME = value_7, ChecksumMD5 = value_8, ChecksumSHA1 = value_9, ChecksumSHA256 = value_10, ChecksumSHA512 = value_11, ChecksumType = value_12, ChecksumXXHASH128 = value_13, ChecksumXXHASH3 = value_14, ChecksumXXHASH64 = value_15, ContentDisposition = value_16, ContentEncoding = value_17, ContentLanguage = value_18, ContentLength = value_19, ContentRange = value_20, ContentType = value_21, DeleteMarker = value_22, ETag = value_23, Expiration = value_24, Expires = value_25, LastModified = value_26, Metadata = value_27, MissingMeta = value_28, ObjectLockEventHold = value_29, ObjectLockEventHoldDurationDays = value_30, ObjectLockEventHoldDurationYears = value_31, ObjectLockLegalHoldStatus = value_32, ObjectLockMode = value_33, ObjectLockRetainUntilDate = value_34, PartsCount = value_35, ReplicationStatus = value_36, RequestCharged = value_37, Restore = value_38, SSECustomerAlgorithm = value_39, SSECustomerKeyMD5 = value_40, SSEKMSKeyId = value_41, ServerSideEncryption = value_42, StorageClass = value_43, TagCount = value_44, VersionId = value_45, WebsiteRedirectLocation = value_46 }
end

function M.json_from_List_of_text(value)
	--: is(value, List(String))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_text(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_text_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(String)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(String))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.text_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_CommonPrefix(value)
	--: is(value, CommonPrefix)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.Prefix
	if value_1 ~= nil then fields.Prefix = M.json_from_text(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.CommonPrefix_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(CommonPrefix))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.Prefix)
	if value_1 == nil and M.is_not_null(fields.Prefix) then return nil end
	return { Prefix = value_1 }
end

function M.json_from_List_of_CommonPrefix(value)
	--: is(value, List(CommonPrefix))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_CommonPrefix(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_CommonPrefix_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(CommonPrefix)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(CommonPrefix))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.CommonPrefix_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Owner(value)
	--: is(value, Owner)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.DisplayName
	if value_1 ~= nil then fields.DisplayName = M.json_from_text(value_1) end
	local value_2 = value.ID
	if value_2 ~= nil then fields.ID = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Owner_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Owner))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.DisplayName)
	if value_1 == nil and M.is_not_null(fields.DisplayName) then return nil end
	local value_2 = M.text_from_json(fields.ID)
	if value_2 == nil and M.is_not_null(fields.ID) then return nil end
	return { DisplayName = value_1, ID = value_2 }
end

function M.json_from_RestoreStatus(value)
	--: is(value, RestoreStatus)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.IsRestoreInProgress
	if value_1 ~= nil then fields.IsRestoreInProgress = M.json_from_boolean(value_1) end
	local value_2 = value.RestoreExpiryDate
	if value_2 ~= nil then fields.RestoreExpiryDate = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.RestoreStatus_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(RestoreStatus))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.IsRestoreInProgress)
	if value_1 == nil and M.is_not_null(fields.IsRestoreInProgress) then return nil end
	local value_2 = M.text_from_json(fields.RestoreExpiryDate)
	if value_2 == nil and M.is_not_null(fields.RestoreExpiryDate) then return nil end
	return { IsRestoreInProgress = value_1, RestoreExpiryDate = value_2 }
end

function M.json_from_Object(value)
	--: is(value, Object)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.ChecksumAlgorithm
	if value_1 ~= nil then fields.ChecksumAlgorithm = M.json_from_List_of_text(value_1) end
	local value_2 = value.ChecksumType
	if value_2 ~= nil then fields.ChecksumType = M.json_from_text(value_2) end
	local value_3 = value.ETag
	if value_3 ~= nil then fields.ETag = M.json_from_text(value_3) end
	local value_4 = value.Key
	if value_4 ~= nil then fields.Key = M.json_from_text(value_4) end
	local value_5 = value.LastModified
	if value_5 ~= nil then fields.LastModified = M.json_from_text(value_5) end
	local value_6 = value.Owner
	if value_6 ~= nil then fields.Owner = M.json_from_Owner(value_6) end
	local value_7 = value.RestoreStatus
	if value_7 ~= nil then fields.RestoreStatus = M.json_from_RestoreStatus(value_7) end
	local value_8 = value.Size
	if value_8 ~= nil then fields.Size = M.json_from_number(value_8) end
	local value_9 = value.StorageClass
	if value_9 ~= nil then fields.StorageClass = M.json_from_text(value_9) end
	return { discriminator = "object", fields = fields }
end
function M.Object_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Object))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_text_from_json(fields.ChecksumAlgorithm)
	if value_1 == nil and M.is_not_null(fields.ChecksumAlgorithm) then return nil end
	local value_2 = M.text_from_json(fields.ChecksumType)
	if value_2 == nil and M.is_not_null(fields.ChecksumType) then return nil end
	local value_3 = M.text_from_json(fields.ETag)
	if value_3 == nil and M.is_not_null(fields.ETag) then return nil end
	local value_4 = M.text_from_json(fields.Key)
	if value_4 == nil and M.is_not_null(fields.Key) then return nil end
	local value_5 = M.text_from_json(fields.LastModified)
	if value_5 == nil and M.is_not_null(fields.LastModified) then return nil end
	local value_6 = M.Owner_from_json(fields.Owner)
	if value_6 == nil and M.is_not_null(fields.Owner) then return nil end
	local value_7 = M.RestoreStatus_from_json(fields.RestoreStatus)
	if value_7 == nil and M.is_not_null(fields.RestoreStatus) then return nil end
	local value_8 = M.number_from_json(fields.Size)
	if value_8 == nil and M.is_not_null(fields.Size) then return nil end
	local value_9 = M.text_from_json(fields.StorageClass)
	if value_9 == nil and M.is_not_null(fields.StorageClass) then return nil end
	return { ChecksumAlgorithm = value_1, ChecksumType = value_2, ETag = value_3, Key = value_4, LastModified = value_5, Owner = value_6, RestoreStatus = value_7, Size = value_8, StorageClass = value_9 }
end

function M.json_from_List_of_Object(value)
	--: is(value, List(Object))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Object(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Object_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Object)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Object))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Object_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_ListObjectsV2_result(value)
	--: is(value, ListObjectsV2_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.CommonPrefixes
	if value_1 ~= nil then fields.CommonPrefixes = M.json_from_List_of_CommonPrefix(value_1) end
	local value_2 = value.Contents
	if value_2 ~= nil then fields.Contents = M.json_from_List_of_Object(value_2) end
	local value_3 = value.ContinuationToken
	if value_3 ~= nil then fields.ContinuationToken = M.json_from_text(value_3) end
	local value_4 = value.Delimiter
	if value_4 ~= nil then fields.Delimiter = M.json_from_text(value_4) end
	local value_5 = value.EncodingType
	if value_5 ~= nil then fields.EncodingType = M.json_from_text(value_5) end
	local value_6 = value.IsTruncated
	if value_6 ~= nil then fields.IsTruncated = M.json_from_boolean(value_6) end
	local value_7 = value.KeyCount
	if value_7 ~= nil then fields.KeyCount = M.json_from_number(value_7) end
	local value_8 = value.MaxKeys
	if value_8 ~= nil then fields.MaxKeys = M.json_from_number(value_8) end
	local value_9 = value.Name
	if value_9 ~= nil then fields.Name = M.json_from_text(value_9) end
	local value_10 = value.NextContinuationToken
	if value_10 ~= nil then fields.NextContinuationToken = M.json_from_text(value_10) end
	local value_11 = value.Prefix
	if value_11 ~= nil then fields.Prefix = M.json_from_text(value_11) end
	local value_12 = value.RequestCharged
	if value_12 ~= nil then fields.RequestCharged = M.json_from_text(value_12) end
	local value_13 = value.StartAfter
	if value_13 ~= nil then fields.StartAfter = M.json_from_text(value_13) end
	return { discriminator = "object", fields = fields }
end
function M.ListObjectsV2_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(ListObjectsV2_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_CommonPrefix_from_json(fields.CommonPrefixes)
	if value_1 == nil and M.is_not_null(fields.CommonPrefixes) then return nil end
	local value_2 = M.List_of_Object_from_json(fields.Contents)
	if value_2 == nil and M.is_not_null(fields.Contents) then return nil end
	local value_3 = M.text_from_json(fields.ContinuationToken)
	if value_3 == nil and M.is_not_null(fields.ContinuationToken) then return nil end
	local value_4 = M.text_from_json(fields.Delimiter)
	if value_4 == nil and M.is_not_null(fields.Delimiter) then return nil end
	local value_5 = M.text_from_json(fields.EncodingType)
	if value_5 == nil and M.is_not_null(fields.EncodingType) then return nil end
	local value_6 = M.boolean_from_json(fields.IsTruncated)
	if value_6 == nil and M.is_not_null(fields.IsTruncated) then return nil end
	local value_7 = M.number_from_json(fields.KeyCount)
	if value_7 == nil and M.is_not_null(fields.KeyCount) then return nil end
	local value_8 = M.number_from_json(fields.MaxKeys)
	if value_8 == nil and M.is_not_null(fields.MaxKeys) then return nil end
	local value_9 = M.text_from_json(fields.Name)
	if value_9 == nil and M.is_not_null(fields.Name) then return nil end
	local value_10 = M.text_from_json(fields.NextContinuationToken)
	if value_10 == nil and M.is_not_null(fields.NextContinuationToken) then return nil end
	local value_11 = M.text_from_json(fields.Prefix)
	if value_11 == nil and M.is_not_null(fields.Prefix) then return nil end
	local value_12 = M.text_from_json(fields.RequestCharged)
	if value_12 == nil and M.is_not_null(fields.RequestCharged) then return nil end
	local value_13 = M.text_from_json(fields.StartAfter)
	if value_13 == nil and M.is_not_null(fields.StartAfter) then return nil end
	return { CommonPrefixes = value_1, Contents = value_2, ContinuationToken = value_3, Delimiter = value_4, EncodingType = value_5, IsTruncated = value_6, KeyCount = value_7, MaxKeys = value_8, Name = value_9, NextContinuationToken = value_10, Prefix = value_11, RequestCharged = value_12, StartAfter = value_13 }
end

function M.json_from_PutObject_result(value)
	--: is(value, PutObject_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.BucketKeyEnabled
	if value_1 ~= nil then fields.BucketKeyEnabled = M.json_from_boolean(value_1) end
	local value_2 = value.ChecksumCRC32
	if value_2 ~= nil then fields.ChecksumCRC32 = M.json_from_text(value_2) end
	local value_3 = value.ChecksumCRC32C
	if value_3 ~= nil then fields.ChecksumCRC32C = M.json_from_text(value_3) end
	local value_4 = value.ChecksumCRC64NVME
	if value_4 ~= nil then fields.ChecksumCRC64NVME = M.json_from_text(value_4) end
	local value_5 = value.ChecksumMD5
	if value_5 ~= nil then fields.ChecksumMD5 = M.json_from_text(value_5) end
	local value_6 = value.ChecksumSHA1
	if value_6 ~= nil then fields.ChecksumSHA1 = M.json_from_text(value_6) end
	local value_7 = value.ChecksumSHA256
	if value_7 ~= nil then fields.ChecksumSHA256 = M.json_from_text(value_7) end
	local value_8 = value.ChecksumSHA512
	if value_8 ~= nil then fields.ChecksumSHA512 = M.json_from_text(value_8) end
	local value_9 = value.ChecksumType
	if value_9 ~= nil then fields.ChecksumType = M.json_from_text(value_9) end
	local value_10 = value.ChecksumXXHASH128
	if value_10 ~= nil then fields.ChecksumXXHASH128 = M.json_from_text(value_10) end
	local value_11 = value.ChecksumXXHASH3
	if value_11 ~= nil then fields.ChecksumXXHASH3 = M.json_from_text(value_11) end
	local value_12 = value.ChecksumXXHASH64
	if value_12 ~= nil then fields.ChecksumXXHASH64 = M.json_from_text(value_12) end
	local value_13 = value.ETag
	if value_13 ~= nil then fields.ETag = M.json_from_text(value_13) end
	local value_14 = value.Expiration
	if value_14 ~= nil then fields.Expiration = M.json_from_text(value_14) end
	local value_15 = value.RequestCharged
	if value_15 ~= nil then fields.RequestCharged = M.json_from_text(value_15) end
	local value_16 = value.SSECustomerAlgorithm
	if value_16 ~= nil then fields.SSECustomerAlgorithm = M.json_from_text(value_16) end
	local value_17 = value.SSECustomerKeyMD5
	if value_17 ~= nil then fields.SSECustomerKeyMD5 = M.json_from_text(value_17) end
	local value_18 = value.SSEKMSEncryptionContext
	if value_18 ~= nil then fields.SSEKMSEncryptionContext = M.json_from_text(value_18) end
	local value_19 = value.SSEKMSKeyId
	if value_19 ~= nil then fields.SSEKMSKeyId = M.json_from_text(value_19) end
	local value_20 = value.ServerSideEncryption
	if value_20 ~= nil then fields.ServerSideEncryption = M.json_from_text(value_20) end
	local value_21 = value.Size
	if value_21 ~= nil then fields.Size = M.json_from_number(value_21) end
	local value_22 = value.VersionId
	if value_22 ~= nil then fields.VersionId = M.json_from_text(value_22) end
	return { discriminator = "object", fields = fields }
end
function M.PutObject_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(PutObject_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.BucketKeyEnabled)
	if value_1 == nil and M.is_not_null(fields.BucketKeyEnabled) then return nil end
	local value_2 = M.text_from_json(fields.ChecksumCRC32)
	if value_2 == nil and M.is_not_null(fields.ChecksumCRC32) then return nil end
	local value_3 = M.text_from_json(fields.ChecksumCRC32C)
	if value_3 == nil and M.is_not_null(fields.ChecksumCRC32C) then return nil end
	local value_4 = M.text_from_json(fields.ChecksumCRC64NVME)
	if value_4 == nil and M.is_not_null(fields.ChecksumCRC64NVME) then return nil end
	local value_5 = M.text_from_json(fields.ChecksumMD5)
	if value_5 == nil and M.is_not_null(fields.ChecksumMD5) then return nil end
	local value_6 = M.text_from_json(fields.ChecksumSHA1)
	if value_6 == nil and M.is_not_null(fields.ChecksumSHA1) then return nil end
	local value_7 = M.text_from_json(fields.ChecksumSHA256)
	if value_7 == nil and M.is_not_null(fields.ChecksumSHA256) then return nil end
	local value_8 = M.text_from_json(fields.ChecksumSHA512)
	if value_8 == nil and M.is_not_null(fields.ChecksumSHA512) then return nil end
	local value_9 = M.text_from_json(fields.ChecksumType)
	if value_9 == nil and M.is_not_null(fields.ChecksumType) then return nil end
	local value_10 = M.text_from_json(fields.ChecksumXXHASH128)
	if value_10 == nil and M.is_not_null(fields.ChecksumXXHASH128) then return nil end
	local value_11 = M.text_from_json(fields.ChecksumXXHASH3)
	if value_11 == nil and M.is_not_null(fields.ChecksumXXHASH3) then return nil end
	local value_12 = M.text_from_json(fields.ChecksumXXHASH64)
	if value_12 == nil and M.is_not_null(fields.ChecksumXXHASH64) then return nil end
	local value_13 = M.text_from_json(fields.ETag)
	if value_13 == nil and M.is_not_null(fields.ETag) then return nil end
	local value_14 = M.text_from_json(fields.Expiration)
	if value_14 == nil and M.is_not_null(fields.Expiration) then return nil end
	local value_15 = M.text_from_json(fields.RequestCharged)
	if value_15 == nil and M.is_not_null(fields.RequestCharged) then return nil end
	local value_16 = M.text_from_json(fields.SSECustomerAlgorithm)
	if value_16 == nil and M.is_not_null(fields.SSECustomerAlgorithm) then return nil end
	local value_17 = M.text_from_json(fields.SSECustomerKeyMD5)
	if value_17 == nil and M.is_not_null(fields.SSECustomerKeyMD5) then return nil end
	local value_18 = M.text_from_json(fields.SSEKMSEncryptionContext)
	if value_18 == nil and M.is_not_null(fields.SSEKMSEncryptionContext) then return nil end
	local value_19 = M.text_from_json(fields.SSEKMSKeyId)
	if value_19 == nil and M.is_not_null(fields.SSEKMSKeyId) then return nil end
	local value_20 = M.text_from_json(fields.ServerSideEncryption)
	if value_20 == nil and M.is_not_null(fields.ServerSideEncryption) then return nil end
	local value_21 = M.number_from_json(fields.Size)
	if value_21 == nil and M.is_not_null(fields.Size) then return nil end
	local value_22 = M.text_from_json(fields.VersionId)
	if value_22 == nil and M.is_not_null(fields.VersionId) then return nil end
	return { BucketKeyEnabled = value_1, ChecksumCRC32 = value_2, ChecksumCRC32C = value_3, ChecksumCRC64NVME = value_4, ChecksumMD5 = value_5, ChecksumSHA1 = value_6, ChecksumSHA256 = value_7, ChecksumSHA512 = value_8, ChecksumType = value_9, ChecksumXXHASH128 = value_10, ChecksumXXHASH3 = value_11, ChecksumXXHASH64 = value_12, ETag = value_13, Expiration = value_14, RequestCharged = value_15, SSECustomerAlgorithm = value_16, SSECustomerKeyMD5 = value_17, SSEKMSEncryptionContext = value_18, SSEKMSKeyId = value_19, ServerSideEncryption = value_20, Size = value_21, VersionId = value_22 }
end

function M.json_from_Tagging(value)
	--: is(value, Tagging)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.TagSet = M.json_from_List_of_Tag(value.TagSet)
	return { discriminator = "object", fields = fields }
end
function M.Tagging_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Tagging))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Tag_from_json(fields.TagSet)
	if value_1 == nil then return nil end
	return { TagSet = value_1 }
end

function M.json_from_PutObjectTagging_result(value)
	--: is(value, PutObjectTagging_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.VersionId
	if value_1 ~= nil then fields.VersionId = M.json_from_text(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.PutObjectTagging_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(PutObjectTagging_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.VersionId)
	if value_1 == nil and M.is_not_null(fields.VersionId) then return nil end
	return { VersionId = value_1 }
end

function M.json_from_UploadPart_result(value)
	--: is(value, UploadPart_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.BucketKeyEnabled
	if value_1 ~= nil then fields.BucketKeyEnabled = M.json_from_boolean(value_1) end
	local value_2 = value.ChecksumCRC32
	if value_2 ~= nil then fields.ChecksumCRC32 = M.json_from_text(value_2) end
	local value_3 = value.ChecksumCRC32C
	if value_3 ~= nil then fields.ChecksumCRC32C = M.json_from_text(value_3) end
	local value_4 = value.ChecksumCRC64NVME
	if value_4 ~= nil then fields.ChecksumCRC64NVME = M.json_from_text(value_4) end
	local value_5 = value.ChecksumMD5
	if value_5 ~= nil then fields.ChecksumMD5 = M.json_from_text(value_5) end
	local value_6 = value.ChecksumSHA1
	if value_6 ~= nil then fields.ChecksumSHA1 = M.json_from_text(value_6) end
	local value_7 = value.ChecksumSHA256
	if value_7 ~= nil then fields.ChecksumSHA256 = M.json_from_text(value_7) end
	local value_8 = value.ChecksumSHA512
	if value_8 ~= nil then fields.ChecksumSHA512 = M.json_from_text(value_8) end
	local value_9 = value.ChecksumXXHASH128
	if value_9 ~= nil then fields.ChecksumXXHASH128 = M.json_from_text(value_9) end
	local value_10 = value.ChecksumXXHASH3
	if value_10 ~= nil then fields.ChecksumXXHASH3 = M.json_from_text(value_10) end
	local value_11 = value.ChecksumXXHASH64
	if value_11 ~= nil then fields.ChecksumXXHASH64 = M.json_from_text(value_11) end
	local value_12 = value.ETag
	if value_12 ~= nil then fields.ETag = M.json_from_text(value_12) end
	local value_13 = value.RequestCharged
	if value_13 ~= nil then fields.RequestCharged = M.json_from_text(value_13) end
	local value_14 = value.SSECustomerAlgorithm
	if value_14 ~= nil then fields.SSECustomerAlgorithm = M.json_from_text(value_14) end
	local value_15 = value.SSECustomerKeyMD5
	if value_15 ~= nil then fields.SSECustomerKeyMD5 = M.json_from_text(value_15) end
	local value_16 = value.SSEKMSKeyId
	if value_16 ~= nil then fields.SSEKMSKeyId = M.json_from_text(value_16) end
	local value_17 = value.ServerSideEncryption
	if value_17 ~= nil then fields.ServerSideEncryption = M.json_from_text(value_17) end
	local value_18 = value.VersionId
	if value_18 ~= nil then fields.VersionId = M.json_from_text(value_18) end
	return { discriminator = "object", fields = fields }
end
function M.UploadPart_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(UploadPart_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.BucketKeyEnabled)
	if value_1 == nil and M.is_not_null(fields.BucketKeyEnabled) then return nil end
	local value_2 = M.text_from_json(fields.ChecksumCRC32)
	if value_2 == nil and M.is_not_null(fields.ChecksumCRC32) then return nil end
	local value_3 = M.text_from_json(fields.ChecksumCRC32C)
	if value_3 == nil and M.is_not_null(fields.ChecksumCRC32C) then return nil end
	local value_4 = M.text_from_json(fields.ChecksumCRC64NVME)
	if value_4 == nil and M.is_not_null(fields.ChecksumCRC64NVME) then return nil end
	local value_5 = M.text_from_json(fields.ChecksumMD5)
	if value_5 == nil and M.is_not_null(fields.ChecksumMD5) then return nil end
	local value_6 = M.text_from_json(fields.ChecksumSHA1)
	if value_6 == nil and M.is_not_null(fields.ChecksumSHA1) then return nil end
	local value_7 = M.text_from_json(fields.ChecksumSHA256)
	if value_7 == nil and M.is_not_null(fields.ChecksumSHA256) then return nil end
	local value_8 = M.text_from_json(fields.ChecksumSHA512)
	if value_8 == nil and M.is_not_null(fields.ChecksumSHA512) then return nil end
	local value_9 = M.text_from_json(fields.ChecksumXXHASH128)
	if value_9 == nil and M.is_not_null(fields.ChecksumXXHASH128) then return nil end
	local value_10 = M.text_from_json(fields.ChecksumXXHASH3)
	if value_10 == nil and M.is_not_null(fields.ChecksumXXHASH3) then return nil end
	local value_11 = M.text_from_json(fields.ChecksumXXHASH64)
	if value_11 == nil and M.is_not_null(fields.ChecksumXXHASH64) then return nil end
	local value_12 = M.text_from_json(fields.ETag)
	if value_12 == nil and M.is_not_null(fields.ETag) then return nil end
	local value_13 = M.text_from_json(fields.RequestCharged)
	if value_13 == nil and M.is_not_null(fields.RequestCharged) then return nil end
	local value_14 = M.text_from_json(fields.SSECustomerAlgorithm)
	if value_14 == nil and M.is_not_null(fields.SSECustomerAlgorithm) then return nil end
	local value_15 = M.text_from_json(fields.SSECustomerKeyMD5)
	if value_15 == nil and M.is_not_null(fields.SSECustomerKeyMD5) then return nil end
	local value_16 = M.text_from_json(fields.SSEKMSKeyId)
	if value_16 == nil and M.is_not_null(fields.SSEKMSKeyId) then return nil end
	local value_17 = M.text_from_json(fields.ServerSideEncryption)
	if value_17 == nil and M.is_not_null(fields.ServerSideEncryption) then return nil end
	local value_18 = M.text_from_json(fields.VersionId)
	if value_18 == nil and M.is_not_null(fields.VersionId) then return nil end
	return { BucketKeyEnabled = value_1, ChecksumCRC32 = value_2, ChecksumCRC32C = value_3, ChecksumCRC64NVME = value_4, ChecksumMD5 = value_5, ChecksumSHA1 = value_6, ChecksumSHA256 = value_7, ChecksumSHA512 = value_8, ChecksumXXHASH128 = value_9, ChecksumXXHASH3 = value_10, ChecksumXXHASH64 = value_11, ETag = value_12, RequestCharged = value_13, SSECustomerAlgorithm = value_14, SSECustomerKeyMD5 = value_15, SSEKMSKeyId = value_16, ServerSideEncryption = value_17, VersionId = value_18 }
end

function M.AbortMultipartUpload(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, AbortMultipartUpload_arguments)
	--: is(callback, Function({ Optional(AbortMultipartUpload_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.Bucket = M.json_from_text(arguments.Bucket)
	local value_2 = arguments.ExpectedBucketOwner
	if value_2 ~= nil then argument_fields.ExpectedBucketOwner = M.json_from_text(value_2) end
	local value_3 = arguments.IfMatchInitiatedTime
	if value_3 ~= nil then argument_fields.IfMatchInitiatedTime = M.json_from_text(value_3) end
	argument_fields.Key = M.json_from_text(arguments.Key)
	local value_5 = arguments.RequestPayer
	if value_5 ~= nil then argument_fields.RequestPayer = M.json_from_text(value_5) end
	argument_fields.UploadId = M.json_from_text(arguments.UploadId)
	return connection.call("AbortMultipartUpload", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.AbortMultipartUpload_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.CompleteMultipartUpload(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, CompleteMultipartUpload_arguments)
	--: is(callback, Function({ Optional(CompleteMultipartUpload_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.Bucket = M.json_from_text(arguments.Bucket)
	local value_2 = arguments.ChecksumCRC32
	if value_2 ~= nil then argument_fields.ChecksumCRC32 = M.json_from_text(value_2) end
	local value_3 = arguments.ChecksumCRC32C
	if value_3 ~= nil then argument_fields.ChecksumCRC32C = M.json_from_text(value_3) end
	local value_4 = arguments.ChecksumCRC64NVME
	if value_4 ~= nil then argument_fields.ChecksumCRC64NVME = M.json_from_text(value_4) end
	local value_5 = arguments.ChecksumMD5
	if value_5 ~= nil then argument_fields.ChecksumMD5 = M.json_from_text(value_5) end
	local value_6 = arguments.ChecksumSHA1
	if value_6 ~= nil then argument_fields.ChecksumSHA1 = M.json_from_text(value_6) end
	local value_7 = arguments.ChecksumSHA256
	if value_7 ~= nil then argument_fields.ChecksumSHA256 = M.json_from_text(value_7) end
	local value_8 = arguments.ChecksumSHA512
	if value_8 ~= nil then argument_fields.ChecksumSHA512 = M.json_from_text(value_8) end
	local value_9 = arguments.ChecksumType
	if value_9 ~= nil then argument_fields.ChecksumType = M.json_from_text(value_9) end
	local value_10 = arguments.ChecksumXXHASH128
	if value_10 ~= nil then argument_fields.ChecksumXXHASH128 = M.json_from_text(value_10) end
	local value_11 = arguments.ChecksumXXHASH3
	if value_11 ~= nil then argument_fields.ChecksumXXHASH3 = M.json_from_text(value_11) end
	local value_12 = arguments.ChecksumXXHASH64
	if value_12 ~= nil then argument_fields.ChecksumXXHASH64 = M.json_from_text(value_12) end
	local value_13 = arguments.ExpectedBucketOwner
	if value_13 ~= nil then argument_fields.ExpectedBucketOwner = M.json_from_text(value_13) end
	local value_14 = arguments.IfMatch
	if value_14 ~= nil then argument_fields.IfMatch = M.json_from_text(value_14) end
	local value_15 = arguments.IfNoneMatch
	if value_15 ~= nil then argument_fields.IfNoneMatch = M.json_from_text(value_15) end
	argument_fields.Key = M.json_from_text(arguments.Key)
	local value_17 = arguments.MpuObjectSize
	if value_17 ~= nil then argument_fields.MpuObjectSize = M.json_from_number(value_17) end
	local value_18 = arguments.MultipartUpload
	if value_18 ~= nil then argument_fields.MultipartUpload = M.json_from_CompletedMultipartUpload(value_18) end
	local value_19 = arguments.RequestPayer
	if value_19 ~= nil then argument_fields.RequestPayer = M.json_from_text(value_19) end
	local value_20 = arguments.SSECustomerAlgorithm
	if value_20 ~= nil then argument_fields.SSECustomerAlgorithm = M.json_from_text(value_20) end
	local value_21 = arguments.SSECustomerKey
	if value_21 ~= nil then argument_fields.SSECustomerKey = M.json_from_text(value_21) end
	local value_22 = arguments.SSECustomerKeyMD5
	if value_22 ~= nil then argument_fields.SSECustomerKeyMD5 = M.json_from_text(value_22) end
	argument_fields.UploadId = M.json_from_text(arguments.UploadId)
	return connection.call("CompleteMultipartUpload", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.CompleteMultipartUpload_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.CreateMultipartUpload(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, CreateMultipartUpload_arguments)
	--: is(callback, Function({ Optional(CreateMultipartUpload_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.ACL
	if value_1 ~= nil then argument_fields.ACL = M.json_from_text(value_1) end
	argument_fields.Bucket = M.json_from_text(arguments.Bucket)
	local value_3 = arguments.BucketKeyEnabled
	if value_3 ~= nil then argument_fields.BucketKeyEnabled = M.json_from_boolean(value_3) end
	local value_4 = arguments.CacheControl
	if value_4 ~= nil then argument_fields.CacheControl = M.json_from_text(value_4) end
	local value_5 = arguments.ChecksumAlgorithm
	if value_5 ~= nil then argument_fields.ChecksumAlgorithm = M.json_from_text(value_5) end
	local value_6 = arguments.ChecksumType
	if value_6 ~= nil then argument_fields.ChecksumType = M.json_from_text(value_6) end
	local value_7 = arguments.ContentDisposition
	if value_7 ~= nil then argument_fields.ContentDisposition = M.json_from_text(value_7) end
	local value_8 = arguments.ContentEncoding
	if value_8 ~= nil then argument_fields.ContentEncoding = M.json_from_text(value_8) end
	local value_9 = arguments.ContentLanguage
	if value_9 ~= nil then argument_fields.ContentLanguage = M.json_from_text(value_9) end
	local value_10 = arguments.ContentType
	if value_10 ~= nil then argument_fields.ContentType = M.json_from_text(value_10) end
	local value_11 = arguments.ExpectedBucketOwner
	if value_11 ~= nil then argument_fields.ExpectedBucketOwner = M.json_from_text(value_11) end
	local value_12 = arguments.Expires
	if value_12 ~= nil then argument_fields.Expires = M.json_from_text(value_12) end
	local value_13 = arguments.GrantFullControl
	if value_13 ~= nil then argument_fields.GrantFullControl = M.json_from_text(value_13) end
	local value_14 = arguments.GrantRead
	if value_14 ~= nil then argument_fields.GrantRead = M.json_from_text(value_14) end
	local value_15 = arguments.GrantReadACP
	if value_15 ~= nil then argument_fields.GrantReadACP = M.json_from_text(value_15) end
	local value_16 = arguments.GrantWriteACP
	if value_16 ~= nil then argument_fields.GrantWriteACP = M.json_from_text(value_16) end
	argument_fields.Key = M.json_from_text(arguments.Key)
	local value_18 = arguments.Metadata
	if value_18 ~= nil then argument_fields.Metadata = M.json_from_Map_of_text(value_18) end
	local value_19 = arguments.ObjectLockEventHold
	if value_19 ~= nil then argument_fields.ObjectLockEventHold = M.json_from_text(value_19) end
	local value_20 = arguments.ObjectLockEventHoldDurationDays
	if value_20 ~= nil then argument_fields.ObjectLockEventHoldDurationDays = M.json_from_number(value_20) end
	local value_21 = arguments.ObjectLockEventHoldDurationYears
	if value_21 ~= nil then argument_fields.ObjectLockEventHoldDurationYears = M.json_from_number(value_21) end
	local value_22 = arguments.ObjectLockLegalHoldStatus
	if value_22 ~= nil then argument_fields.ObjectLockLegalHoldStatus = M.json_from_text(value_22) end
	local value_23 = arguments.ObjectLockMode
	if value_23 ~= nil then argument_fields.ObjectLockMode = M.json_from_text(value_23) end
	local value_24 = arguments.ObjectLockRetainUntilDate
	if value_24 ~= nil then argument_fields.ObjectLockRetainUntilDate = M.json_from_text(value_24) end
	local value_25 = arguments.RequestPayer
	if value_25 ~= nil then argument_fields.RequestPayer = M.json_from_text(value_25) end
	local value_26 = arguments.SSECustomerAlgorithm
	if value_26 ~= nil then argument_fields.SSECustomerAlgorithm = M.json_from_text(value_26) end
	local value_27 = arguments.SSECustomerKey
	if value_27 ~= nil then argument_fields.SSECustomerKey = M.json_from_text(value_27) end
	local value_28 = arguments.SSECustomerKeyMD5
	if value_28 ~= nil then argument_fields.SSECustomerKeyMD5 = M.json_from_text(value_28) end
	local value_29 = arguments.SSEKMSEncryptionContext
	if value_29 ~= nil then argument_fields.SSEKMSEncryptionContext = M.json_from_text(value_29) end
	local value_30 = arguments.SSEKMSKeyId
	if value_30 ~= nil then argument_fields.SSEKMSKeyId = M.json_from_text(value_30) end
	local value_31 = arguments.ServerSideEncryption
	if value_31 ~= nil then argument_fields.ServerSideEncryption = M.json_from_text(value_31) end
	local value_32 = arguments.StorageClass
	if value_32 ~= nil then argument_fields.StorageClass = M.json_from_text(value_32) end
	local value_33 = arguments.Tagging
	if value_33 ~= nil then argument_fields.Tagging = M.json_from_text(value_33) end
	local value_34 = arguments.WebsiteRedirectLocation
	if value_34 ~= nil then argument_fields.WebsiteRedirectLocation = M.json_from_text(value_34) end
	return connection.call("CreateMultipartUpload", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.CreateMultipartUpload_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.DeleteObject(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, DeleteObject_arguments)
	--: is(callback, Function({ Optional(DeleteObject_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.Bucket = M.json_from_text(arguments.Bucket)
	local value_2 = arguments.BypassGovernanceRetention
	if value_2 ~= nil then argument_fields.BypassGovernanceRetention = M.json_from_boolean(value_2) end
	local value_3 = arguments.ExpectedBucketOwner
	if value_3 ~= nil then argument_fields.ExpectedBucketOwner = M.json_from_text(value_3) end
	local value_4 = arguments.IfMatch
	if value_4 ~= nil then argument_fields.IfMatch = M.json_from_text(value_4) end
	local value_5 = arguments.IfMatchLastModifiedTime
	if value_5 ~= nil then argument_fields.IfMatchLastModifiedTime = M.json_from_text(value_5) end
	local value_6 = arguments.IfMatchSize
	if value_6 ~= nil then argument_fields.IfMatchSize = M.json_from_number(value_6) end
	argument_fields.Key = M.json_from_text(arguments.Key)
	local value_8 = arguments.MFA
	if value_8 ~= nil then argument_fields.MFA = M.json_from_text(value_8) end
	local value_9 = arguments.RequestPayer
	if value_9 ~= nil then argument_fields.RequestPayer = M.json_from_text(value_9) end
	local value_10 = arguments.VersionId
	if value_10 ~= nil then argument_fields.VersionId = M.json_from_text(value_10) end
	return connection.call("DeleteObject", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.DeleteObject_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.GetObject(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, GetObject_arguments)
	--: is(callback, Function({ Optional(GetObject_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.Bucket = M.json_from_text(arguments.Bucket)
	local value_2 = arguments.ChecksumMode
	if value_2 ~= nil then argument_fields.ChecksumMode = M.json_from_text(value_2) end
	local value_3 = arguments.ExpectedBucketOwner
	if value_3 ~= nil then argument_fields.ExpectedBucketOwner = M.json_from_text(value_3) end
	local value_4 = arguments.IfMatch
	if value_4 ~= nil then argument_fields.IfMatch = M.json_from_text(value_4) end
	local value_5 = arguments.IfModifiedSince
	if value_5 ~= nil then argument_fields.IfModifiedSince = M.json_from_text(value_5) end
	local value_6 = arguments.IfNoneMatch
	if value_6 ~= nil then argument_fields.IfNoneMatch = M.json_from_text(value_6) end
	local value_7 = arguments.IfUnmodifiedSince
	if value_7 ~= nil then argument_fields.IfUnmodifiedSince = M.json_from_text(value_7) end
	argument_fields.Key = M.json_from_text(arguments.Key)
	local value_9 = arguments.PartNumber
	if value_9 ~= nil then argument_fields.PartNumber = M.json_from_number(value_9) end
	local value_10 = arguments.Range
	if value_10 ~= nil then argument_fields.Range = M.json_from_text(value_10) end
	local value_11 = arguments.RequestPayer
	if value_11 ~= nil then argument_fields.RequestPayer = M.json_from_text(value_11) end
	local value_12 = arguments.ResponseCacheControl
	if value_12 ~= nil then argument_fields.ResponseCacheControl = M.json_from_text(value_12) end
	local value_13 = arguments.ResponseContentDisposition
	if value_13 ~= nil then argument_fields.ResponseContentDisposition = M.json_from_text(value_13) end
	local value_14 = arguments.ResponseContentEncoding
	if value_14 ~= nil then argument_fields.ResponseContentEncoding = M.json_from_text(value_14) end
	local value_15 = arguments.ResponseContentLanguage
	if value_15 ~= nil then argument_fields.ResponseContentLanguage = M.json_from_text(value_15) end
	local value_16 = arguments.ResponseContentType
	if value_16 ~= nil then argument_fields.ResponseContentType = M.json_from_text(value_16) end
	local value_17 = arguments.ResponseExpires
	if value_17 ~= nil then argument_fields.ResponseExpires = M.json_from_text(value_17) end
	local value_18 = arguments.SSECustomerAlgorithm
	if value_18 ~= nil then argument_fields.SSECustomerAlgorithm = M.json_from_text(value_18) end
	local value_19 = arguments.SSECustomerKey
	if value_19 ~= nil then argument_fields.SSECustomerKey = M.json_from_text(value_19) end
	local value_20 = arguments.SSECustomerKeyMD5
	if value_20 ~= nil then argument_fields.SSECustomerKeyMD5 = M.json_from_text(value_20) end
	local value_21 = arguments.VersionId
	if value_21 ~= nil then argument_fields.VersionId = M.json_from_text(value_21) end
	return connection.call("GetObject", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.GetObject_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.GetObjectTagging(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, GetObjectTagging_arguments)
	--: is(callback, Function({ Optional(GetObjectTagging_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.Bucket = M.json_from_text(arguments.Bucket)
	local value_2 = arguments.ExpectedBucketOwner
	if value_2 ~= nil then argument_fields.ExpectedBucketOwner = M.json_from_text(value_2) end
	argument_fields.Key = M.json_from_text(arguments.Key)
	local value_4 = arguments.RequestPayer
	if value_4 ~= nil then argument_fields.RequestPayer = M.json_from_text(value_4) end
	local value_5 = arguments.VersionId
	if value_5 ~= nil then argument_fields.VersionId = M.json_from_text(value_5) end
	return connection.call("GetObjectTagging", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.GetObjectTagging_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.HeadObject(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, HeadObject_arguments)
	--: is(callback, Function({ Optional(HeadObject_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.Bucket = M.json_from_text(arguments.Bucket)
	local value_2 = arguments.ChecksumMode
	if value_2 ~= nil then argument_fields.ChecksumMode = M.json_from_text(value_2) end
	local value_3 = arguments.ExpectedBucketOwner
	if value_3 ~= nil then argument_fields.ExpectedBucketOwner = M.json_from_text(value_3) end
	local value_4 = arguments.IfMatch
	if value_4 ~= nil then argument_fields.IfMatch = M.json_from_text(value_4) end
	local value_5 = arguments.IfModifiedSince
	if value_5 ~= nil then argument_fields.IfModifiedSince = M.json_from_text(value_5) end
	local value_6 = arguments.IfNoneMatch
	if value_6 ~= nil then argument_fields.IfNoneMatch = M.json_from_text(value_6) end
	local value_7 = arguments.IfUnmodifiedSince
	if value_7 ~= nil then argument_fields.IfUnmodifiedSince = M.json_from_text(value_7) end
	argument_fields.Key = M.json_from_text(arguments.Key)
	local value_9 = arguments.PartNumber
	if value_9 ~= nil then argument_fields.PartNumber = M.json_from_number(value_9) end
	local value_10 = arguments.Range
	if value_10 ~= nil then argument_fields.Range = M.json_from_text(value_10) end
	local value_11 = arguments.RequestPayer
	if value_11 ~= nil then argument_fields.RequestPayer = M.json_from_text(value_11) end
	local value_12 = arguments.ResponseCacheControl
	if value_12 ~= nil then argument_fields.ResponseCacheControl = M.json_from_text(value_12) end
	local value_13 = arguments.ResponseContentDisposition
	if value_13 ~= nil then argument_fields.ResponseContentDisposition = M.json_from_text(value_13) end
	local value_14 = arguments.ResponseContentEncoding
	if value_14 ~= nil then argument_fields.ResponseContentEncoding = M.json_from_text(value_14) end
	local value_15 = arguments.ResponseContentLanguage
	if value_15 ~= nil then argument_fields.ResponseContentLanguage = M.json_from_text(value_15) end
	local value_16 = arguments.ResponseContentType
	if value_16 ~= nil then argument_fields.ResponseContentType = M.json_from_text(value_16) end
	local value_17 = arguments.ResponseExpires
	if value_17 ~= nil then argument_fields.ResponseExpires = M.json_from_text(value_17) end
	local value_18 = arguments.SSECustomerAlgorithm
	if value_18 ~= nil then argument_fields.SSECustomerAlgorithm = M.json_from_text(value_18) end
	local value_19 = arguments.SSECustomerKey
	if value_19 ~= nil then argument_fields.SSECustomerKey = M.json_from_text(value_19) end
	local value_20 = arguments.SSECustomerKeyMD5
	if value_20 ~= nil then argument_fields.SSECustomerKeyMD5 = M.json_from_text(value_20) end
	local value_21 = arguments.VersionId
	if value_21 ~= nil then argument_fields.VersionId = M.json_from_text(value_21) end
	return connection.call("HeadObject", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.HeadObject_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.ListObjectsV2(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, ListObjectsV2_arguments)
	--: is(callback, Function({ Optional(ListObjectsV2_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.Bucket = M.json_from_text(arguments.Bucket)
	local value_2 = arguments.ContinuationToken
	if value_2 ~= nil then argument_fields.ContinuationToken = M.json_from_text(value_2) end
	local value_3 = arguments.Delimiter
	if value_3 ~= nil then argument_fields.Delimiter = M.json_from_text(value_3) end
	local value_4 = arguments.EncodingType
	if value_4 ~= nil then argument_fields.EncodingType = M.json_from_text(value_4) end
	local value_5 = arguments.ExpectedBucketOwner
	if value_5 ~= nil then argument_fields.ExpectedBucketOwner = M.json_from_text(value_5) end
	local value_6 = arguments.FetchOwner
	if value_6 ~= nil then argument_fields.FetchOwner = M.json_from_boolean(value_6) end
	local value_7 = arguments.MaxKeys
	if value_7 ~= nil then argument_fields.MaxKeys = M.json_from_number(value_7) end
	local value_8 = arguments.OptionalObjectAttributes
	if value_8 ~= nil then argument_fields.OptionalObjectAttributes = M.json_from_List_of_text(value_8) end
	local value_9 = arguments.Prefix
	if value_9 ~= nil then argument_fields.Prefix = M.json_from_text(value_9) end
	local value_10 = arguments.RequestPayer
	if value_10 ~= nil then argument_fields.RequestPayer = M.json_from_text(value_10) end
	local value_11 = arguments.StartAfter
	if value_11 ~= nil then argument_fields.StartAfter = M.json_from_text(value_11) end
	return connection.call("ListObjectsV2", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.ListObjectsV2_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.PutObject(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, PutObject_arguments)
	--: is(callback, Function({ Optional(PutObject_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.ACL
	if value_1 ~= nil then argument_fields.ACL = M.json_from_text(value_1) end
	local value_2 = arguments.Body
	if value_2 ~= nil then argument_fields.Body = M.json_from_text(value_2) end
	argument_fields.Bucket = M.json_from_text(arguments.Bucket)
	local value_4 = arguments.BucketKeyEnabled
	if value_4 ~= nil then argument_fields.BucketKeyEnabled = M.json_from_boolean(value_4) end
	local value_5 = arguments.CacheControl
	if value_5 ~= nil then argument_fields.CacheControl = M.json_from_text(value_5) end
	local value_6 = arguments.ChecksumAlgorithm
	if value_6 ~= nil then argument_fields.ChecksumAlgorithm = M.json_from_text(value_6) end
	local value_7 = arguments.ChecksumCRC32
	if value_7 ~= nil then argument_fields.ChecksumCRC32 = M.json_from_text(value_7) end
	local value_8 = arguments.ChecksumCRC32C
	if value_8 ~= nil then argument_fields.ChecksumCRC32C = M.json_from_text(value_8) end
	local value_9 = arguments.ChecksumCRC64NVME
	if value_9 ~= nil then argument_fields.ChecksumCRC64NVME = M.json_from_text(value_9) end
	local value_10 = arguments.ChecksumMD5
	if value_10 ~= nil then argument_fields.ChecksumMD5 = M.json_from_text(value_10) end
	local value_11 = arguments.ChecksumSHA1
	if value_11 ~= nil then argument_fields.ChecksumSHA1 = M.json_from_text(value_11) end
	local value_12 = arguments.ChecksumSHA256
	if value_12 ~= nil then argument_fields.ChecksumSHA256 = M.json_from_text(value_12) end
	local value_13 = arguments.ChecksumSHA512
	if value_13 ~= nil then argument_fields.ChecksumSHA512 = M.json_from_text(value_13) end
	local value_14 = arguments.ChecksumXXHASH128
	if value_14 ~= nil then argument_fields.ChecksumXXHASH128 = M.json_from_text(value_14) end
	local value_15 = arguments.ChecksumXXHASH3
	if value_15 ~= nil then argument_fields.ChecksumXXHASH3 = M.json_from_text(value_15) end
	local value_16 = arguments.ChecksumXXHASH64
	if value_16 ~= nil then argument_fields.ChecksumXXHASH64 = M.json_from_text(value_16) end
	local value_17 = arguments.ContentDisposition
	if value_17 ~= nil then argument_fields.ContentDisposition = M.json_from_text(value_17) end
	local value_18 = arguments.ContentEncoding
	if value_18 ~= nil then argument_fields.ContentEncoding = M.json_from_text(value_18) end
	local value_19 = arguments.ContentLanguage
	if value_19 ~= nil then argument_fields.ContentLanguage = M.json_from_text(value_19) end
	local value_20 = arguments.ContentLength
	if value_20 ~= nil then argument_fields.ContentLength = M.json_from_number(value_20) end
	local value_21 = arguments.ContentMD5
	if value_21 ~= nil then argument_fields.ContentMD5 = M.json_from_text(value_21) end
	local value_22 = arguments.ContentType
	if value_22 ~= nil then argument_fields.ContentType = M.json_from_text(value_22) end
	local value_23 = arguments.ExpectedBucketOwner
	if value_23 ~= nil then argument_fields.ExpectedBucketOwner = M.json_from_text(value_23) end
	local value_24 = arguments.Expires
	if value_24 ~= nil then argument_fields.Expires = M.json_from_text(value_24) end
	local value_25 = arguments.GrantFullControl
	if value_25 ~= nil then argument_fields.GrantFullControl = M.json_from_text(value_25) end
	local value_26 = arguments.GrantRead
	if value_26 ~= nil then argument_fields.GrantRead = M.json_from_text(value_26) end
	local value_27 = arguments.GrantReadACP
	if value_27 ~= nil then argument_fields.GrantReadACP = M.json_from_text(value_27) end
	local value_28 = arguments.GrantWriteACP
	if value_28 ~= nil then argument_fields.GrantWriteACP = M.json_from_text(value_28) end
	local value_29 = arguments.IfMatch
	if value_29 ~= nil then argument_fields.IfMatch = M.json_from_text(value_29) end
	local value_30 = arguments.IfNoneMatch
	if value_30 ~= nil then argument_fields.IfNoneMatch = M.json_from_text(value_30) end
	argument_fields.Key = M.json_from_text(arguments.Key)
	local value_32 = arguments.Metadata
	if value_32 ~= nil then argument_fields.Metadata = M.json_from_Map_of_text(value_32) end
	local value_33 = arguments.ObjectLockEventHold
	if value_33 ~= nil then argument_fields.ObjectLockEventHold = M.json_from_text(value_33) end
	local value_34 = arguments.ObjectLockEventHoldDurationDays
	if value_34 ~= nil then argument_fields.ObjectLockEventHoldDurationDays = M.json_from_number(value_34) end
	local value_35 = arguments.ObjectLockEventHoldDurationYears
	if value_35 ~= nil then argument_fields.ObjectLockEventHoldDurationYears = M.json_from_number(value_35) end
	local value_36 = arguments.ObjectLockLegalHoldStatus
	if value_36 ~= nil then argument_fields.ObjectLockLegalHoldStatus = M.json_from_text(value_36) end
	local value_37 = arguments.ObjectLockMode
	if value_37 ~= nil then argument_fields.ObjectLockMode = M.json_from_text(value_37) end
	local value_38 = arguments.ObjectLockRetainUntilDate
	if value_38 ~= nil then argument_fields.ObjectLockRetainUntilDate = M.json_from_text(value_38) end
	local value_39 = arguments.RequestPayer
	if value_39 ~= nil then argument_fields.RequestPayer = M.json_from_text(value_39) end
	local value_40 = arguments.SSECustomerAlgorithm
	if value_40 ~= nil then argument_fields.SSECustomerAlgorithm = M.json_from_text(value_40) end
	local value_41 = arguments.SSECustomerKey
	if value_41 ~= nil then argument_fields.SSECustomerKey = M.json_from_text(value_41) end
	local value_42 = arguments.SSECustomerKeyMD5
	if value_42 ~= nil then argument_fields.SSECustomerKeyMD5 = M.json_from_text(value_42) end
	local value_43 = arguments.SSEKMSEncryptionContext
	if value_43 ~= nil then argument_fields.SSEKMSEncryptionContext = M.json_from_text(value_43) end
	local value_44 = arguments.SSEKMSKeyId
	if value_44 ~= nil then argument_fields.SSEKMSKeyId = M.json_from_text(value_44) end
	local value_45 = arguments.ServerSideEncryption
	if value_45 ~= nil then argument_fields.ServerSideEncryption = M.json_from_text(value_45) end
	local value_46 = arguments.StorageClass
	if value_46 ~= nil then argument_fields.StorageClass = M.json_from_text(value_46) end
	local value_47 = arguments.Tagging
	if value_47 ~= nil then argument_fields.Tagging = M.json_from_text(value_47) end
	local value_48 = arguments.WebsiteRedirectLocation
	if value_48 ~= nil then argument_fields.WebsiteRedirectLocation = M.json_from_text(value_48) end
	local value_49 = arguments.WriteOffsetBytes
	if value_49 ~= nil then argument_fields.WriteOffsetBytes = M.json_from_number(value_49) end
	return connection.call("PutObject", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.PutObject_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.PutObjectTagging(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, PutObjectTagging_arguments)
	--: is(callback, Function({ Optional(PutObjectTagging_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.Bucket = M.json_from_text(arguments.Bucket)
	local value_2 = arguments.ChecksumAlgorithm
	if value_2 ~= nil then argument_fields.ChecksumAlgorithm = M.json_from_text(value_2) end
	local value_3 = arguments.ContentMD5
	if value_3 ~= nil then argument_fields.ContentMD5 = M.json_from_text(value_3) end
	local value_4 = arguments.ExpectedBucketOwner
	if value_4 ~= nil then argument_fields.ExpectedBucketOwner = M.json_from_text(value_4) end
	argument_fields.Key = M.json_from_text(arguments.Key)
	local value_6 = arguments.RequestPayer
	if value_6 ~= nil then argument_fields.RequestPayer = M.json_from_text(value_6) end
	argument_fields.Tagging = M.json_from_Tagging(arguments.Tagging)
	local value_8 = arguments.VersionId
	if value_8 ~= nil then argument_fields.VersionId = M.json_from_text(value_8) end
	return connection.call("PutObjectTagging", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.PutObjectTagging_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.UploadPart(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, UploadPart_arguments)
	--: is(callback, Function({ Optional(UploadPart_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.Body
	if value_1 ~= nil then argument_fields.Body = M.json_from_text(value_1) end
	argument_fields.Bucket = M.json_from_text(arguments.Bucket)
	local value_3 = arguments.ChecksumAlgorithm
	if value_3 ~= nil then argument_fields.ChecksumAlgorithm = M.json_from_text(value_3) end
	local value_4 = arguments.ChecksumCRC32
	if value_4 ~= nil then argument_fields.ChecksumCRC32 = M.json_from_text(value_4) end
	local value_5 = arguments.ChecksumCRC32C
	if value_5 ~= nil then argument_fields.ChecksumCRC32C = M.json_from_text(value_5) end
	local value_6 = arguments.ChecksumCRC64NVME
	if value_6 ~= nil then argument_fields.ChecksumCRC64NVME = M.json_from_text(value_6) end
	local value_7 = arguments.ChecksumMD5
	if value_7 ~= nil then argument_fields.ChecksumMD5 = M.json_from_text(value_7) end
	local value_8 = arguments.ChecksumSHA1
	if value_8 ~= nil then argument_fields.ChecksumSHA1 = M.json_from_text(value_8) end
	local value_9 = arguments.ChecksumSHA256
	if value_9 ~= nil then argument_fields.ChecksumSHA256 = M.json_from_text(value_9) end
	local value_10 = arguments.ChecksumSHA512
	if value_10 ~= nil then argument_fields.ChecksumSHA512 = M.json_from_text(value_10) end
	local value_11 = arguments.ChecksumXXHASH128
	if value_11 ~= nil then argument_fields.ChecksumXXHASH128 = M.json_from_text(value_11) end
	local value_12 = arguments.ChecksumXXHASH3
	if value_12 ~= nil then argument_fields.ChecksumXXHASH3 = M.json_from_text(value_12) end
	local value_13 = arguments.ChecksumXXHASH64
	if value_13 ~= nil then argument_fields.ChecksumXXHASH64 = M.json_from_text(value_13) end
	local value_14 = arguments.ContentLength
	if value_14 ~= nil then argument_fields.ContentLength = M.json_from_number(value_14) end
	local value_15 = arguments.ContentMD5
	if value_15 ~= nil then argument_fields.ContentMD5 = M.json_from_text(value_15) end
	local value_16 = arguments.ExpectedBucketOwner
	if value_16 ~= nil then argument_fields.ExpectedBucketOwner = M.json_from_text(value_16) end
	argument_fields.Key = M.json_from_text(arguments.Key)
	argument_fields.PartNumber = M.json_from_number(arguments.PartNumber)
	local value_19 = arguments.RequestPayer
	if value_19 ~= nil then argument_fields.RequestPayer = M.json_from_text(value_19) end
	local value_20 = arguments.SSECustomerAlgorithm
	if value_20 ~= nil then argument_fields.SSECustomerAlgorithm = M.json_from_text(value_20) end
	local value_21 = arguments.SSECustomerKey
	if value_21 ~= nil then argument_fields.SSECustomerKey = M.json_from_text(value_21) end
	local value_22 = arguments.SSECustomerKeyMD5
	if value_22 ~= nil then argument_fields.SSECustomerKeyMD5 = M.json_from_text(value_22) end
	argument_fields.UploadId = M.json_from_text(arguments.UploadId)
	return connection.call("UploadPart", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.UploadPart_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
