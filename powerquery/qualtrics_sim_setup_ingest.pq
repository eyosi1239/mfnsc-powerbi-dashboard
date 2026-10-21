// SD-17: Qualtrics "Sim Setup Info" ingest + transform.
// Some monthly CSVs (e.g. April 25) have 17 extra Qualtrics metadata columns,
// so columns are matched by header name, not position.
// SchemaRenameMap and FinalColumnOrder are placeholders until SD-16 is final.

let

    SiteUrl = "https://mnscu-my.sharepoint.com/personal/hj5513iy_go_minnstate_edu",
    FolderPath = "https://mnscu-my.sharepoint.com/personal/hj5513iy_go_minnstate_edu/Documents/Sim Dashboard/Sim Data Exports Test/Qualtrics Export/",

    SharePointFiles = SharePoint.Files(SiteUrl, [ApiVersion = 15]),

    QualtricsFiles = Table.SelectRows(SharePointFiles, each
        Text.StartsWith([Name], "Qualtrics RAW Data", Comparer.OrdinalIgnoreCase)
        and List.Contains({".csv", ".xlsx"}, Text.Lower([Extension]))
        and Text.Contains([Folder Path], "Qualtrics Export", Comparer.OrdinalIgnoreCase)
),

PromoteEachFile = Table.AddColumn(QualtricsFiles, "PromotedData", each
    if Text.Lower([Extension]) = ".xlsx" then
        Excel.Workbook([Content], true){0}[Data]
    else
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
        {"Scheduled total length of session in center, including pre-brief, simulation, and debrief (hours): - Hours", "ScheduledHours"},
        {"Simulation Room Number:", "SimulationRoomNumber"},
        {"Manikin Used", "ManikinUsed"},
        {"Number of Participants:", "NumberOfParticipants"},
        {"Department - Selected Choice", "Department"},
        {"Nursing Course Number - Selected Choice", "NursingCourseNumber"},
        {"Learner Types: - Selected Choice", "LearnerTypes"}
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

    TypedNumberOfParticipants = Table.TransformColumns(
        Renamed,
        {"NumberOfParticipants", each try Number.From(_) otherwise null, type nullable number}
    ),

    TypedScheduledHours = Table.TransformColumns(
        TypedNumberOfParticipants,
        {"ScheduledHours", each try Number.From(_) otherwise null, type nullable number}
    ),

    TypedSessionDate = Table.TransformColumns(
        TypedScheduledHours,
        {"SessionDate", each try Date.From(_) otherwise null, type nullable date}
    ),

    TextColumnsTrimmedAndNulled = Table.TransformColumns(
        TypedSessionDate,
        {
            {"SimulationBranch", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"OperatorSimTech", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"SimulationRoomNumber", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"ManikinUsed", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"Department", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"NursingCourseNumber", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"LearnerTypes", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text}
        }
    ),

    // Drops the hand-added subtotal rows at the bottom of Feb/Mar (no date or session details).
    // Real sessions with an unreadable date are kept and show up with a blank DateKey.
    SessionRowsOnly = Table.SelectRows(TextColumnsTrimmedAndNulled, each not (
        [SessionDate] = null and [SimulationBranch] = null and [OperatorSimTech] = null
        and [Department] = null and [NursingCourseNumber] = null
    )),

    AddDateKey = Table.AddColumn(SessionRowsOnly, "DateKey", each
        if [SessionDate] = null then null else Date.ToText([SessionDate], "yyyyMMdd"),
        type nullable text
    ),

    FinalColumnOrder = {
        "DateKey", "SessionDate", "Source Month", "SimulationBranch", "OperatorSimTech",
        "SessionStartTime", "ScheduledHours", "SimulationRoomNumber", "ManikinUsed",
        "NumberOfParticipants", "Department", "NursingCourseNumber", "LearnerTypes"
    },

    FinalOutput = Table.ReorderColumns(AddDateKey, FinalColumnOrder)

in
    FinalOutput
