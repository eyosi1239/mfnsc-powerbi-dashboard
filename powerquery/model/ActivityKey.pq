// Hex preserves case-sensitive source identity in Power BI's case-insensitive model.
// Keep SourceRecordId and BookingId separately for traceability; this is not encryption.
(source as text, sourceRecordId as text) as text =>
    source & "|" & Text.Upper(Binary.ToText(Text.ToBinary(sourceRecordId, TextEncoding.Utf8), BinaryEncoding.Hex))
