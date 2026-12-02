// Direct raw SharePoint exports; provenance preserved; explicit US source date parsing.
// SD-17: Qualtrics "Sim Setup Info" ingest + transform.
// Only direct CSV exports are accepted. Header normalization lives in ReadQualtricsExport.
// Unfinished responses remain available; completion metadata reaches FactActivity.

let

    Source = SourceFiles,

    QualtricsFiles = Table.SelectRows(Source, each
        [InputSource] = "Qualtrics"
        and Text.Lower([Extension]) = ".csv"
    ),

    PromoteEachFile = Table.AddColumn(QualtricsFiles, "PromotedData", each
        ReadQualtricsExport([Content], [Name])
    ),

    // Legacy provenance label only, not the response period of a cumulative export.
    WithMonth = Table.AddColumn(PromoteEachFile, "MonthLabel", each
        try Text.BetweenDelimiters([Name], "(", ")") otherwise [Name], type text
    ),

    // Skip header-only monthly exports.
    NonEmptyFilesOnly = Table.SelectRows(WithMonth, each
        Table.RowCount([PromotedData]) > 0
    ),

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

    KeepColumns = List.Transform(SchemaRenameMap, each _{0}) & {"Athletic Training Cases - Selected Choice"},
    SurveyColumns = {"SurveyFinished", "SurveyProgressPercent", "SurveyResponseType",
        "SurveyCompletionStatus", "IsUnfinishedSurvey", "IsSurveyPreview"},

    TransformFile = (monthLabel as text, fileName as text, tbl as table) as table =>
        let
            required = {"Enter the date of the simulation:",
                "Scheduled total length of session in center, including pre-brief, simulation, and debrief (hours): - Hours",
                "Number of Participants:", "Department - Selected Choice"},
            checked = if Table.HasColumns(tbl, required) then tbl
                else error Error.Record("Qualtrics headers changed",
                    "This CSV is missing required survey questions. Upload the expected session export, then refresh.", [File = fileName]),
            indexed = Table.AddIndexColumn(checked, "SourceRowNumber", 1, 1, Int64.Type),
            identified = Table.AddColumn(indexed, "SourceRecordId", each
                let rid = Record.FieldOrDefault(_, "Response ID", null)
                in if rid = null or Text.Trim(rid) = ""
                    then error Error.Record("Missing Qualtrics response ID",
                        "A direct-export response has no Response ID. Review or replace the export.", [File = fileName, Row = [SourceRowNumber]])
                    else "response|" & Text.Trim(rid), type text),
            // Optional questions can be absent. Completion fields were validated by the reader.
            surveyColumnsOnly = Table.SelectColumns(identified, KeepColumns & SurveyColumns & {"SourceRecordId"}, MissingField.UseNull),
            signature = Table.AddColumn(surveyColumnsOnly, "RowSignature", each
                Text.FromBinary(Json.FromValue(Record.ToList(Record.SelectFields(_, KeepColumns)))), type text),
            provenance = Table.AddColumn(signature, "SourceFile", each fileName, type text),
            tagged = Table.AddColumn(provenance, "Source Month", each monthLabel, type text)
        in
            tagged,

    TransformedFiles = Table.AddColumn(NonEmptyFilesOnly, "TransformedData", each
        TransformFile([MonthLabel], [Name], [PromotedData])
    ),

    AllMonthsCombined = Table.Combine(TransformedFiles[TransformedData], KeepColumns & SurveyColumns & {"SourceRecordId", "RowSignature", "SourceFile", "Source Month"}),

    Renamed = Table.RenameColumns(AllMonthsCombined, SchemaRenameMap, MissingField.Ignore),

    TypedNumberOfParticipants = Table.TransformColumns(
        Renamed,
        {"NumberOfParticipants", each try Number.From(_, "en-US") otherwise null, type nullable number}
    ),

    TypedScheduledHours = Table.TransformColumns(
        TypedNumberOfParticipants,
        {"ScheduledHours", each try Number.From(_, "en-US") otherwise null, type nullable number}
    ),

    TypedSessionDate = Table.TransformColumns(
        TypedScheduledHours,
        {"SessionDate", each try Date.From(_, "en-US") otherwise null, type nullable date}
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

    // Direct exports contain responses, not spreadsheet subtotals. Preserve unfinished
    // responses even when all session descriptors are missing.
    SessionRowsOnly = TextColumnsTrimmedAndNulled,

    ResponseIds = Table.SelectRows(SessionRowsOnly, each Text.StartsWith([SourceRecordId], "response|")),
    DuplicateResponses = Table.SelectRows(Table.Group(ResponseIds, {"SourceRecordId"}, {
        {"Rows", each Table.RowCount(_), Int64.Type}, {"Files", each List.Distinct([SourceFile]), type list}
    }), each [Rows] > 1),
    DuplicateContent = Table.SelectRows(Table.Group(SessionRowsOnly, {"RowSignature"}, {
        {"Files", each List.Distinct([SourceFile]), type list}
    }), each List.Count([Files]) > 1),
    OverlapFiles = List.Sort(List.Distinct(List.Combine(DuplicateResponses[Files] & DuplicateContent[Files]))),
    CheckedSessions = if Table.IsEmpty(SessionRowsOnly) then
        error "No Qualtrics sessions found. Upload a populated session export to raw/Qualtrics, then refresh."
        else if not List.IsEmpty(OverlapFiles) then
            error Error.Record("Possible overlapping Qualtrics exports",
                "Repeated response IDs or identical session records were found. Move superseded exports to archive outside raw/Qualtrics, or review the source records if both sessions are genuine, then refresh.",
                [Files = Text.Combine(OverlapFiles, ", ")])
        else SessionRowsOnly,
    AddDateKey = Table.AddColumn(CheckedSessions, "DateKey", each
        if [SessionDate] = null then null else Date.ToText([SessionDate], "yyyyMMdd"),
        type nullable text
    ),

    FinalColumnOrder = {
        "DateKey", "SessionDate", "Source Month", "SimulationBranch", "OperatorSimTech",
        "SessionStartTime", "ScheduledHours", "SimulationRoomNumber", "ManikinUsed",
        "NumberOfParticipants", "Department", "NursingCourseNumber", "LearnerTypes", "SourceRecordId", "Athletic Training Cases - Selected Choice", "SourceFile",
        "SurveyFinished", "SurveyProgressPercent", "SurveyResponseType", "SurveyCompletionStatus", "IsUnfinishedSurvey", "IsSurveyPreview"
    },

    FinalOutput = Table.SelectColumns(AddDateKey, FinalColumnOrder)

in
    FinalOutput
