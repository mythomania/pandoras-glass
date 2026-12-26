-- From s3.json. Made by tools/net/module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: DeleteObject_takes = { Bucket = String, BypassGovernanceRetention = Optional(Boolean), ExpectedBucketOwner = Optional(String), IfMatch = Optional(String), IfMatchLastModifiedTime = Optional(String), IfMatchSize = Optional(Number), Key = String, MFA = Optional(String), RequestPayer = Optional(String), VersionId = Optional(String) }
--: DeleteObject_gives = { DeleteMarker = Optional(Boolean), RequestCharged = Optional(String), VersionId = Optional(String) }
--: GetObject_takes = { Bucket = String, ChecksumMode = Optional(String), ExpectedBucketOwner = Optional(String), IfMatch = Optional(String), IfModifiedSince = Optional(String), IfNoneMatch = Optional(String), IfUnmodifiedSince = Optional(String), Key = String, PartNumber = Optional(Number), Range = Optional(String), RequestPayer = Optional(String), ResponseCacheControl = Optional(String), ResponseContentDisposition = Optional(String), ResponseContentEncoding = Optional(String), ResponseContentLanguage = Optional(String), ResponseContentType = Optional(String), ResponseExpires = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKey = Optional(String), SSECustomerKeyMD5 = Optional(String), VersionId = Optional(String) }
--: GetObject_gives = { AcceptRanges = Optional(String), Body = Optional(String), BucketKeyEnabled = Optional(Boolean), CacheControl = Optional(String), ChecksumCRC32 = Optional(String), ChecksumCRC32C = Optional(String), ChecksumCRC64NVME = Optional(String), ChecksumMD5 = Optional(String), ChecksumSHA1 = Optional(String), ChecksumSHA256 = Optional(String), ChecksumSHA512 = Optional(String), ChecksumType = Optional(String), ChecksumXXHASH128 = Optional(String), ChecksumXXHASH3 = Optional(String), ChecksumXXHASH64 = Optional(String), ContentDisposition = Optional(String), ContentEncoding = Optional(String), ContentLanguage = Optional(String), ContentLength = Optional(Number), ContentRange = Optional(String), ContentType = Optional(String), DeleteMarker = Optional(Boolean), ETag = Optional(String), Expiration = Optional(String), Expires = Optional(String), LastModified = Optional(String), Metadata = Optional(Map(String, String)), MissingMeta = Optional(Number), ObjectLockEventHold = Optional(String), ObjectLockEventHoldDurationDays = Optional(Number), ObjectLockEventHoldDurationYears = Optional(Number), ObjectLockLegalHoldStatus = Optional(String), ObjectLockMode = Optional(String), ObjectLockRetainUntilDate = Optional(String), PartsCount = Optional(Number), ReplicationStatus = Optional(String), RequestCharged = Optional(String), Restore = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKeyMD5 = Optional(String), SSEKMSKeyId = Optional(String), ServerSideEncryption = Optional(String), StorageClass = Optional(String), TagCount = Optional(Number), VersionId = Optional(String), WebsiteRedirectLocation = Optional(String) }
--: HeadObject_takes = { Bucket = String, ChecksumMode = Optional(String), ExpectedBucketOwner = Optional(String), IfMatch = Optional(String), IfModifiedSince = Optional(String), IfNoneMatch = Optional(String), IfUnmodifiedSince = Optional(String), Key = String, PartNumber = Optional(Number), Range = Optional(String), RequestPayer = Optional(String), ResponseCacheControl = Optional(String), ResponseContentDisposition = Optional(String), ResponseContentEncoding = Optional(String), ResponseContentLanguage = Optional(String), ResponseContentType = Optional(String), ResponseExpires = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKey = Optional(String), SSECustomerKeyMD5 = Optional(String), VersionId = Optional(String) }
--: HeadObject_gives = { AcceptRanges = Optional(String), ArchiveStatus = Optional(String), BucketKeyEnabled = Optional(Boolean), CacheControl = Optional(String), ChecksumCRC32 = Optional(String), ChecksumCRC32C = Optional(String), ChecksumCRC64NVME = Optional(String), ChecksumMD5 = Optional(String), ChecksumSHA1 = Optional(String), ChecksumSHA256 = Optional(String), ChecksumSHA512 = Optional(String), ChecksumType = Optional(String), ChecksumXXHASH128 = Optional(String), ChecksumXXHASH3 = Optional(String), ChecksumXXHASH64 = Optional(String), ContentDisposition = Optional(String), ContentEncoding = Optional(String), ContentLanguage = Optional(String), ContentLength = Optional(Number), ContentRange = Optional(String), ContentType = Optional(String), DeleteMarker = Optional(Boolean), ETag = Optional(String), Expiration = Optional(String), Expires = Optional(String), LastModified = Optional(String), Metadata = Optional(Map(String, String)), MissingMeta = Optional(Number), ObjectLockEventHold = Optional(String), ObjectLockEventHoldDurationDays = Optional(Number), ObjectLockEventHoldDurationYears = Optional(Number), ObjectLockLegalHoldStatus = Optional(String), ObjectLockMode = Optional(String), ObjectLockRetainUntilDate = Optional(String), PartsCount = Optional(Number), ReplicationStatus = Optional(String), RequestCharged = Optional(String), Restore = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKeyMD5 = Optional(String), SSEKMSKeyId = Optional(String), ServerSideEncryption = Optional(String), StorageClass = Optional(String), TagCount = Optional(Number), VersionId = Optional(String), WebsiteRedirectLocation = Optional(String) }
--: ListObjectsV2_takes = { Bucket = String, ContinuationToken = Optional(String), Delimiter = Optional(String), EncodingType = Optional(String), ExpectedBucketOwner = Optional(String), FetchOwner = Optional(Boolean), MaxKeys = Optional(Number), OptionalObjectAttributes = Optional(List(String)), Prefix = Optional(String), RequestPayer = Optional(String), StartAfter = Optional(String) }
--: CommonPrefix = { Prefix = Optional(String) }
--: Owner = { DisplayName = Optional(String), ID = Optional(String) }
--: RestoreStatus = { IsRestoreInProgress = Optional(Boolean), RestoreExpiryDate = Optional(String) }
--: Object = { ChecksumAlgorithm = Optional(List(String)), ChecksumType = Optional(String), ETag = Optional(String), Key = Optional(String), LastModified = Optional(String), Owner = Optional(Owner), RestoreStatus = Optional(RestoreStatus), Size = Optional(Number), StorageClass = Optional(String) }
--: ListObjectsV2_gives = { CommonPrefixes = Optional(List(CommonPrefix)), Contents = Optional(List(Object)), ContinuationToken = Optional(String), Delimiter = Optional(String), EncodingType = Optional(String), IsTruncated = Optional(Boolean), KeyCount = Optional(Number), MaxKeys = Optional(Number), Name = Optional(String), NextContinuationToken = Optional(String), Prefix = Optional(String), RequestCharged = Optional(String), StartAfter = Optional(String) }
--: PutObject_takes = { ACL = Optional(OneOf("authenticated-read", "aws-exec-read", "bucket-owner-full-control", "bucket-owner-read", "private", "public-read", "public-read-write")), Body = Optional(String), Bucket = String, BucketKeyEnabled = Optional(Boolean), CacheControl = Optional(String), ChecksumAlgorithm = Optional(OneOf("CRC32", "CRC32C", "CRC64NVME", "MD5", "SHA1", "SHA256", "SHA512", "XXHASH128", "XXHASH3", "XXHASH64")), ChecksumCRC32 = Optional(String), ChecksumCRC32C = Optional(String), ChecksumCRC64NVME = Optional(String), ChecksumMD5 = Optional(String), ChecksumSHA1 = Optional(String), ChecksumSHA256 = Optional(String), ChecksumSHA512 = Optional(String), ChecksumXXHASH128 = Optional(String), ChecksumXXHASH3 = Optional(String), ChecksumXXHASH64 = Optional(String), ContentDisposition = Optional(String), ContentEncoding = Optional(String), ContentLanguage = Optional(String), ContentLength = Optional(Number), ContentMD5 = Optional(String), ContentType = Optional(String), ExpectedBucketOwner = Optional(String), Expires = Optional(String), GrantFullControl = Optional(String), GrantRead = Optional(String), GrantReadACP = Optional(String), GrantWriteACP = Optional(String), IfMatch = Optional(String), IfNoneMatch = Optional(String), Key = String, Metadata = Optional(Map(String, String)), ObjectLockEventHold = Optional(OneOf("OFF", "ON")), ObjectLockEventHoldDurationDays = Optional(Number), ObjectLockEventHoldDurationYears = Optional(Number), ObjectLockLegalHoldStatus = Optional(OneOf("OFF", "ON")), ObjectLockMode = Optional(OneOf("COMPLIANCE", "GOVERNANCE")), ObjectLockRetainUntilDate = Optional(String), RequestPayer = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKey = Optional(String), SSECustomerKeyMD5 = Optional(String), SSEKMSEncryptionContext = Optional(String), SSEKMSKeyId = Optional(String), ServerSideEncryption = Optional(OneOf("AES256", "aws:backup", "aws:fsx", "aws:kms", "aws:kms:dsse")), StorageClass = Optional(OneOf("AWS_BACKUP_LOW_COST_WARM", "AWS_BACKUP_WARM", "DEEP_ARCHIVE", "EXPRESS_ONEZONE", "FSX_ONTAP", "FSX_OPENZFS", "GLACIER", "GLACIER_IR", "INTELLIGENT_TIERING", "ONEZONE_IA", "OUTPOSTS", "REDUCED_REDUNDANCY", "SNOW", "STANDARD", "STANDARD_IA")), Tagging = Optional(String), WebsiteRedirectLocation = Optional(String), WriteOffsetBytes = Optional(Number) }
--: PutObject_gives = { BucketKeyEnabled = Optional(Boolean), ChecksumCRC32 = Optional(String), ChecksumCRC32C = Optional(String), ChecksumCRC64NVME = Optional(String), ChecksumMD5 = Optional(String), ChecksumSHA1 = Optional(String), ChecksumSHA256 = Optional(String), ChecksumSHA512 = Optional(String), ChecksumType = Optional(String), ChecksumXXHASH128 = Optional(String), ChecksumXXHASH3 = Optional(String), ChecksumXXHASH64 = Optional(String), ETag = Optional(String), Expiration = Optional(String), RequestCharged = Optional(String), SSECustomerAlgorithm = Optional(String), SSECustomerKeyMD5 = Optional(String), SSEKMSEncryptionContext = Optional(String), SSEKMSKeyId = Optional(String), ServerSideEncryption = Optional(String), Size = Optional(Number), VersionId = Optional(String) }

