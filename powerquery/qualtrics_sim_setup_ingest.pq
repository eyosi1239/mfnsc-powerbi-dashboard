// SD-17: Qualtrics "Sim Setup Info" ingest + transform.
// Some monthly exports (e.g. April 25) have 17 extra Qualtrics metadata columns,
// so columns are matched by header name, not position.
// Handles both .csv (one file per month) and .xlsx (one sheet per month).
// SchemaRenameMap and FinalColumnOrder are placeholders until SD-16 is final.

let
    // SharePoint source. Swap for Folder.Files(<local path>) when testing locally.
    SiteUrl = "https://mnscu-my.sharepoint.com/personal/hj5513iy_go_minnstate_edu",

    SharePointFiles = SharePoint.Files(SiteUrl, [ApiVersion = 15]),

    QualtricsFiles = Table.SelectRows(SharePointFiles, each
        Text.StartsWith([Name], "Qualtrics RAW Data", Comparer.OrdinalIgnoreCase)
        and List.Contains({".csv", ".xlsx"}, Text.Lower([Extension]))
        and Text.Contains([Folder Path], "Qualtrics Export", Comparer.OrdinalIgnoreCase)
    ),

    // One row per month: each sheet in an .xlsx, or the single table in a .csv.
    ReadEachFile = Table.AddColumn(QualtricsFiles, "Sheets", each
        if Text.Lower([Extension]) = ".xlsx" then
            let
                wb = Excel.Workbook([Content], true),
                sheets = Table.SelectRows(wb, each
                    [Kind] = "Sheet" and not Text.StartsWith([Name], "Query", Comparer.OrdinalIgnoreCase))
            in
                Table.RenameColumns(
                    Table.SelectColumns(sheets, {"Name", "Data"}),
                    {{"Name", "MonthLabel"}, {"Data", "PromotedData"}})
        else
            // "Qualtrics RAW Data(Mar 25).csv" -> "Mar 25".
            #table(
                {"MonthLabel", "PromotedData"},
                {{
                    Text.BetweenDelimiters([Name], "(", ")"),
                    Table.PromoteHeaders(
                        Csv.Document([Content], [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]),
                        [PromoteAllScalars = true])
                }}
            )
    ),

    WithMonth = Table.ExpandTableColumn(
        Table.SelectColumns(ReadEachFile, {"Sheets"}),
        "Sheets", {"MonthLabel", "PromotedData"}
    ),

    // Skip header-only monthly exports (e.g. empty sheets).
    NonEmptyFilesOnly = Table.SelectRows(WithMonth, each
        Table.RowCount([PromotedData]) > 0
    ),

    // "Response ID" is intentionally NOT listed here: it becomes SourceRecordId.
    QualtricsMetadataColumns = {
        "Start Date", "End Date", "Response Type", "IP Address", "Progress",
        "Duration (in seconds)", "Finished", "Recorded Date",
        "Recipient Last Name", "Recipient First Name", "Recipient Email",
        "External Data Reference", "Location Latitude", "Location Longitude",
        "Distribution Channel", "User Language"
    },

    SchemaRenameMap = {
        {"Response ID", "SourceRecordId"},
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

            // UseNull keeps columns aligned in Table.Combine when a month is missing a question
            // (e.g. Feb/Mar sheets have no Response ID column).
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

    // "en-US" pins month/day order so text dates like 02/17/25 parse the same on any machine.
    TypedSessionDate = Table.TransformColumns(
        TypedDurationHours,
        {"SessionDate", each try Date.From(_, "en-US") otherwise null, type nullable date}
    ),

    TextColumnsTrimmedAndNulled = Table.TransformColumns(
        TypedSessionDate,
        {
            {"SourceRecordId", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"SimulationBranch", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"OperatorSimTech", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"RoomNumber", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"ManikinUsed", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"Department", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"CourseNumber", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"LearnerType", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text}
        }
    ),

    // Drops empty or hand-added summary rows (e.g. subtotals at the bottom of Feb/Mar)
    // that have no date or session details. Real sessions with an unreadable date
    // are kept and show up with a blank DateKey.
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

    // Real Response IDs win; only rows without one get a generated "H_" ID.
    FilledRecordId = Table.AddColumn(WithOccurrence, "SourceRecordIdFinal", each
        if [SourceRecordId] <> null then [SourceRecordId]
        else "H_" & [HashKey] & "-" & Text.From([Occurrence]),
        type text
    ),

    RecordIdCleanup = Table.RenameColumns(
        Table.RemoveColumns(FilledRecordId, {"SourceRecordId", "HashKey", "Occurrence"}),
        {{"SourceRecordIdFinal", "SourceRecordId"}}
    ),

    AddSourceSystem = Table.AddColumn(RecordIdCleanup, "SourceSystem", each "Qualtrics", type text),

    AddDateKey = Table.AddColumn(AddSourceSystem, "DateKey", each
        if [SessionDate] = null then null
        else Number.From(Date.ToText([SessionDate], "yyyyMMdd")),
        Int64.Type
    ),

    FinalColumnOrder = {
        "SourceSystem", "SourceRecordId", "DateKey", "SessionDate", "Source Month",
        "SimulationBranch", "OperatorSimTech", "SessionStartTime", "DurationHours",
        "RoomNumber", "ManikinUsed", "ParticipantCount", "Department", "CourseNumber", "LearnerType"
    },

    FinalOutput = Table.ReorderColumns(AddDateKey, FinalColumnOrder)

in
    FinalOutput