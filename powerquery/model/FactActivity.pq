let
    Selected = Table.SelectColumns(ActivityStaging, {
        "ActivityId", "SourceSystem", "SourceRecordId", "DateKey", "SessionDate", "SessionDateTime",
        "ServiceKey", "ProgramKey", "LearnerKey", "ServiceDetail", "ParticipantCount", "DurationHours",
        "IsLearner", "IsFuture", "CountsTowardMetrics", "AttemptNumber", "BookingId", "IsVR",
        "RoomLabel", "DurationBasis", "MappingNeedsReview", "ExclusionReason", "MissingContactInputs", "MissingDate",
        "SurveyFinished", "SurveyProgressPercent", "SurveyResponseType", "SurveyCompletionStatus", "IsUnfinishedSurvey", "IsSurveyPreview",
        "IsWithinReportingWindow", "DateQualityIssue", "ParticipantCountQualityIssue", "DurationQualityIssue",
        "HasDataQualityIssue", "DataQualityIssues"
    }),
    Typed = Table.TransformColumnTypes(Selected, {{"ParticipantCount", type number}, {"AttemptNumber", Int64.Type},
        {"IsWithinReportingWindow", type logical}, {"HasDataQualityIssue", type logical},
        {"DateQualityIssue", type text}, {"ParticipantCountQualityIssue", type text},
        {"DurationQualityIssue", type text}, {"DataQualityIssues", type text}})
in
    Typed