function M.is_something(value)
	--: is(value, Optional(Json))
	return value ~= nil and not (type(value) == "table" and value.is == "null")
end
function M.write_any(value)
	--: is(value, Json)
	return value
end
--: is_function(M.write_any, { Json }, { Json })
function M.read_any(value)
	--: is(value, Optional(Json))
	return value
end
--: is_function(M.read_any, { Optional(Json) }, { Optional(Json) })
function M.write_text(value)
	--: is(value, String)
	return value
end
--: is_function(M.write_text, { String }, { Json })
M.read_text = schema.text
function M.write_number(value)
	--: is(value, Number)
	return value
end
--: is_function(M.write_number, { Number }, { Json })
M.read_number = schema.number
function M.write_boolean(value)
	--: is(value, Boolean)
	return value
end
--: is_function(M.write_boolean, { Boolean }, { Json })
function M.read_boolean(value)
	--: is(value, Optional(Json))
	if type(value) == "boolean" then return value end
	return nil
end
--: is_function(M.read_boolean, { Optional(Json) }, { Optional(Boolean) })

function M.write_DeleteObject_gives(value)
	--: is(value, DeleteObject_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.DeleteMarker
	if v1 ~= nil then fields.DeleteMarker = M.write_boolean(v1) end
	local v2 = value.RequestCharged
	if v2 ~= nil then fields.RequestCharged = M.write_text(v2) end
	local v3 = value.VersionId
	if v3 ~= nil then fields.VersionId = M.write_text(v3) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_DeleteObject_gives, { DeleteObject_gives }, { Json })
function M.read_DeleteObject_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.DeleteMarker)
	if v1 == nil and M.is_something(fields.DeleteMarker) then return nil end
	local v2 = M.read_text(fields.RequestCharged)
	if v2 == nil and M.is_something(fields.RequestCharged) then return nil end
	local v3 = M.read_text(fields.VersionId)
	if v3 == nil and M.is_something(fields.VersionId) then return nil end
	return { DeleteMarker = v1, RequestCharged = v2, VersionId = v3 }
end
--: is_function(M.read_DeleteObject_gives, { Optional(Json) }, { Optional(DeleteObject_gives) })

