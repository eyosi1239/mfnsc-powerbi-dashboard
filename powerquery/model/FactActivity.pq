let
    Selected = Table.SelectColumns(ActivityStaging, {
        "ActivityId", "SourceSystem", "SourceRecordId", "DateKey", "SessionDate", "SessionDateTime",
        "ServiceKey", "ProgramKey", "LearnerKey", "ServiceDetail", "ParticipantCount", "DurationHours",
        "IsLearner", "IsFuture", "CountsTowardMetrics", "AttemptNumber", "BookingId", "IsVR",
        "RoomLabel", "DurationBasis", "MappingNeedsReview", "ExclusionReason", "MissingContactInputs", "MissingDate",
        "SurveyFinished", "SurveyProgressPercent", "SurveyResponseType", "SurveyCompletionStatus", "IsUnfinishedSurvey", "IsSurveyPreview"
    }),
    Typed = Table.TransformColumnTypes(Selected, {{"ParticipantCount", Int64.Type}, {"AttemptNumber", Int64.Type}})
in
    Typed
