let
    Summary = Table.Group(FactActivity, {"SourceSystem"}, {
        {"RecordedRows", each Table.RowCount(_), Int64.Type},
        {"FirstRecordedDate", each List.Min(List.RemoveNulls([SessionDate]), null), type nullable date},
        {"LastRecordedDate", each List.Max(List.RemoveNulls([SessionDate]), null), type nullable date},
        {"EligibleRows", each Table.RowCount(Table.SelectRows(_, each [CountsTowardMetrics])), Int64.Type},
        {"OutsideReportingWindowRows", each Table.RowCount(Table.SelectRows(_, each not [IsWithinReportingWindow] and not [MissingDate])), Int64.Type},
        {"DataQualityIssueRows", each Table.RowCount(Table.SelectRows(_, each [HasDataQualityIssue])), Int64.Type},
        {"ParticipantCountIssueRows", each Table.RowCount(Table.SelectRows(_, each [ParticipantCountQualityIssue] <> null)), Int64.Type},
        {"DurationIssueRows", each Table.RowCount(Table.SelectRows(_, each [DurationQualityIssue] <> null)), Int64.Type},
        {"MissingDateRows", each Table.RowCount(Table.SelectRows(_, each [MissingDate])), Int64.Type},
        {"MissingContactInputRows", each Table.RowCount(Table.SelectRows(_, each [MissingContactInputs])), Int64.Type},
        {"UnfinishedSurveyRows", each Table.RowCount(Table.SelectRows(_, each [IsUnfinishedSurvey])), Int64.Type},
        {"UnknownSurveyCompletionRows", each Table.RowCount(Table.SelectRows(_, each [SurveyCompletionStatus] = "Unknown")), Int64.Type},
        {"SurveyPreviewRows", each Table.RowCount(Table.SelectRows(_, each [IsSurveyPreview])), Int64.Type}
    }),
    Refresh = Table.AddColumn(Summary, "AsOfDateTime", each pRefreshDateTime, type datetime)
in
    Table.AddColumn(Table.AddColumn(Table.AddColumn(Refresh, "ReportingStartDate", each ReportingWindow[StartDate], type date),
        "ReportingEndDate", each ReportingWindow[EndDate], type date), "RefreshTimeZone", each "UTC", type text)