function M.write_Map_of_text(value)
	--: is(value, Map(String, String))
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_text(one) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Map_of_text, { Map(String, String) }, { Json })
function M.read_Map_of_text(value)
	--: is(value, Optional(Json))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, String))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_text(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end
--: is_function(M.read_Map_of_text, { Optional(Json) }, { Optional(Map(String, String)) })

function M.write_GetObject_gives(value)
	--: is(value, GetObject_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.AcceptRanges
	if v1 ~= nil then fields.AcceptRanges = M.write_text(v1) end
	local v2 = value.Body
	if v2 ~= nil then fields.Body = M.write_text(v2) end
	local v3 = value.BucketKeyEnabled
	if v3 ~= nil then fields.BucketKeyEnabled = M.write_boolean(v3) end
	local v4 = value.CacheControl
	if v4 ~= nil then fields.CacheControl = M.write_text(v4) end
	local v5 = value.ChecksumCRC32
	if v5 ~= nil then fields.ChecksumCRC32 = M.write_text(v5) end
	local v6 = value.ChecksumCRC32C
	if v6 ~= nil then fields.ChecksumCRC32C = M.write_text(v6) end
	local v7 = value.ChecksumCRC64NVME
	if v7 ~= nil then fields.ChecksumCRC64NVME = M.write_text(v7) end
	local v8 = value.ChecksumMD5
	if v8 ~= nil then fields.ChecksumMD5 = M.write_text(v8) end
	local v9 = value.ChecksumSHA1
	if v9 ~= nil then fields.ChecksumSHA1 = M.write_text(v9) end
	local v10 = value.ChecksumSHA256
	if v10 ~= nil then fields.ChecksumSHA256 = M.write_text(v10) end
	local v11 = value.ChecksumSHA512
	if v11 ~= nil then fields.ChecksumSHA512 = M.write_text(v11) end
	local v12 = value.ChecksumType
	if v12 ~= nil then fields.ChecksumType = M.write_text(v12) end
	local v13 = value.ChecksumXXHASH128
	if v13 ~= nil then fields.ChecksumXXHASH128 = M.write_text(v13) end
	local v14 = value.ChecksumXXHASH3
	if v14 ~= nil then fields.ChecksumXXHASH3 = M.write_text(v14) end
	local v15 = value.ChecksumXXHASH64
	if v15 ~= nil then fields.ChecksumXXHASH64 = M.write_text(v15) end
	local v16 = value.ContentDisposition
	if v16 ~= nil then fields.ContentDisposition = M.write_text(v16) end
	local v17 = value.ContentEncoding
	if v17 ~= nil then fields.ContentEncoding = M.write_text(v17) end
	local v18 = value.ContentLanguage
	if v18 ~= nil then fields.ContentLanguage = M.write_text(v18) end
	local v19 = value.ContentLength
	if v19 ~= nil then fields.ContentLength = M.write_number(v19) end
	local v20 = value.ContentRange
	if v20 ~= nil then fields.ContentRange = M.write_text(v20) end
	local v21 = value.ContentType
	if v21 ~= nil then fields.ContentType = M.write_text(v21) end
	local v22 = value.DeleteMarker
	if v22 ~= nil then fields.DeleteMarker = M.write_boolean(v22) end
	local v23 = value.ETag
	if v23 ~= nil then fields.ETag = M.write_text(v23) end
	local v24 = value.Expiration
	if v24 ~= nil then fields.Expiration = M.write_text(v24) end
	local v25 = value.Expires
	if v25 ~= nil then fields.Expires = M.write_text(v25) end
	local v26 = value.LastModified
	if v26 ~= nil then fields.LastModified = M.write_text(v26) end
	local v27 = value.Metadata
	if v27 ~= nil then fields.Metadata = M.write_Map_of_text(v27) end
	local v28 = value.MissingMeta
	if v28 ~= nil then fields.MissingMeta = M.write_number(v28) end
	local v29 = value.ObjectLockEventHold
	if v29 ~= nil then fields.ObjectLockEventHold = M.write_text(v29) end
	local v30 = value.ObjectLockEventHoldDurationDays
	if v30 ~= nil then fields.ObjectLockEventHoldDurationDays = M.write_number(v30) end
	local v31 = value.ObjectLockEventHoldDurationYears
	if v31 ~= nil then fields.ObjectLockEventHoldDurationYears = M.write_number(v31) end
	local v32 = value.ObjectLockLegalHoldStatus
	if v32 ~= nil then fields.ObjectLockLegalHoldStatus = M.write_text(v32) end
	local v33 = value.ObjectLockMode
	if v33 ~= nil then fields.ObjectLockMode = M.write_text(v33) end
	local v34 = value.ObjectLockRetainUntilDate
	if v34 ~= nil then fields.ObjectLockRetainUntilDate = M.write_text(v34) end
	local v35 = value.PartsCount
	if v35 ~= nil then fields.PartsCount = M.write_number(v35) end
	local v36 = value.ReplicationStatus
	if v36 ~= nil then fields.ReplicationStatus = M.write_text(v36) end
	local v37 = value.RequestCharged
	if v37 ~= nil then fields.RequestCharged = M.write_text(v37) end
	local v38 = value.Restore
	if v38 ~= nil then fields.Restore = M.write_text(v38) end
	local v39 = value.SSECustomerAlgorithm
	if v39 ~= nil then fields.SSECustomerAlgorithm = M.write_text(v39) end
	local v40 = value.SSECustomerKeyMD5
	if v40 ~= nil then fields.SSECustomerKeyMD5 = M.write_text(v40) end
	local v41 = value.SSEKMSKeyId
	if v41 ~= nil then fields.SSEKMSKeyId = M.write_text(v41) end
	local v42 = value.ServerSideEncryption
	if v42 ~= nil then fields.ServerSideEncryption = M.write_text(v42) end
	local v43 = value.StorageClass
	if v43 ~= nil then fields.StorageClass = M.write_text(v43) end
	local v44 = value.TagCount
	if v44 ~= nil then fields.TagCount = M.write_number(v44) end
	local v45 = value.VersionId
	if v45 ~= nil then fields.VersionId = M.write_text(v45) end
	local v46 = value.WebsiteRedirectLocation
	if v46 ~= nil then fields.WebsiteRedirectLocation = M.write_text(v46) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetObject_gives, { GetObject_gives }, { Json })
function M.read_GetObject_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.AcceptRanges)
	if v1 == nil and M.is_something(fields.AcceptRanges) then return nil end
	local v2 = M.read_text(fields.Body)
	if v2 == nil and M.is_something(fields.Body) then return nil end
	local v3 = M.read_boolean(fields.BucketKeyEnabled)
	if v3 == nil and M.is_something(fields.BucketKeyEnabled) then return nil end
	local v4 = M.read_text(fields.CacheControl)
	if v4 == nil and M.is_something(fields.CacheControl) then return nil end
	local v5 = M.read_text(fields.ChecksumCRC32)
	if v5 == nil and M.is_something(fields.ChecksumCRC32) then return nil end
	local v6 = M.read_text(fields.ChecksumCRC32C)
	if v6 == nil and M.is_something(fields.ChecksumCRC32C) then return nil end
	local v7 = M.read_text(fields.ChecksumCRC64NVME)
	if v7 == nil and M.is_something(fields.ChecksumCRC64NVME) then return nil end
	local v8 = M.read_text(fields.ChecksumMD5)
	if v8 == nil and M.is_something(fields.ChecksumMD5) then return nil end
	local v9 = M.read_text(fields.ChecksumSHA1)
	if v9 == nil and M.is_something(fields.ChecksumSHA1) then return nil end
	local v10 = M.read_text(fields.ChecksumSHA256)
	if v10 == nil and M.is_something(fields.ChecksumSHA256) then return nil end
	local v11 = M.read_text(fields.ChecksumSHA512)
	if v11 == nil and M.is_something(fields.ChecksumSHA512) then return nil end
	local v12 = M.read_text(fields.ChecksumType)
	if v12 == nil and M.is_something(fields.ChecksumType) then return nil end
	local v13 = M.read_text(fields.ChecksumXXHASH128)
	if v13 == nil and M.is_something(fields.ChecksumXXHASH128) then return nil end
	local v14 = M.read_text(fields.ChecksumXXHASH3)
	if v14 == nil and M.is_something(fields.ChecksumXXHASH3) then return nil end
	local v15 = M.read_text(fields.ChecksumXXHASH64)
	if v15 == nil and M.is_something(fields.ChecksumXXHASH64) then return nil end
	local v16 = M.read_text(fields.ContentDisposition)
	if v16 == nil and M.is_something(fields.ContentDisposition) then return nil end
	local v17 = M.read_text(fields.ContentEncoding)
	if v17 == nil and M.is_something(fields.ContentEncoding) then return nil end
	local v18 = M.read_text(fields.ContentLanguage)
	if v18 == nil and M.is_something(fields.ContentLanguage) then return nil end
	local v19 = M.read_number(fields.ContentLength)
	if v19 == nil and M.is_something(fields.ContentLength) then return nil end
	local v20 = M.read_text(fields.ContentRange)
	if v20 == nil and M.is_something(fields.ContentRange) then return nil end
	local v21 = M.read_text(fields.ContentType)
	if v21 == nil and M.is_something(fields.ContentType) then return nil end
	local v22 = M.read_boolean(fields.DeleteMarker)
	if v22 == nil and M.is_something(fields.DeleteMarker) then return nil end
	local v23 = M.read_text(fields.ETag)
	if v23 == nil and M.is_something(fields.ETag) then return nil end
	local v24 = M.read_text(fields.Expiration)
	if v24 == nil and M.is_something(fields.Expiration) then return nil end
	local v25 = M.read_text(fields.Expires)
	if v25 == nil and M.is_something(fields.Expires) then return nil end
	local v26 = M.read_text(fields.LastModified)
	if v26 == nil and M.is_something(fields.LastModified) then return nil end
	local v27 = M.read_Map_of_text(fields.Metadata)
	if v27 == nil and M.is_something(fields.Metadata) then return nil end
	local v28 = M.read_number(fields.MissingMeta)
	if v28 == nil and M.is_something(fields.MissingMeta) then return nil end
	local v29 = M.read_text(fields.ObjectLockEventHold)
	if v29 == nil and M.is_something(fields.ObjectLockEventHold) then return nil end
	local v30 = M.read_number(fields.ObjectLockEventHoldDurationDays)
	if v30 == nil and M.is_something(fields.ObjectLockEventHoldDurationDays) then return nil end
	local v31 = M.read_number(fields.ObjectLockEventHoldDurationYears)
	if v31 == nil and M.is_something(fields.ObjectLockEventHoldDurationYears) then return nil end
	local v32 = M.read_text(fields.ObjectLockLegalHoldStatus)
	if v32 == nil and M.is_something(fields.ObjectLockLegalHoldStatus) then return nil end
	local v33 = M.read_text(fields.ObjectLockMode)
	if v33 == nil and M.is_something(fields.ObjectLockMode) then return nil end
	local v34 = M.read_text(fields.ObjectLockRetainUntilDate)
	if v34 == nil and M.is_something(fields.ObjectLockRetainUntilDate) then return nil end
	local v35 = M.read_number(fields.PartsCount)
	if v35 == nil and M.is_something(fields.PartsCount) then return nil end
	local v36 = M.read_text(fields.ReplicationStatus)
	if v36 == nil and M.is_something(fields.ReplicationStatus) then return nil end
	local v37 = M.read_text(fields.RequestCharged)
	if v37 == nil and M.is_something(fields.RequestCharged) then return nil end
	local v38 = M.read_text(fields.Restore)
	if v38 == nil and M.is_something(fields.Restore) then return nil end
	local v39 = M.read_text(fields.SSECustomerAlgorithm)
	if v39 == nil and M.is_something(fields.SSECustomerAlgorithm) then return nil end
	local v40 = M.read_text(fields.SSECustomerKeyMD5)
	if v40 == nil and M.is_something(fields.SSECustomerKeyMD5) then return nil end
	local v41 = M.read_text(fields.SSEKMSKeyId)
	if v41 == nil and M.is_something(fields.SSEKMSKeyId) then return nil end
	local v42 = M.read_text(fields.ServerSideEncryption)
	if v42 == nil and M.is_something(fields.ServerSideEncryption) then return nil end
	local v43 = M.read_text(fields.StorageClass)
	if v43 == nil and M.is_something(fields.StorageClass) then return nil end
	local v44 = M.read_number(fields.TagCount)
	if v44 == nil and M.is_something(fields.TagCount) then return nil end
	local v45 = M.read_text(fields.VersionId)
	if v45 == nil and M.is_something(fields.VersionId) then return nil end
	local v46 = M.read_text(fields.WebsiteRedirectLocation)
	if v46 == nil and M.is_something(fields.WebsiteRedirectLocation) then return nil end
	return { AcceptRanges = v1, Body = v2, BucketKeyEnabled = v3, CacheControl = v4, ChecksumCRC32 = v5, ChecksumCRC32C = v6, ChecksumCRC64NVME = v7, ChecksumMD5 = v8, ChecksumSHA1 = v9, ChecksumSHA256 = v10, ChecksumSHA512 = v11, ChecksumType = v12, ChecksumXXHASH128 = v13, ChecksumXXHASH3 = v14, ChecksumXXHASH64 = v15, ContentDisposition = v16, ContentEncoding = v17, ContentLanguage = v18, ContentLength = v19, ContentRange = v20, ContentType = v21, DeleteMarker = v22, ETag = v23, Expiration = v24, Expires = v25, LastModified = v26, Metadata = v27, MissingMeta = v28, ObjectLockEventHold = v29, ObjectLockEventHoldDurationDays = v30, ObjectLockEventHoldDurationYears = v31, ObjectLockLegalHoldStatus = v32, ObjectLockMode = v33, ObjectLockRetainUntilDate = v34, PartsCount = v35, ReplicationStatus = v36, RequestCharged = v37, Restore = v38, SSECustomerAlgorithm = v39, SSECustomerKeyMD5 = v40, SSEKMSKeyId = v41, ServerSideEncryption = v42, StorageClass = v43, TagCount = v44, VersionId = v45, WebsiteRedirectLocation = v46 }
end
--: is_function(M.read_GetObject_gives, { Optional(Json) }, { Optional(GetObject_gives) })

