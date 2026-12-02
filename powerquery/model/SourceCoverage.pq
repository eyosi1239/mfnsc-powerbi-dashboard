let
    Summary = Table.Group(FactActivity, {"SourceSystem"}, {
        {"RecordedRows", each Table.RowCount(_), Int64.Type},
        {"FirstRecordedDate", each List.Min(List.RemoveNulls([SessionDate]), null), type nullable date},
        {"LastRecordedDate", each List.Max(List.RemoveNulls([SessionDate]), null), type nullable date},
        {"EligibleRows", each Table.RowCount(Table.SelectRows(_, each [CountsTowardMetrics])), Int64.Type},
        {"MissingDateRows", each Table.RowCount(Table.SelectRows(_, each [MissingDate])), Int64.Type},
        {"MissingContactInputRows", each Table.RowCount(Table.SelectRows(_, each [MissingContactInputs])), Int64.Type},
        {"UnfinishedSurveyRows", each Table.RowCount(Table.SelectRows(_, each [IsUnfinishedSurvey])), Int64.Type},
        {"UnknownSurveyCompletionRows", each Table.RowCount(Table.SelectRows(_, each [SurveyCompletionStatus] = "Unknown")), Int64.Type},
        {"SurveyPreviewRows", each Table.RowCount(Table.SelectRows(_, each [IsSurveyPreview])), Int64.Type}
    }),
    Refresh = Table.AddColumn(Summary, "AsOfDateTime", each pRefreshDateTime, type datetime)
in
    Refresh
