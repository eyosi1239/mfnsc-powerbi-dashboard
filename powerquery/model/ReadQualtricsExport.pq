// Direct Qualtrics CSV: field IDs, descriptive labels, ImportId metadata, then responses.
(content as binary, fileName as text) as table =>
let
    Raw = Csv.Document(content, [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]),
    HeaderRows = Table.ToRows(Table.FirstN(Raw, 3)),
    Required = {"Response ID", "Response Type", "Finished", "Progress",
        "Enter the date of the simulation:",
        "Scheduled total length of session in center, including pre-brief, simulation, and debrief (hours): - Hours",
        "Number of Participants:", "Department - Selected Choice"},
    IsImportCell = (value as any) as logical =>
        try Record.HasFields(Json.Document(value), "ImportId") otherwise false,
    ValidLayout = if List.Count(HeaderRows) <> 3 then false else
        List.ContainsAll(HeaderRows{0}, {"ResponseId", "Status", "Finished", "Progress"})
        and List.ContainsAll(HeaderRows{1}, Required)
        and List.Count(List.Distinct(HeaderRows{1})) = List.Count(HeaderRows{1})
        and List.AllTrue(List.Transform(HeaderRows{2}, IsImportCell)),
    Checked = if ValidLayout then Raw else
        error Error.Record("Unsupported Qualtrics export",
            "Use the direct Sim Set Up Info CSV export with field IDs, question labels and ImportId metadata. Spreadsheet-converted monthly CSVs are no longer supported; check required questions and export settings.",
            [File = fileName]),
    // Promote descriptive labels, then remove the ImportId row, never a response row.
    Responses = Table.Skip(Table.PromoteHeaders(Table.Skip(Checked, 1), [PromoteAllScalars = true]), 1),
    ParseFinished = (value as nullable text) as nullable logical =>
        if value = null then null else
        let normalized = Text.Lower(Text.Trim(value))
        in if List.Contains({"true", "1"}, normalized) then true
           else if List.Contains({"false", "0"}, normalized) then false else null,
    Renamed = Table.RenameColumns(Responses, {{"Finished", "SurveyFinished"},
        {"Progress", "SurveyProgressPercent"}, {"Response Type", "SurveyResponseType"}}),
    Typed = Table.TransformColumns(Renamed, {
        {"SurveyFinished", ParseFinished, type nullable logical},
        {"SurveyProgressPercent", each try Number.FromText(_, "en-US") otherwise null, type nullable number},
        {"SurveyResponseType", each if _ = null or Text.Trim(_) = "" then null else Text.Trim(_), type nullable text}
    }),
    Completion = Table.AddColumn(Typed, "SurveyCompletionStatus", each
        if [SurveyFinished] = true then "Finished" else if [SurveyFinished] = false then "Unfinished" else "Unknown", type text),
    Unfinished = Table.AddColumn(Completion, "IsUnfinishedSurvey", each [SurveyFinished] = false, type logical),
    Preview = Table.AddColumn(Unfinished, "IsSurveyPreview", each
        if [SurveyResponseType] = null then false else Text.Upper([SurveyResponseType]) = "SURVEY PREVIEW", type logical)
in
    Preview