function M.write_HeadObject_gives(value)
	--: is(value, HeadObject_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.AcceptRanges
	if v1 ~= nil then fields.AcceptRanges = M.write_text(v1) end
	local v2 = value.ArchiveStatus
	if v2 ~= nil then fields.ArchiveStatus = M.write_text(v2) end
	local v3 = value.BucketKeyEnabled
	if v3 ~= nil then fields.BucketKeyEnabled = M.write_boolean(v3) end
	local v4 = value.CacheControl
	if v4 ~= nil then fields.CacheControl = M.write_text(v4) end
	local v5 = value.ChecksumCRC32
	if v5 ~= nil then fields.ChecksumCRC32 = M.write_text(v5) end
	local v6 = value.ChecksumCRC32C
	if v6 ~= nil then fields.ChecksumCRC32C = M.write_text(v6) end
	local v7 = value.ChecksumCRC64NVME
	if v7 ~= nil then fields.ChecksumCRC64NVME = M.write_text(v7) end
	local v8 = value.ChecksumMD5
	if v8 ~= nil then fields.ChecksumMD5 = M.write_text(v8) end
	local v9 = value.ChecksumSHA1
	if v9 ~= nil then fields.ChecksumSHA1 = M.write_text(v9) end
	local v10 = value.ChecksumSHA256
	if v10 ~= nil then fields.ChecksumSHA256 = M.write_text(v10) end
	local v11 = value.ChecksumSHA512
	if v11 ~= nil then fields.ChecksumSHA512 = M.write_text(v11) end
	local v12 = value.ChecksumType
	if v12 ~= nil then fields.ChecksumType = M.write_text(v12) end
	local v13 = value.ChecksumXXHASH128
	if v13 ~= nil then fields.ChecksumXXHASH128 = M.write_text(v13) end
	local v14 = value.ChecksumXXHASH3
	if v14 ~= nil then fields.ChecksumXXHASH3 = M.write_text(v14) end
	local v15 = value.ChecksumXXHASH64
	if v15 ~= nil then fields.ChecksumXXHASH64 = M.write_text(v15) end
	local v16 = value.ContentDisposition
	if v16 ~= nil then fields.ContentDisposition = M.write_text(v16) end
	local v17 = value.ContentEncoding
	if v17 ~= nil then fields.ContentEncoding = M.write_text(v17) end
	local v18 = value.ContentLanguage
	if v18 ~= nil then fields.ContentLanguage = M.write_text(v18) end
	local v19 = value.ContentLength
	if v19 ~= nil then fields.ContentLength = M.write_number(v19) end
	local v20 = value.ContentRange
	if v20 ~= nil then fields.ContentRange = M.write_text(v20) end
	local v21 = value.ContentType
	if v21 ~= nil then fields.ContentType = M.write_text(v21) end
	local v22 = value.DeleteMarker
	if v22 ~= nil then fields.DeleteMarker = M.write_boolean(v22) end
	local v23 = value.ETag
	if v23 ~= nil then fields.ETag = M.write_text(v23) end
	local v24 = value.Expiration
	if v24 ~= nil then fields.Expiration = M.write_text(v24) end
	local v25 = value.Expires
	if v25 ~= nil then fields.Expires = M.write_text(v25) end
	local v26 = value.LastModified
	if v26 ~= nil then fields.LastModified = M.write_text(v26) end
	local v27 = value.Metadata
	if v27 ~= nil then fields.Metadata = M.write_Map_of_text(v27) end
	local v28 = value.MissingMeta
	if v28 ~= nil then fields.MissingMeta = M.write_number(v28) end
	local v29 = value.ObjectLockEventHold
	if v29 ~= nil then fields.ObjectLockEventHold = M.write_text(v29) end
	local v30 = value.ObjectLockEventHoldDurationDays
	if v30 ~= nil then fields.ObjectLockEventHoldDurationDays = M.write_number(v30) end
	local v31 = value.ObjectLockEventHoldDurationYears
	if v31 ~= nil then fields.ObjectLockEventHoldDurationYears = M.write_number(v31) end
	local v32 = value.ObjectLockLegalHoldStatus
	if v32 ~= nil then fields.ObjectLockLegalHoldStatus = M.write_text(v32) end
	local v33 = value.ObjectLockMode
	if v33 ~= nil then fields.ObjectLockMode = M.write_text(v33) end
	local v34 = value.ObjectLockRetainUntilDate
	if v34 ~= nil then fields.ObjectLockRetainUntilDate = M.write_text(v34) end
	local v35 = value.PartsCount
	if v35 ~= nil then fields.PartsCount = M.write_number(v35) end
	local v36 = value.ReplicationStatus
	if v36 ~= nil then fields.ReplicationStatus = M.write_text(v36) end
	local v37 = value.RequestCharged
	if v37 ~= nil then fields.RequestCharged = M.write_text(v37) end
	local v38 = value.Restore
	if v38 ~= nil then fields.Restore = M.write_text(v38) end
	local v39 = value.SSECustomerAlgorithm
	if v39 ~= nil then fields.SSECustomerAlgorithm = M.write_text(v39) end
	local v40 = value.SSECustomerKeyMD5
	if v40 ~= nil then fields.SSECustomerKeyMD5 = M.write_text(v40) end
	local v41 = value.SSEKMSKeyId
	if v41 ~= nil then fields.SSEKMSKeyId = M.write_text(v41) end
	local v42 = value.ServerSideEncryption
	if v42 ~= nil then fields.ServerSideEncryption = M.write_text(v42) end
	local v43 = value.StorageClass
	if v43 ~= nil then fields.StorageClass = M.write_text(v43) end
	local v44 = value.TagCount
	if v44 ~= nil then fields.TagCount = M.write_number(v44) end
	local v45 = value.VersionId
	if v45 ~= nil then fields.VersionId = M.write_text(v45) end
	local v46 = value.WebsiteRedirectLocation
	if v46 ~= nil then fields.WebsiteRedirectLocation = M.write_text(v46) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_HeadObject_gives, { HeadObject_gives }, { Json })
