// Create AssessMetricInputs as a standalone function query from its source file.
// Synthetic tests: a fixed end date makes boundary checks reproducible.
let
    Check = (d, n, h) => AssessMetricInputs(d, n, h, #date(2024,1,1), #date(2026,12,4), 100, 24),
    Before = Check(#date(1988,1,1), 10, 2),
    After = Check(#date(2926,1,1), 10, 2),
    Missing = Check(null, null, null),
    Fraction = Check(#date(2025,1,1), 2.5, 2),
    Large = Check(#date(2025,1,1), 101, 25),
    BadWindow = try AssessMetricInputs(#date(2025,1,1), 1, 1, #date(2027,1,1), #date(2026,12,4), null, null)[IsWithinReportingWindow],
    Results = {
        {"Start inclusive", Check(#date(2024,1,1), 1, 1)[IsWithinReportingWindow]},
        {"Refresh date inclusive", Check(#date(2026,12,4), 1, 1)[IsWithinReportingWindow]},
        {"Previous day excluded", not Check(#date(2023,12,31), 1, 1)[IsWithinReportingWindow]},
        {"Next day excluded", not Check(#date(2026,12,5), 1, 1)[IsWithinReportingWindow]},
        {"Historical date retained and flagged", not Before[IsWithinReportingWindow] and Before[DateQualityIssue] = "Before reporting start"},
        {"Future date flagged", not After[IsWithinReportingWindow] and After[DateQualityIssue] = "After refresh date"},
        {"Missing date excluded", not Missing[IsWithinReportingWindow]},
        {"Missing count flagged", Missing[ParticipantCountQualityIssue] <> null},
        {"Missing duration flagged", Missing[DurationQualityIssue] <> null},
        {"Fractional count invalid", Fraction[ParticipantCountQualityIssue] = "Invalid participant count"},
        {"Negative count invalid", Check(#date(2025,1,1), -1, 1)[ParticipantCountQualityIssue] = "Invalid participant count"},
        {"Zero count review", Check(#date(2025,1,1), 0, 1)[ParticipantCountQualityIssue] = "Zero participant count"},
        {"Negative duration review", Check(#date(2025,1,1), 1, -1)[DurationQualityIssue] = "Negative duration"},
        {"Zero duration review", Check(#date(2025,1,1), 1, 0)[DurationQualityIssue] = "Zero duration"},
        {"High values flagged", Large[ParticipantCountQualityIssue] <> null and Large[DurationQualityIssue] <> null},
        {"Thresholds inclusive", not Check(#date(2025,1,1), 100, 24)[HasDataQualityIssue]},
        {"Warning does not change date eligibility", Large[IsWithinReportingWindow]},
        {"Null thresholds disabled", not AssessMetricInputs(#date(2025,1,1), 101, 25, #date(2024,1,1), #date(2026,12,4), null, null)[HasDataQualityIssue]},
        {"Healthy row", not Check(#date(2025,1,1), 10, 2)[HasDataQualityIssue]},
        {"Invalid window rejected", BadWindow[HasError]}
    }
in
    #table(type table [Check = text, Passed = logical], Results)
