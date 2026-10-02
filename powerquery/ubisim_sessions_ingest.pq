// SD-18: UbiSim "sessions-done" export ingest + transform.
// Source of truth for VR usage. One row per session record, never collapsed: students
// stop and restart within one scheduled slot. Columns are matched by header name, not position.
// SchemaRenameMap and FinalColumnOrder are placeholders until SD-16 is final.

let

    // TODO: make SourceFilePath a parameter.
    SourceFilePath = "/Users/eyosiaseshetie/Desktop/Project/mfnsc-powerbi-dashboard/Sample source/sessions-done (4).csv",
    Source = Csv.Document(
        File.Contents(SourceFilePath),
        [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),

    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),

    SourceColumns = {
        "User", "Role", "Email", "Scenario", "Critical Actions", "Performance Gaps", "Quiz Score",
        "Campus", "Cohort", "Date", "Duration", "Attempt", "Facilitator"
    },

    SchemaRenameMap = {
        {"User", "LearnerName"},
        {"Role", "ParticipantRole"},
        {"Email", "LearnerEmail"},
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

    Renamed = Table.RenameColumns(SourceColumnsOnly, SchemaRenameMap),

    TextColumnsTrimmedAndNulled = Table.TransformColumns(
        Renamed,
        {
            {"LearnerName", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"ParticipantRole", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
            {"LearnerEmail", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text},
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
        "DateKey", "SessionDate", "SessionDateTime", "SourceSystem", "LearnerName", "LearnerEmail",
        "ParticipantRole", "IsLearner", "ScenarioName", "AttemptNumber", "DurationHours",
        "CriticalActionsCount", "PerformanceGapsCount", "QuizScorePercent", "FacilitatorName",
        "Campus", "Cohort"
    },

    FinalOutput = Table.SelectColumns(AddSourceSystem, FinalColumnOrder)

in
    FinalOutput