function M.read_HeadObject_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.AcceptRanges)
	if v1 == nil and M.is_something(fields.AcceptRanges) then return nil end
	local v2 = M.read_text(fields.ArchiveStatus)
	if v2 == nil and M.is_something(fields.ArchiveStatus) then return nil end
	local v3 = M.read_boolean(fields.BucketKeyEnabled)
	if v3 == nil and M.is_something(fields.BucketKeyEnabled) then return nil end
	local v4 = M.read_text(fields.CacheControl)
	if v4 == nil and M.is_something(fields.CacheControl) then return nil end
	local v5 = M.read_text(fields.ChecksumCRC32)
	if v5 == nil and M.is_something(fields.ChecksumCRC32) then return nil end
	local v6 = M.read_text(fields.ChecksumCRC32C)
	if v6 == nil and M.is_something(fields.ChecksumCRC32C) then return nil end
	local v7 = M.read_text(fields.ChecksumCRC64NVME)
	if v7 == nil and M.is_something(fields.ChecksumCRC64NVME) then return nil end
	local v8 = M.read_text(fields.ChecksumMD5)
	if v8 == nil and M.is_something(fields.ChecksumMD5) then return nil end
	local v9 = M.read_text(fields.ChecksumSHA1)
	if v9 == nil and M.is_something(fields.ChecksumSHA1) then return nil end
	local v10 = M.read_text(fields.ChecksumSHA256)
	if v10 == nil and M.is_something(fields.ChecksumSHA256) then return nil end
	local v11 = M.read_text(fields.ChecksumSHA512)
	if v11 == nil and M.is_something(fields.ChecksumSHA512) then return nil end
	local v12 = M.read_text(fields.ChecksumType)
	if v12 == nil and M.is_something(fields.ChecksumType) then return nil end
	local v13 = M.read_text(fields.ChecksumXXHASH128)
	if v13 == nil and M.is_something(fields.ChecksumXXHASH128) then return nil end
	local v14 = M.read_text(fields.ChecksumXXHASH3)
	if v14 == nil and M.is_something(fields.ChecksumXXHASH3) then return nil end
	local v15 = M.read_text(fields.ChecksumXXHASH64)
	if v15 == nil and M.is_something(fields.ChecksumXXHASH64) then return nil end
	local v16 = M.read_text(fields.ContentDisposition)
	if v16 == nil and M.is_something(fields.ContentDisposition) then return nil end
	local v17 = M.read_text(fields.ContentEncoding)
	if v17 == nil and M.is_something(fields.ContentEncoding) then return nil end
	local v18 = M.read_text(fields.ContentLanguage)
	if v18 == nil and M.is_something(fields.ContentLanguage) then return nil end
	local v19 = M.read_number(fields.ContentLength)
	if v19 == nil and M.is_something(fields.ContentLength) then return nil end
	local v20 = M.read_text(fields.ContentRange)
	if v20 == nil and M.is_something(fields.ContentRange) then return nil end
	local v21 = M.read_text(fields.ContentType)
	if v21 == nil and M.is_something(fields.ContentType) then return nil end
	local v22 = M.read_boolean(fields.DeleteMarker)
	if v22 == nil and M.is_something(fields.DeleteMarker) then return nil end
	local v23 = M.read_text(fields.ETag)
	if v23 == nil and M.is_something(fields.ETag) then return nil end
	local v24 = M.read_text(fields.Expiration)
	if v24 == nil and M.is_something(fields.Expiration) then return nil end
	local v25 = M.read_text(fields.Expires)
	if v25 == nil and M.is_something(fields.Expires) then return nil end
	local v26 = M.read_text(fields.LastModified)
	if v26 == nil and M.is_something(fields.LastModified) then return nil end
	local v27 = M.read_Map_of_text(fields.Metadata)
	if v27 == nil and M.is_something(fields.Metadata) then return nil end
	local v28 = M.read_number(fields.MissingMeta)
	if v28 == nil and M.is_something(fields.MissingMeta) then return nil end
	local v29 = M.read_text(fields.ObjectLockEventHold)
	if v29 == nil and M.is_something(fields.ObjectLockEventHold) then return nil end
	local v30 = M.read_number(fields.ObjectLockEventHoldDurationDays)
	if v30 == nil and M.is_something(fields.ObjectLockEventHoldDurationDays) then return nil end
	local v31 = M.read_number(fields.ObjectLockEventHoldDurationYears)
	if v31 == nil and M.is_something(fields.ObjectLockEventHoldDurationYears) then return nil end
	local v32 = M.read_text(fields.ObjectLockLegalHoldStatus)
	if v32 == nil and M.is_something(fields.ObjectLockLegalHoldStatus) then return nil end
	local v33 = M.read_text(fields.ObjectLockMode)
	if v33 == nil and M.is_something(fields.ObjectLockMode) then return nil end
	local v34 = M.read_text(fields.ObjectLockRetainUntilDate)
	if v34 == nil and M.is_something(fields.ObjectLockRetainUntilDate) then return nil end
	local v35 = M.read_number(fields.PartsCount)
	if v35 == nil and M.is_something(fields.PartsCount) then return nil end
	local v36 = M.read_text(fields.ReplicationStatus)
	if v36 == nil and M.is_something(fields.ReplicationStatus) then return nil end
	local v37 = M.read_text(fields.RequestCharged)
	if v37 == nil and M.is_something(fields.RequestCharged) then return nil end
	local v38 = M.read_text(fields.Restore)
	if v38 == nil and M.is_something(fields.Restore) then return nil end
	local v39 = M.read_text(fields.SSECustomerAlgorithm)
	if v39 == nil and M.is_something(fields.SSECustomerAlgorithm) then return nil end
	local v40 = M.read_text(fields.SSECustomerKeyMD5)
	if v40 == nil and M.is_something(fields.SSECustomerKeyMD5) then return nil end
	local v41 = M.read_text(fields.SSEKMSKeyId)
	if v41 == nil and M.is_something(fields.SSEKMSKeyId) then return nil end
	local v42 = M.read_text(fields.ServerSideEncryption)
	if v42 == nil and M.is_something(fields.ServerSideEncryption) then return nil end
	local v43 = M.read_text(fields.StorageClass)
	if v43 == nil and M.is_something(fields.StorageClass) then return nil end
	local v44 = M.read_number(fields.TagCount)
	if v44 == nil and M.is_something(fields.TagCount) then return nil end
	local v45 = M.read_text(fields.VersionId)
	if v45 == nil and M.is_something(fields.VersionId) then return nil end
	local v46 = M.read_text(fields.WebsiteRedirectLocation)
	if v46 == nil and M.is_something(fields.WebsiteRedirectLocation) then return nil end
	return { AcceptRanges = v1, ArchiveStatus = v2, BucketKeyEnabled = v3, CacheControl = v4, ChecksumCRC32 = v5, ChecksumCRC32C = v6, ChecksumCRC64NVME = v7, ChecksumMD5 = v8, ChecksumSHA1 = v9, ChecksumSHA256 = v10, ChecksumSHA512 = v11, ChecksumType = v12, ChecksumXXHASH128 = v13, ChecksumXXHASH3 = v14, ChecksumXXHASH64 = v15, ContentDisposition = v16, ContentEncoding = v17, ContentLanguage = v18, ContentLength = v19, ContentRange = v20, ContentType = v21, DeleteMarker = v22, ETag = v23, Expiration = v24, Expires = v25, LastModified = v26, Metadata = v27, MissingMeta = v28, ObjectLockEventHold = v29, ObjectLockEventHoldDurationDays = v30, ObjectLockEventHoldDurationYears = v31, ObjectLockLegalHoldStatus = v32, ObjectLockMode = v33, ObjectLockRetainUntilDate = v34, PartsCount = v35, ReplicationStatus = v36, RequestCharged = v37, Restore = v38, SSECustomerAlgorithm = v39, SSECustomerKeyMD5 = v40, SSEKMSKeyId = v41, ServerSideEncryption = v42, StorageClass = v43, TagCount = v44, VersionId = v45, WebsiteRedirectLocation = v46 }
end
--: is_function(M.read_HeadObject_gives, { Optional(Json) }, { Optional(HeadObject_gives) })

function M.write_List_of_text(value)
	--: is(value, List(String))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_text(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_text, { List(String) }, { Json })
function M.read_List_of_text(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(String))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_text(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_text, { Optional(Json) }, { Optional(List(String)) })

function M.write_CommonPrefix(value)
	--: is(value, CommonPrefix)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.Prefix
	if v1 ~= nil then fields.Prefix = M.write_text(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_CommonPrefix, { CommonPrefix }, { Json })
function M.read_CommonPrefix(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.Prefix)
	if v1 == nil and M.is_something(fields.Prefix) then return nil end
	return { Prefix = v1 }
end
--: is_function(M.read_CommonPrefix, { Optional(Json) }, { Optional(CommonPrefix) })

function M.write_List_of_CommonPrefix(value)
	--: is(value, List(CommonPrefix))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_CommonPrefix(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_CommonPrefix, { List(CommonPrefix) }, { Json })
function M.read_List_of_CommonPrefix(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(CommonPrefix))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_CommonPrefix(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_CommonPrefix, { Optional(Json) }, { Optional(List(CommonPrefix)) })

function M.write_Owner(value)
	--: is(value, Owner)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.DisplayName
	if v1 ~= nil then fields.DisplayName = M.write_text(v1) end
	local v2 = value.ID
	if v2 ~= nil then fields.ID = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Owner, { Owner }, { Json })
function M.read_Owner(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.DisplayName)
	if v1 == nil and M.is_something(fields.DisplayName) then return nil end
	local v2 = M.read_text(fields.ID)
	if v2 == nil and M.is_something(fields.ID) then return nil end
	return { DisplayName = v1, ID = v2 }
end
--: is_function(M.read_Owner, { Optional(Json) }, { Optional(Owner) })

function M.write_RestoreStatus(value)
	--: is(value, RestoreStatus)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.IsRestoreInProgress
	if v1 ~= nil then fields.IsRestoreInProgress = M.write_boolean(v1) end
	local v2 = value.RestoreExpiryDate
	if v2 ~= nil then fields.RestoreExpiryDate = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_RestoreStatus, { RestoreStatus }, { Json })
function M.read_RestoreStatus(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.IsRestoreInProgress)
	if v1 == nil and M.is_something(fields.IsRestoreInProgress) then return nil end
	local v2 = M.read_text(fields.RestoreExpiryDate)
	if v2 == nil and M.is_something(fields.RestoreExpiryDate) then return nil end
	return { IsRestoreInProgress = v1, RestoreExpiryDate = v2 }
end
--: is_function(M.read_RestoreStatus, { Optional(Json) }, { Optional(RestoreStatus) })

function M.write_Object(value)
	--: is(value, Object)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.ChecksumAlgorithm
	if v1 ~= nil then fields.ChecksumAlgorithm = M.write_List_of_text(v1) end
	local v2 = value.ChecksumType
	if v2 ~= nil then fields.ChecksumType = M.write_text(v2) end
	local v3 = value.ETag
	if v3 ~= nil then fields.ETag = M.write_text(v3) end
	local v4 = value.Key
	if v4 ~= nil then fields.Key = M.write_text(v4) end
	local v5 = value.LastModified
	if v5 ~= nil then fields.LastModified = M.write_text(v5) end
	local v6 = value.Owner
	if v6 ~= nil then fields.Owner = M.write_Owner(v6) end
	local v7 = value.RestoreStatus
	if v7 ~= nil then fields.RestoreStatus = M.write_RestoreStatus(v7) end
	local v8 = value.Size
	if v8 ~= nil then fields.Size = M.write_number(v8) end
	local v9 = value.StorageClass
	if v9 ~= nil then fields.StorageClass = M.write_text(v9) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Object, { Object }, { Json })
