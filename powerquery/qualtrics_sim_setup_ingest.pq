// SD-17: Qualtrics "Sim Setup Info" ingest + transform.
// Some month sheets (e.g. April 25) have 17 extra Qualtrics metadata columns,
// so columns are matched by header name, not position.
// SchemaRenameMap and FinalColumnOrder are placeholders until SD-16 is final.

let

    // TODO: make SourceFilePath a parameter.
    SourceFilePath = "C:\Data\MFNSC\Qualtrics_RAW_Data.xlsx",
    Source = Excel.Workbook(File.Contents(SourceFilePath), null, true),

    SheetsOnly = Table.SelectRows(Source, each [Item] <> null and [Kind] = "Sheet"),

    PromoteEachSheet = Table.AddColumn(SheetsOnly, "PromotedData", each
        Table.PromoteHeaders([Data], [PromoteAllScalars = true])
    ),

    // Future months exist as header-only sheets.
    NonEmptySheetsOnly = Table.SelectRows(PromoteEachSheet, each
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
        {"Enter the date of the simulation", "SessionDate"},
        {"Simulation Branch", "SimulationBranch"},
        {"Operator/Sim Tech (Selected Choice / Other)", "OperatorSimTech"},
        {"Start time of pre-brief/session", "SessionStartTime"},
        {"Scheduled total length of session in center, incl. pre-brief/sim/debrief (Hours)", "ScheduledHours"},
        {"Simulation Room Number", "SimulationRoomNumber"},
        {"Manikin Used", "ManikinUsed"},
        {"Number of Participants", "NumberOfParticipants"},
        {"Department (Selected Choice / Other)", "Department"},
        {"Nursing Course Number (Selected Choice / OTHER)", "NursingCourseNumber"},
        {"Learner Types (Selected Choice / Other)", "LearnerTypes"}
    },

    KeepColumns = List.Transform(SchemaRenameMap, each _{0}),

    TransformSheet = (sheetName as text, tbl as table) as table =>
        let
            presentColumns = Table.ColumnNames(tbl),

            metadataColumnsPresent = List.Intersect({presentColumns, QualtricsMetadataColumns}),
            withoutMetadata = Table.RemoveColumns(tbl, metadataColumnsPresent, MissingField.Ignore),

            // UseNull keeps columns aligned in Table.Combine when a month is missing a question.
            surveyColumnsOnly = Table.SelectColumns(withoutMetadata, KeepColumns, MissingField.UseNull),

            tagged = Table.AddColumn(surveyColumnsOnly, "Source Month", each sheetName, type text)
        in
            tagged,

    TransformedSheets = Table.AddColumn(NonEmptySheetsOnly, "TransformedData", each
        TransformSheet([Name], [PromotedData])
    ),

    AllMonthsCombined = Table.Combine(TransformedSheets[TransformedData]),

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
