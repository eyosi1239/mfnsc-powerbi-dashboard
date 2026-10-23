// SD-17: Qualtrics "Sim Setup Info" ingest + transform.
// Some monthly CSVs (e.g. April 25) have 17 extra Qualtrics metadata columns,
// so columns are matched by header name, not position.
// SchemaRenameMap and FinalColumnOrder are placeholders until SD-16 is final.

let
    // Local Path for data Qualtrics data source. This is a temporary workaround until sharepoint is set up and verified to work with PowerBI.
    SourceFolderPath = "C:\Users\nils_\OneDrive\Desktop\Sim Data Exports Test\Qualtrics Export",
    Source = Folder.Files(SourceFolderPath),

    QualtricsFiles = Table.SelectRows(Source, each
        Text.StartsWith([Name], "Qualtrics RAW Data", Comparer.OrdinalIgnoreCase)
        and Text.Lower([Extension]) = ".csv"
    ),

    PromoteEachFile = Table.AddColumn(QualtricsFiles, "PromotedData", each
        Table.PromoteHeaders(
            Csv.Document([Content], [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]),
            [PromoteAllScalars = true]
        )
    ),

    // "Qualtrics RAW Data(Mar 25).csv" -> "Mar 25".
    WithMonth = Table.AddColumn(PromoteEachFile, "MonthLabel", each
        Text.BetweenDelimiters([Name], "(", ")"), type text
    ),

    // Skip header-only monthly exports.
    NonEmptyFilesOnly = Table.SelectRows(WithMonth, each
        Table.RowCount([PromotedData]) > 0
    ),

    QualtricsMetadataColumns = {
        "Start Date", "End Date", "Response Type", "IP Address", "Progress",
        "Duration (in seconds)", "Finished", "Recorded Date", "Response ID",
        "Recipient Last Name", "Recipient First Name", "Recipient Email",
        "External Data Reference", "Location Latitude", "Location Longitude",
        "Distribution Channel", "User Language"
    },

    SchemaRenameMap = {
        {"Enter the date of the simulation:", "SessionDate"},
        {"Simulation Branch", "SimulationBranch"},
        {"Operator/Sim Tech: - Selected Choice", "OperatorSimTech"},
        {"Start time of pre-brief/session.", "SessionStartTime"},
        {"Scheduled total length of session in center, including pre-brief, simulation, and debrief (hours): - Hours", "DurationHours"},
        {"Simulation Room Number:", "RoomNumber"},
        {"Manikin Used", "ManikinUsed"},
        {"Number of Participants:", "ParticipantCount"},
        {"Department - Selected Choice", "Department"},
        {"Nursing Course Number - Selected Choice", "CourseNumber"},
        {"Learner Types: - Selected Choice", "LearnerType"}
    },

    KeepColumns = List.Transform(SchemaRenameMap, each _{0}),

    TransformFile = (monthLabel as text, tbl as table) as table =>
        let
            presentColumns = Table.ColumnNames(tbl),

            metadataColumnsPresent = List.Intersect({presentColumns, QualtricsMetadataColumns}),
            withoutMetadata = Table.RemoveColumns(tbl, metadataColumnsPresent, MissingField.Ignore),

            // UseNull keeps columns aligned in Table.Combine when a month is missing a question.
            surveyColumnsOnly = Table.SelectColumns(withoutMetadata, KeepColumns, MissingField.UseNull),

            tagged = Table.AddColumn(surveyColumnsOnly, "Source Month", each monthLabel, type text)
        in
            tagged,

    TransformedFiles = Table.AddColumn(NonEmptyFilesOnly, "TransformedData", each
        TransformFile([MonthLabel], [PromotedData])
    ),

    AllMonthsCombined = Table.Combine(TransformedFiles[TransformedData], KeepColumns & {"Source Month"}),

    Renamed = Table.RenameColumns(AllMonthsCombined, SchemaRenameMap, MissingField.Ignore),

    TypedParticipantCount = Table.TransformColumns(
        Renamed,
        {"ParticipantCount", each try Number.From(_) otherwise null, type nullable number}
    ),

    TypedDurationHours = Table.TransformColumns(
        TypedParticipantCount,
        {"DurationHours", each try Number.From(_) otherwise null, type nullable number}
    ),

    TypedSessionDate = Table.TransformColumns(
        TypedDurationHours,
        {"SessionDate", each try Date.From(_) otherwise null, type nullable date}
    ),

    TextColumnsTrimmedAndNulled = Table.TransformColumns(
        TypedSessionDate,
        {
            {"SimulationBranch", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"OperatorSimTech", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"RoomNumber", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"ManikinUsed", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"Department", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"CourseNumber", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"LearnerType", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text}
        }
    ),

    // Drops any phantom rows that are completely empty.
    // Real sessions with an unreadable date are kept and show up with a blank DateKey.
    SessionRowsOnly = Table.SelectRows(TextColumnsTrimmedAndNulled, each not (
        [SessionDate] = null and [SimulationBranch] = null and [OperatorSimTech] = null
        and [Department] = null and [CourseNumber] = null
    )),

    // Fallback ID for rows with no Qualtrics Response ID (e.g. Feb/Mar sheets).
    // Hashes the session's identifying fields into a short code. Not cryptographic.
    ToKeyText = (v as any) as text => if v = null then "" else Text.From(v),

    SimpleHash = (s as text) as number =>
        List.Accumulate(
            Text.ToList(s), 5381,
            (h, c) => Number.Mod(h * 33 + Character.ToNumber(c), 4294967296)
        ),

    WithHashKey = Table.AddColumn(SessionRowsOnly, "HashKey", each
        Number.ToText(
            SimpleHash(
                Text.Combine(List.Transform(
                    {[Source Month], [SessionDate], [SessionStartTime], [RoomNumber], [OperatorSimTech],
                     [ManikinUsed], [Department], [CourseNumber], [ParticipantCount]},
                    ToKeyText
                ), "|")
            ),
            "X8"
        ), type text
    ),

    // Numbers identical rows 1, 2, 3... within each hash so IDs can never collide.
    WithOccurrence = Table.Combine(
        Table.Group(WithHashKey, {"HashKey"}, {{"G", each
            Table.AddIndexColumn(_, "Occurrence", 1, 1, Int64.Type), type table}})[G]
    ),

    FilledRecordId = Table.AddColumn(WithOccurrence, "SourceRecordIdFinal", each
        if [SourceRecordId] <> null then [SourceRecordId]
        else "H_" & [HashKey] & "-" & Text.From([Occurrence]),
        type text
    ),

    RecordIdCleanup = Table.RenameColumns(
        Table.RemoveColumns(FilledRecordId, {"SourceRecordId", "HashKey", "Occurrence"}),
        {{"SourceRecordIdFinal", "SourceRecordId"}}
    ),

    AddSourceSystem = Table.AddColumn(SessionRowsOnly, "SourceSystem", each "Qualtrics", type text),

    AddDateKey = Table.AddColumn(AddSourceSystem, "DateKey", each
        if [SessionDate] = null then null
        else Number.From(Date.ToText([SessionDate], "yyyyMMdd")),
        Int64.Type
    ),

    FinalColumnOrder = {
        "SourceSystem", "DateKey", "SessionDate", "Source Month", "SimulationBranch", "OperatorSimTech",
        "SessionStartTime", "DurationHours", "RoomNumber", "ManikinUsed",
        "ParticipantCount", "Department", "CourseNumber", "LearnerType"
    },

    FinalOutput = Table.ReorderColumns(AddDateKey, FinalColumnOrder)

in
    FinalOutput