function M.read_Object(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_text(fields.ChecksumAlgorithm)
	if v1 == nil and M.is_something(fields.ChecksumAlgorithm) then return nil end
	local v2 = M.read_text(fields.ChecksumType)
	if v2 == nil and M.is_something(fields.ChecksumType) then return nil end
	local v3 = M.read_text(fields.ETag)
	if v3 == nil and M.is_something(fields.ETag) then return nil end
	local v4 = M.read_text(fields.Key)
	if v4 == nil and M.is_something(fields.Key) then return nil end
	local v5 = M.read_text(fields.LastModified)
	if v5 == nil and M.is_something(fields.LastModified) then return nil end
	local v6 = M.read_Owner(fields.Owner)
	if v6 == nil and M.is_something(fields.Owner) then return nil end
	local v7 = M.read_RestoreStatus(fields.RestoreStatus)
	if v7 == nil and M.is_something(fields.RestoreStatus) then return nil end
	local v8 = M.read_number(fields.Size)
	if v8 == nil and M.is_something(fields.Size) then return nil end
	local v9 = M.read_text(fields.StorageClass)
	if v9 == nil and M.is_something(fields.StorageClass) then return nil end
	return { ChecksumAlgorithm = v1, ChecksumType = v2, ETag = v3, Key = v4, LastModified = v5, Owner = v6, RestoreStatus = v7, Size = v8, StorageClass = v9 }
end
--: is_function(M.read_Object, { Optional(Json) }, { Optional(Object) })

function M.write_List_of_Object(value)
	--: is(value, List(Object))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Object(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Object, { List(Object) }, { Json })
function M.read_List_of_Object(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Object))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Object(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Object, { Optional(Json) }, { Optional(List(Object)) })

function M.write_ListObjectsV2_gives(value)
	--: is(value, ListObjectsV2_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.CommonPrefixes
	if v1 ~= nil then fields.CommonPrefixes = M.write_List_of_CommonPrefix(v1) end
	local v2 = value.Contents
	if v2 ~= nil then fields.Contents = M.write_List_of_Object(v2) end
	local v3 = value.ContinuationToken
	if v3 ~= nil then fields.ContinuationToken = M.write_text(v3) end
	local v4 = value.Delimiter
	if v4 ~= nil then fields.Delimiter = M.write_text(v4) end
	local v5 = value.EncodingType
	if v5 ~= nil then fields.EncodingType = M.write_text(v5) end
	local v6 = value.IsTruncated
	if v6 ~= nil then fields.IsTruncated = M.write_boolean(v6) end
	local v7 = value.KeyCount
	if v7 ~= nil then fields.KeyCount = M.write_number(v7) end
	local v8 = value.MaxKeys
	if v8 ~= nil then fields.MaxKeys = M.write_number(v8) end
	local v9 = value.Name
	if v9 ~= nil then fields.Name = M.write_text(v9) end
	local v10 = value.NextContinuationToken
	if v10 ~= nil then fields.NextContinuationToken = M.write_text(v10) end
	local v11 = value.Prefix
	if v11 ~= nil then fields.Prefix = M.write_text(v11) end
	local v12 = value.RequestCharged
	if v12 ~= nil then fields.RequestCharged = M.write_text(v12) end
	local v13 = value.StartAfter
	if v13 ~= nil then fields.StartAfter = M.write_text(v13) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_ListObjectsV2_gives, { ListObjectsV2_gives }, { Json })
function M.read_ListObjectsV2_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_CommonPrefix(fields.CommonPrefixes)
	if v1 == nil and M.is_something(fields.CommonPrefixes) then return nil end
	local v2 = M.read_List_of_Object(fields.Contents)
	if v2 == nil and M.is_something(fields.Contents) then return nil end
	local v3 = M.read_text(fields.ContinuationToken)
	if v3 == nil and M.is_something(fields.ContinuationToken) then return nil end
	local v4 = M.read_text(fields.Delimiter)
	if v4 == nil and M.is_something(fields.Delimiter) then return nil end
	local v5 = M.read_text(fields.EncodingType)
	if v5 == nil and M.is_something(fields.EncodingType) then return nil end
	local v6 = M.read_boolean(fields.IsTruncated)
	if v6 == nil and M.is_something(fields.IsTruncated) then return nil end
	local v7 = M.read_number(fields.KeyCount)
	if v7 == nil and M.is_something(fields.KeyCount) then return nil end
	local v8 = M.read_number(fields.MaxKeys)
	if v8 == nil and M.is_something(fields.MaxKeys) then return nil end
	local v9 = M.read_text(fields.Name)
	if v9 == nil and M.is_something(fields.Name) then return nil end
	local v10 = M.read_text(fields.NextContinuationToken)
	if v10 == nil and M.is_something(fields.NextContinuationToken) then return nil end
	local v11 = M.read_text(fields.Prefix)
	if v11 == nil and M.is_something(fields.Prefix) then return nil end
	local v12 = M.read_text(fields.RequestCharged)
	if v12 == nil and M.is_something(fields.RequestCharged) then return nil end
	local v13 = M.read_text(fields.StartAfter)
	if v13 == nil and M.is_something(fields.StartAfter) then return nil end
	return { CommonPrefixes = v1, Contents = v2, ContinuationToken = v3, Delimiter = v4, EncodingType = v5, IsTruncated = v6, KeyCount = v7, MaxKeys = v8, Name = v9, NextContinuationToken = v10, Prefix = v11, RequestCharged = v12, StartAfter = v13 }
end
--: is_function(M.read_ListObjectsV2_gives, { Optional(Json) }, { Optional(ListObjectsV2_gives) })

function M.write_PutObject_gives(value)
	--: is(value, PutObject_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.BucketKeyEnabled
	if v1 ~= nil then fields.BucketKeyEnabled = M.write_boolean(v1) end
	local v2 = value.ChecksumCRC32
	if v2 ~= nil then fields.ChecksumCRC32 = M.write_text(v2) end
	local v3 = value.ChecksumCRC32C
	if v3 ~= nil then fields.ChecksumCRC32C = M.write_text(v3) end
	local v4 = value.ChecksumCRC64NVME
	if v4 ~= nil then fields.ChecksumCRC64NVME = M.write_text(v4) end
	local v5 = value.ChecksumMD5
	if v5 ~= nil then fields.ChecksumMD5 = M.write_text(v5) end
	local v6 = value.ChecksumSHA1
	if v6 ~= nil then fields.ChecksumSHA1 = M.write_text(v6) end
	local v7 = value.ChecksumSHA256
	if v7 ~= nil then fields.ChecksumSHA256 = M.write_text(v7) end
	local v8 = value.ChecksumSHA512
	if v8 ~= nil then fields.ChecksumSHA512 = M.write_text(v8) end
	local v9 = value.ChecksumType
	if v9 ~= nil then fields.ChecksumType = M.write_text(v9) end
	local v10 = value.ChecksumXXHASH128
	if v10 ~= nil then fields.ChecksumXXHASH128 = M.write_text(v10) end
	local v11 = value.ChecksumXXHASH3
	if v11 ~= nil then fields.ChecksumXXHASH3 = M.write_text(v11) end
	local v12 = value.ChecksumXXHASH64
	if v12 ~= nil then fields.ChecksumXXHASH64 = M.write_text(v12) end
	local v13 = value.ETag
	if v13 ~= nil then fields.ETag = M.write_text(v13) end
	local v14 = value.Expiration
	if v14 ~= nil then fields.Expiration = M.write_text(v14) end
	local v15 = value.RequestCharged
	if v15 ~= nil then fields.RequestCharged = M.write_text(v15) end
	local v16 = value.SSECustomerAlgorithm
	if v16 ~= nil then fields.SSECustomerAlgorithm = M.write_text(v16) end
	local v17 = value.SSECustomerKeyMD5
	if v17 ~= nil then fields.SSECustomerKeyMD5 = M.write_text(v17) end
	local v18 = value.SSEKMSEncryptionContext
	if v18 ~= nil then fields.SSEKMSEncryptionContext = M.write_text(v18) end
	local v19 = value.SSEKMSKeyId
	if v19 ~= nil then fields.SSEKMSKeyId = M.write_text(v19) end
	local v20 = value.ServerSideEncryption
	if v20 ~= nil then fields.ServerSideEncryption = M.write_text(v20) end
	local v21 = value.Size
	if v21 ~= nil then fields.Size = M.write_number(v21) end
	local v22 = value.VersionId
	if v22 ~= nil then fields.VersionId = M.write_text(v22) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_PutObject_gives, { PutObject_gives }, { Json })
