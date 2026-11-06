// Direct raw SharePoint export; normalized email is the learner key, with no hashing.
// SD-18: UbiSim "sessions-done" export ingest + transform.
// Validation evidence only. One row per session record, never collapsed: students
// stop and restart within one scheduled slot. Columns are matched by header name, not position.
// Source names are aligned with the saved sample; integration happens in ActivityStaging.

let

    Matches = Table.SelectRows(SourceFiles, each [InputSource] = "UbiSim" and Text.Lower([Extension]) = ".csv"),
    ExportBinary = if Table.RowCount(Matches) = 1 then Matches{0}[Content]
        else error "Keep exactly one UbiSim CSV in raw/UbiSim. Move the previous export to archive before uploading its full-history replacement, then refresh.",
    Source = Csv.Document(
        ExportBinary,
        [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),

    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),

    SourceColumns = {
        "Email", "User", "Role", "Scenario", "Critical Actions", "Performance Gaps", "Quiz Score",
        "Campus", "Cohort", "Date", "Duration", "Attempt", "Facilitator"
    },

    SchemaRenameMap = {
        {"Email", "LearnerEmail"},
        {"User", "LearnerName"},
        {"Role", "ParticipantRole"},
        {"Scenario", "ScenarioName"},
        {"Critical Actions", "CriticalActionsCount"},
        {"Performance Gaps", "PerformanceGapsCount"},
        {"Quiz Score", "QuizScorePercent"},
        {"Date", "SessionDateTime"},
        {"Attempt", "AttemptNumber"},
        {"Facilitator", "FacilitatorName"}
    },

    // No MissingField option: a renamed UbiSim header should fail the refresh, not load as an all-null column.
    SourceColumnsOnly = Table.SelectColumns(PromotedHeaders, SourceColumns),

    NonEmpty = if Table.IsEmpty(SourceColumnsOnly) then
        error "The UbiSim CSV has no records. Upload a populated export, then refresh." else SourceColumnsOnly,
    Renamed = Table.RenameColumns(NonEmpty, SchemaRenameMap),
    WithLearnerKey = Table.AddColumn(Renamed, "LearnerKey", each
        if [LearnerEmail] = null or Text.Trim([LearnerEmail]) = "" then null
        else Text.Lower(Text.Trim([LearnerEmail])), type nullable text),
    Indexed = Table.AddIndexColumn(WithLearnerKey, "SourceRowNumber", 1, 1, Int64.Type),
    // A source-record key, NOT an appointment match. Occurrences preserve repeated attempts.
    WithRecordBase = Table.AddColumn(Indexed, "RecordBase", each Text.FromBinary(Json.FromValue({
        [LearnerKey], [ParticipantRole], [SessionDateTime],
        if [ScenarioName] = null then null else Text.Combine(List.Select(Text.SplitAny([ScenarioName], " #(tab)#(cr)#(lf)"), each _ <> ""), " "),
        [AttemptNumber]
    })), type text),
    Groups = Table.Group(WithRecordBase, {"RecordBase"}, {{"Attempts", each
        Table.AddIndexColumn(Table.Sort(_, {{"SourceRowNumber", Order.Ascending}}), "Occurrence", 1, 1, Int64.Type), type table}}),
    Attempts = Table.Combine(Groups[Attempts]),
    Identified = Table.AddColumn(Attempts, "SourceRecordId", each
        [RecordBase] & "|" & Text.From([Occurrence], "en-US"), type text),

    TextColumnsTrimmedAndNulled = Table.TransformColumns(
        Identified,
        {
            {"SourceRecordId", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"ParticipantRole", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"LearnerKey", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"ScenarioName", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"Campus", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"Cohort", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            // UbiSim writes "-" when no facilitator was assigned.
            {"FacilitatorName", each if _ = null or Text.Trim(_) = "" or Text.Trim(_) = "-" then null else Text.Trim(_), type nullable text}
        }
    ),

    TypedNumbers = Table.TransformColumns(
        TextColumnsTrimmedAndNulled,
        {
            {"CriticalActionsCount", each try Int64.From(Number.FromText(_, "en-US")) otherwise null, Int64.Type},
            {"PerformanceGapsCount", each try Int64.From(Number.FromText(_, "en-US")) otherwise null, Int64.Type},
            {"AttemptNumber", each try Int64.From(Number.FromText(_, "en-US")) otherwise null, Int64.Type},
            {"QuizScorePercent", each try Number.FromText(Text.Remove(_, "%"), "en-US") otherwise null, type nullable number}
        }
    ),

    TypedSessionDateTime = Table.TransformColumns(
        TypedNumbers,
        {"SessionDateTime", each try DateTime.FromText(_, "en-US") otherwise null, type nullable datetime}
    ),

    AddDurationHours = Table.AddColumn(TypedSessionDateTime, "DurationHours", each
        try Duration.TotalHours(Duration.FromText([Duration])) otherwise null,
        type nullable number
    ),

    AddSessionDate = Table.AddColumn(AddDurationHours, "SessionDate", each
        if [SessionDateTime] = null then null else DateTime.Date([SessionDateTime]),
        type nullable date
    ),

    AddDateKey = Table.AddColumn(AddSessionDate, "DateKey", each
        if [SessionDate] = null then null else Date.ToText([SessionDate], "yyyyMMdd"),
        type nullable text
    ),

    AddIsLearner = Table.AddColumn(AddDateKey, "IsLearner", each [ParticipantRole] = "Learner", type logical),

    AddSourceSystem = Table.AddColumn(AddIsLearner, "SourceSystem", each "UbiSim", type text),

    FinalColumnOrder = {
        "DateKey", "SessionDate", "SessionDateTime", "SourceSystem", "SourceRecordId", "LearnerKey",
        "ParticipantRole", "IsLearner", "ScenarioName", "AttemptNumber", "DurationHours",
        "CriticalActionsCount", "PerformanceGapsCount", "QuizScorePercent", "FacilitatorName",
        "Campus", "Cohort", "LearnerName", "LearnerEmail"
    },

    FinalOutput = Table.SelectColumns(AddSourceSystem, FinalColumnOrder)

in
    FinalOutput
