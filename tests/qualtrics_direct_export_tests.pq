// Synthetic data only. Install ReadQualtricsExport as a separate function query,
// then run this query in Power Query. Every Passed value must be true.
let
    Ids = {"ResponseId", "Status", "Finished", "Progress", "Date", "Length_1", "Q19", "Q5"},
    Labels = {"Response ID", "Response Type", "Finished", "Progress", "Enter the date of the simulation:",
        "Scheduled total length of session in center, including pre-brief, simulation, and debrief (hours): - Hours",
        "Number of Participants:", "Department - Selected Choice"},
    Metadata = List.Transform(Ids, each Text.FromBinary(Json.FromValue([ImportId = _]))),
    Data = {
        {"synthetic-1", "IP Address", "True", "100", "10/01/2026", "2", "8", "Nursing"},
        {"synthetic-2", "IP Address", "False", "61", "10/02/2026", "1", "4", "Nursing"},
        {"synthetic-3", "Survey Preview", "1", "100", "10/03/2026", "1", "1", "Nursing"},
        {"synthetic-4", "IP Address", "0", "9", "", "", "", ""},
        {"synthetic-5", "IP Address", "unexpected", "", "", "", "", ""}
    },
    Csv = (rows as list) as binary => Text.ToBinary(Text.Combine(List.Transform(rows, (row) =>
        Text.Combine(List.Transform(row, (cell) => """" & Text.Replace(cell, """", """""") & """"), ",")), "#(cr)#(lf)"), TextEncoding.Utf8),
    Read = (rows as list) as table => ReadQualtricsExport(Csv(rows), "synthetic.csv"),
    Output = Read({Ids, Labels, Metadata} & Data),
    Rejects = (rows as list) as logical => (try Table.RowCount(Read(rows)))[HasError],
    Checks = #table(type table [Check = text, Passed = logical], {
        {"Exactly five responses; both extra header rows removed", Table.RowCount(Output) = 5},
        {"First response and quoted comma-containing heading preserved", Output{0}[Response ID] = "synthetic-1" and Output{0}[#"Scheduled total length of session in center, including pre-brief, simulation, and debrief (hours): - Hours"] = "2"},
        {"Finished text and numeric flag recognized", Output{0}[SurveyFinished] = true and Output{2}[SurveyFinished] = true},
        {"Unfinished responses retained including empty session fields", Output{1}[IsUnfinishedSurvey] and Output{3}[IsUnfinishedSurvey] and Output{3}[Response ID] = "synthetic-4"},
        {"Unknown completion is explicit, not labelled finished", Output{4}[SurveyFinished] = null and Output{4}[SurveyCompletionStatus] = "Unknown"},
        {"Progress retained as a number", Output{1}[SurveyProgressPercent] = 61},
        {"Preview flagged and retained", Output{2}[IsSurveyPreview] and not Output{0}[IsSurveyPreview]},
        {"Old one-header spreadsheet CSV rejected", Rejects({Labels} & Data)},
        {"Missing import metadata rejected without losing a response", Rejects({Ids, Labels} & Data)},
        {"Missing required question rejected", Rejects({Ids, List.ReplaceValue(Labels, "Number of Participants:", "Changed question"), Metadata} & Data)},
        {"Malformed import JSON rejected", Rejects({Ids, Labels, List.ReplaceRange(Metadata, 0, 1, {"not JSON"})} & Data)},
        {"Header-only direct export returns zero responses", Table.RowCount(Read({Ids, Labels, Metadata})) = 0}
    })
in
    Checks