function M.read_PutObject_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.BucketKeyEnabled)
	if v1 == nil and M.is_something(fields.BucketKeyEnabled) then return nil end
	local v2 = M.read_text(fields.ChecksumCRC32)
	if v2 == nil and M.is_something(fields.ChecksumCRC32) then return nil end
	local v3 = M.read_text(fields.ChecksumCRC32C)
	if v3 == nil and M.is_something(fields.ChecksumCRC32C) then return nil end
	local v4 = M.read_text(fields.ChecksumCRC64NVME)
	if v4 == nil and M.is_something(fields.ChecksumCRC64NVME) then return nil end
	local v5 = M.read_text(fields.ChecksumMD5)
	if v5 == nil and M.is_something(fields.ChecksumMD5) then return nil end
	local v6 = M.read_text(fields.ChecksumSHA1)
	if v6 == nil and M.is_something(fields.ChecksumSHA1) then return nil end
	local v7 = M.read_text(fields.ChecksumSHA256)
	if v7 == nil and M.is_something(fields.ChecksumSHA256) then return nil end
	local v8 = M.read_text(fields.ChecksumSHA512)
	if v8 == nil and M.is_something(fields.ChecksumSHA512) then return nil end
	local v9 = M.read_text(fields.ChecksumType)
	if v9 == nil and M.is_something(fields.ChecksumType) then return nil end
	local v10 = M.read_text(fields.ChecksumXXHASH128)
	if v10 == nil and M.is_something(fields.ChecksumXXHASH128) then return nil end
	local v11 = M.read_text(fields.ChecksumXXHASH3)
	if v11 == nil and M.is_something(fields.ChecksumXXHASH3) then return nil end
	local v12 = M.read_text(fields.ChecksumXXHASH64)
	if v12 == nil and M.is_something(fields.ChecksumXXHASH64) then return nil end
	local v13 = M.read_text(fields.ETag)
	if v13 == nil and M.is_something(fields.ETag) then return nil end
	local v14 = M.read_text(fields.Expiration)
	if v14 == nil and M.is_something(fields.Expiration) then return nil end
	local v15 = M.read_text(fields.RequestCharged)
	if v15 == nil and M.is_something(fields.RequestCharged) then return nil end
	local v16 = M.read_text(fields.SSECustomerAlgorithm)
	if v16 == nil and M.is_something(fields.SSECustomerAlgorithm) then return nil end
	local v17 = M.read_text(fields.SSECustomerKeyMD5)
	if v17 == nil and M.is_something(fields.SSECustomerKeyMD5) then return nil end
	local v18 = M.read_text(fields.SSEKMSEncryptionContext)
	if v18 == nil and M.is_something(fields.SSEKMSEncryptionContext) then return nil end
	local v19 = M.read_text(fields.SSEKMSKeyId)
	if v19 == nil and M.is_something(fields.SSEKMSKeyId) then return nil end
	local v20 = M.read_text(fields.ServerSideEncryption)
	if v20 == nil and M.is_something(fields.ServerSideEncryption) then return nil end
	local v21 = M.read_number(fields.Size)
	if v21 == nil and M.is_something(fields.Size) then return nil end
	local v22 = M.read_text(fields.VersionId)
	if v22 == nil and M.is_something(fields.VersionId) then return nil end
	return { BucketKeyEnabled = v1, ChecksumCRC32 = v2, ChecksumCRC32C = v3, ChecksumCRC64NVME = v4, ChecksumMD5 = v5, ChecksumSHA1 = v6, ChecksumSHA256 = v7, ChecksumSHA512 = v8, ChecksumType = v9, ChecksumXXHASH128 = v10, ChecksumXXHASH3 = v11, ChecksumXXHASH64 = v12, ETag = v13, Expiration = v14, RequestCharged = v15, SSECustomerAlgorithm = v16, SSECustomerKeyMD5 = v17, SSEKMSEncryptionContext = v18, SSEKMSKeyId = v19, ServerSideEncryption = v20, Size = v21, VersionId = v22 }
end
--: is_function(M.read_PutObject_gives, { Optional(Json) }, { Optional(PutObject_gives) })

function M.DeleteObject(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, DeleteObject_takes)
	--: is(done, Function({ Optional(DeleteObject_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.Bucket = M.write_text(arguments.Bucket)
	local v2 = arguments.BypassGovernanceRetention
	if v2 ~= nil then own.BypassGovernanceRetention = M.write_boolean(v2) end
	local v3 = arguments.ExpectedBucketOwner
	if v3 ~= nil then own.ExpectedBucketOwner = M.write_text(v3) end
	local v4 = arguments.IfMatch
	if v4 ~= nil then own.IfMatch = M.write_text(v4) end
	local v5 = arguments.IfMatchLastModifiedTime
	if v5 ~= nil then own.IfMatchLastModifiedTime = M.write_text(v5) end
	local v6 = arguments.IfMatchSize
	if v6 ~= nil then own.IfMatchSize = M.write_number(v6) end
	own.Key = M.write_text(arguments.Key)
	local v8 = arguments.MFA
	if v8 ~= nil then own.MFA = M.write_text(v8) end
	local v9 = arguments.RequestPayer
	if v9 ~= nil then own.RequestPayer = M.write_text(v9) end
	local v10 = arguments.VersionId
	if v10 ~= nil then own.VersionId = M.write_text(v10) end
	return connection.call("DeleteObject", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_DeleteObject_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.DeleteObject, { services.Connection, DeleteObject_takes, Function({ Optional(DeleteObject_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.GetObject(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, GetObject_takes)
	--: is(done, Function({ Optional(GetObject_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.Bucket = M.write_text(arguments.Bucket)
	local v2 = arguments.ChecksumMode
	if v2 ~= nil then own.ChecksumMode = M.write_text(v2) end
	local v3 = arguments.ExpectedBucketOwner
	if v3 ~= nil then own.ExpectedBucketOwner = M.write_text(v3) end
	local v4 = arguments.IfMatch
	if v4 ~= nil then own.IfMatch = M.write_text(v4) end
	local v5 = arguments.IfModifiedSince
	if v5 ~= nil then own.IfModifiedSince = M.write_text(v5) end
	local v6 = arguments.IfNoneMatch
	if v6 ~= nil then own.IfNoneMatch = M.write_text(v6) end
	local v7 = arguments.IfUnmodifiedSince
	if v7 ~= nil then own.IfUnmodifiedSince = M.write_text(v7) end
	own.Key = M.write_text(arguments.Key)
	local v9 = arguments.PartNumber
	if v9 ~= nil then own.PartNumber = M.write_number(v9) end
	local v10 = arguments.Range
	if v10 ~= nil then own.Range = M.write_text(v10) end
	local v11 = arguments.RequestPayer
	if v11 ~= nil then own.RequestPayer = M.write_text(v11) end
	local v12 = arguments.ResponseCacheControl
	if v12 ~= nil then own.ResponseCacheControl = M.write_text(v12) end
	local v13 = arguments.ResponseContentDisposition
	if v13 ~= nil then own.ResponseContentDisposition = M.write_text(v13) end
	local v14 = arguments.ResponseContentEncoding
	if v14 ~= nil then own.ResponseContentEncoding = M.write_text(v14) end
	local v15 = arguments.ResponseContentLanguage
	if v15 ~= nil then own.ResponseContentLanguage = M.write_text(v15) end
	local v16 = arguments.ResponseContentType
	if v16 ~= nil then own.ResponseContentType = M.write_text(v16) end
	local v17 = arguments.ResponseExpires
	if v17 ~= nil then own.ResponseExpires = M.write_text(v17) end
	local v18 = arguments.SSECustomerAlgorithm
	if v18 ~= nil then own.SSECustomerAlgorithm = M.write_text(v18) end
	local v19 = arguments.SSECustomerKey
	if v19 ~= nil then own.SSECustomerKey = M.write_text(v19) end
	local v20 = arguments.SSECustomerKeyMD5
	if v20 ~= nil then own.SSECustomerKeyMD5 = M.write_text(v20) end
	local v21 = arguments.VersionId
	if v21 ~= nil then own.VersionId = M.write_text(v21) end
	return connection.call("GetObject", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_GetObject_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.GetObject, { services.Connection, GetObject_takes, Function({ Optional(GetObject_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.HeadObject(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, HeadObject_takes)
	--: is(done, Function({ Optional(HeadObject_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.Bucket = M.write_text(arguments.Bucket)
	local v2 = arguments.ChecksumMode
	if v2 ~= nil then own.ChecksumMode = M.write_text(v2) end
	local v3 = arguments.ExpectedBucketOwner
	if v3 ~= nil then own.ExpectedBucketOwner = M.write_text(v3) end
	local v4 = arguments.IfMatch
	if v4 ~= nil then own.IfMatch = M.write_text(v4) end
	local v5 = arguments.IfModifiedSince
	if v5 ~= nil then own.IfModifiedSince = M.write_text(v5) end
	local v6 = arguments.IfNoneMatch
	if v6 ~= nil then own.IfNoneMatch = M.write_text(v6) end
	local v7 = arguments.IfUnmodifiedSince
	if v7 ~= nil then own.IfUnmodifiedSince = M.write_text(v7) end
	own.Key = M.write_text(arguments.Key)
	local v9 = arguments.PartNumber
	if v9 ~= nil then own.PartNumber = M.write_number(v9) end
	local v10 = arguments.Range
	if v10 ~= nil then own.Range = M.write_text(v10) end
	local v11 = arguments.RequestPayer
	if v11 ~= nil then own.RequestPayer = M.write_text(v11) end
	local v12 = arguments.ResponseCacheControl
	if v12 ~= nil then own.ResponseCacheControl = M.write_text(v12) end
	local v13 = arguments.ResponseContentDisposition
	if v13 ~= nil then own.ResponseContentDisposition = M.write_text(v13) end
	local v14 = arguments.ResponseContentEncoding
	if v14 ~= nil then own.ResponseContentEncoding = M.write_text(v14) end
	local v15 = arguments.ResponseContentLanguage
	if v15 ~= nil then own.ResponseContentLanguage = M.write_text(v15) end
	local v16 = arguments.ResponseContentType
	if v16 ~= nil then own.ResponseContentType = M.write_text(v16) end
	local v17 = arguments.ResponseExpires
	if v17 ~= nil then own.ResponseExpires = M.write_text(v17) end
	local v18 = arguments.SSECustomerAlgorithm
	if v18 ~= nil then own.SSECustomerAlgorithm = M.write_text(v18) end
	local v19 = arguments.SSECustomerKey
	if v19 ~= nil then own.SSECustomerKey = M.write_text(v19) end
	local v20 = arguments.SSECustomerKeyMD5
	if v20 ~= nil then own.SSECustomerKeyMD5 = M.write_text(v20) end
	local v21 = arguments.VersionId
	if v21 ~= nil then own.VersionId = M.write_text(v21) end
	return connection.call("HeadObject", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_HeadObject_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.HeadObject, { services.Connection, HeadObject_takes, Function({ Optional(HeadObject_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.ListObjectsV2(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, ListObjectsV2_takes)
	--: is(done, Function({ Optional(ListObjectsV2_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.Bucket = M.write_text(arguments.Bucket)
	local v2 = arguments.ContinuationToken
	if v2 ~= nil then own.ContinuationToken = M.write_text(v2) end
	local v3 = arguments.Delimiter
	if v3 ~= nil then own.Delimiter = M.write_text(v3) end
	local v4 = arguments.EncodingType
	if v4 ~= nil then own.EncodingType = M.write_text(v4) end
	local v5 = arguments.ExpectedBucketOwner
	if v5 ~= nil then own.ExpectedBucketOwner = M.write_text(v5) end
	local v6 = arguments.FetchOwner
	if v6 ~= nil then own.FetchOwner = M.write_boolean(v6) end
	local v7 = arguments.MaxKeys
	if v7 ~= nil then own.MaxKeys = M.write_number(v7) end
	local v8 = arguments.OptionalObjectAttributes
	if v8 ~= nil then own.OptionalObjectAttributes = M.write_List_of_text(v8) end
	local v9 = arguments.Prefix
	if v9 ~= nil then own.Prefix = M.write_text(v9) end
	local v10 = arguments.RequestPayer
	if v10 ~= nil then own.RequestPayer = M.write_text(v10) end
	local v11 = arguments.StartAfter
	if v11 ~= nil then own.StartAfter = M.write_text(v11) end
	return connection.call("ListObjectsV2", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_ListObjectsV2_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.ListObjectsV2, { services.Connection, ListObjectsV2_takes, Function({ Optional(ListObjectsV2_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.PutObject(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, PutObject_takes)
	--: is(done, Function({ Optional(PutObject_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.ACL
	if v1 ~= nil then own.ACL = M.write_text(v1) end
	local v2 = arguments.Body
	if v2 ~= nil then own.Body = M.write_text(v2) end
	own.Bucket = M.write_text(arguments.Bucket)
	local v4 = arguments.BucketKeyEnabled
	if v4 ~= nil then own.BucketKeyEnabled = M.write_boolean(v4) end
	local v5 = arguments.CacheControl
	if v5 ~= nil then own.CacheControl = M.write_text(v5) end
	local v6 = arguments.ChecksumAlgorithm
	if v6 ~= nil then own.ChecksumAlgorithm = M.write_text(v6) end
	local v7 = arguments.ChecksumCRC32
	if v7 ~= nil then own.ChecksumCRC32 = M.write_text(v7) end
	local v8 = arguments.ChecksumCRC32C
	if v8 ~= nil then own.ChecksumCRC32C = M.write_text(v8) end
	local v9 = arguments.ChecksumCRC64NVME
	if v9 ~= nil then own.ChecksumCRC64NVME = M.write_text(v9) end
	local v10 = arguments.ChecksumMD5
	if v10 ~= nil then own.ChecksumMD5 = M.write_text(v10) end
	local v11 = arguments.ChecksumSHA1
	if v11 ~= nil then own.ChecksumSHA1 = M.write_text(v11) end
	local v12 = arguments.ChecksumSHA256
	if v12 ~= nil then own.ChecksumSHA256 = M.write_text(v12) end
	local v13 = arguments.ChecksumSHA512
	if v13 ~= nil then own.ChecksumSHA512 = M.write_text(v13) end
	local v14 = arguments.ChecksumXXHASH128
	if v14 ~= nil then own.ChecksumXXHASH128 = M.write_text(v14) end
	local v15 = arguments.ChecksumXXHASH3
	if v15 ~= nil then own.ChecksumXXHASH3 = M.write_text(v15) end
	local v16 = arguments.ChecksumXXHASH64
	if v16 ~= nil then own.ChecksumXXHASH64 = M.write_text(v16) end
	local v17 = arguments.ContentDisposition
	if v17 ~= nil then own.ContentDisposition = M.write_text(v17) end
	local v18 = arguments.ContentEncoding
	if v18 ~= nil then own.ContentEncoding = M.write_text(v18) end
	local v19 = arguments.ContentLanguage
	if v19 ~= nil then own.ContentLanguage = M.write_text(v19) end
	local v20 = arguments.ContentLength
	if v20 ~= nil then own.ContentLength = M.write_number(v20) end
	local v21 = arguments.ContentMD5
	if v21 ~= nil then own.ContentMD5 = M.write_text(v21) end
	local v22 = arguments.ContentType
	if v22 ~= nil then own.ContentType = M.write_text(v22) end
	local v23 = arguments.ExpectedBucketOwner
	if v23 ~= nil then own.ExpectedBucketOwner = M.write_text(v23) end
	local v24 = arguments.Expires
	if v24 ~= nil then own.Expires = M.write_text(v24) end
	local v25 = arguments.GrantFullControl
	if v25 ~= nil then own.GrantFullControl = M.write_text(v25) end
	local v26 = arguments.GrantRead
	if v26 ~= nil then own.GrantRead = M.write_text(v26) end
	local v27 = arguments.GrantReadACP
	if v27 ~= nil then own.GrantReadACP = M.write_text(v27) end
	local v28 = arguments.GrantWriteACP
	if v28 ~= nil then own.GrantWriteACP = M.write_text(v28) end
	local v29 = arguments.IfMatch
	if v29 ~= nil then own.IfMatch = M.write_text(v29) end
	local v30 = arguments.IfNoneMatch
	if v30 ~= nil then own.IfNoneMatch = M.write_text(v30) end
	own.Key = M.write_text(arguments.Key)
	local v32 = arguments.Metadata
	if v32 ~= nil then own.Metadata = M.write_Map_of_text(v32) end
	local v33 = arguments.ObjectLockEventHold
	if v33 ~= nil then own.ObjectLockEventHold = M.write_text(v33) end
	local v34 = arguments.ObjectLockEventHoldDurationDays
	if v34 ~= nil then own.ObjectLockEventHoldDurationDays = M.write_number(v34) end
	local v35 = arguments.ObjectLockEventHoldDurationYears
	if v35 ~= nil then own.ObjectLockEventHoldDurationYears = M.write_number(v35) end
	local v36 = arguments.ObjectLockLegalHoldStatus
	if v36 ~= nil then own.ObjectLockLegalHoldStatus = M.write_text(v36) end
	local v37 = arguments.ObjectLockMode
	if v37 ~= nil then own.ObjectLockMode = M.write_text(v37) end
	local v38 = arguments.ObjectLockRetainUntilDate
	if v38 ~= nil then own.ObjectLockRetainUntilDate = M.write_text(v38) end
	local v39 = arguments.RequestPayer
	if v39 ~= nil then own.RequestPayer = M.write_text(v39) end
	local v40 = arguments.SSECustomerAlgorithm
	if v40 ~= nil then own.SSECustomerAlgorithm = M.write_text(v40) end
	local v41 = arguments.SSECustomerKey
	if v41 ~= nil then own.SSECustomerKey = M.write_text(v41) end
	local v42 = arguments.SSECustomerKeyMD5
	if v42 ~= nil then own.SSECustomerKeyMD5 = M.write_text(v42) end
	local v43 = arguments.SSEKMSEncryptionContext
	if v43 ~= nil then own.SSEKMSEncryptionContext = M.write_text(v43) end
	local v44 = arguments.SSEKMSKeyId
	if v44 ~= nil then own.SSEKMSKeyId = M.write_text(v44) end
	local v45 = arguments.ServerSideEncryption
	if v45 ~= nil then own.ServerSideEncryption = M.write_text(v45) end
	local v46 = arguments.StorageClass
	if v46 ~= nil then own.StorageClass = M.write_text(v46) end
	local v47 = arguments.Tagging
	if v47 ~= nil then own.Tagging = M.write_text(v47) end
	local v48 = arguments.WebsiteRedirectLocation
	if v48 ~= nil then own.WebsiteRedirectLocation = M.write_text(v48) end
	local v49 = arguments.WriteOffsetBytes
	if v49 ~= nil then own.WriteOffsetBytes = M.write_number(v49) end
	return connection.call("PutObject", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_PutObject_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.PutObject, { services.Connection, PutObject_takes, Function({ Optional(PutObject_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

return M
