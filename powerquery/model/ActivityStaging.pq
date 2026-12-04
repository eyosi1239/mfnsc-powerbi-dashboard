let
    Clean = (value as nullable text) as nullable text =>
        if value = null then null else
        let v = Text.Combine(List.Select(Text.SplitAny(value, " #(tab)#(cr)#(lf)"), each _ <> ""), " ")
        in if v = "" then null else v,
    ProgramName = (value as nullable text) as text =>
        if value = null then "Unassigned"
        else if Text.StartsWith(value, "Nursing") then "Nursing – Undergraduate (PLP)" else value,
    ProgramKey = (program as text, course as nullable text) as text =>
        // Length prefix prevents separator collisions; stable when new programs arrive.
        Text.From(Text.Length(program), "en-US") & ":" & program & "|" & (if course = null then "" else course),
    Common = type table [ActivityId = text, SourceSystem = text, SourceRecordId = text,
        DateKey = nullable text, SessionDate = nullable date, SessionDateTime = nullable datetime,
        ServiceKey = Int64.Type, Program = text, CourseNumber = nullable text,
        LearnerKey = nullable text, ServiceDetail = nullable text,
        ParticipantCount = nullable number, DurationHours = nullable number,
        IsLearner = logical, IsFuture = logical, IsVR = logical,
        AttemptNumber = nullable number, BookingId = nullable text,
        RoomLabel = nullable text, DurationBasis = text, MappingNeedsReview = logical,
        SurveyFinished = nullable logical, SurveyProgressPercent = nullable number,
        SurveyResponseType = nullable text, SurveyCompletionStatus = text,
        IsUnfinishedSurvey = logical, IsSurveyPreview = logical],
    Q = Table.FromRecords(List.Transform(Table.ToRecords(Qualtrics), (r) => [
        ActivityId = ActivityKey("Qualtrics", r[SourceRecordId]), SourceSystem = "Qualtrics", SourceRecordId = r[SourceRecordId],
        DateKey = r[DateKey], SessionDate = r[SessionDate], SessionDateTime = null,
        ServiceKey = if r[Department] = "Dietetics" then 6 else 5,
        Program = ProgramName(Clean(r[Department])), CourseNumber = Clean(r[NursingCourseNumber]),
        LearnerKey = null,
        ServiceDetail = if Clean(r[#"Athletic Training Cases - Selected Choice"]) <> null
            then Clean(r[#"Athletic Training Cases - Selected Choice"]) else Clean(r[ManikinUsed]),
        ParticipantCount = r[NumberOfParticipants], DurationHours = r[ScheduledHours], IsLearner = true,
        IsFuture = r[SessionDate] <> null and r[SessionDate] > Date.From(pRefreshDateTime), IsVR = false,
        AttemptNumber = null, BookingId = null, RoomLabel = r[SimulationRoomNumber],
        DurationBasis = "Scheduled group session", MappingNeedsReview = true,
        SurveyFinished = r[SurveyFinished], SurveyProgressPercent = r[SurveyProgressPercent],
        SurveyResponseType = r[SurveyResponseType], SurveyCompletionStatus = r[SurveyCompletionStatus],
        IsUnfinishedSurvey = r[IsUnfinishedSurvey], IsSurveyPreview = r[IsSurveyPreview]
    ]), Common),
    UNormalized = Table.TransformColumns(Ubisim, {{"ScenarioName", Clean, type nullable text}}),
    UJoined = Table.NestedJoin(UNormalized, {"ScenarioName"}, ServiceMap, {"ScenarioName"}, "Map", JoinKind.LeftOuter),
    UExpanded = Table.ExpandTableColumn(UJoined, "Map", {"ServiceKey"}, {"MappedServiceKey"}),
    U = Table.FromRecords(List.Transform(Table.ToRecords(UExpanded), (r) => [
        ActivityId = ActivityKey("UbiSim", r[SourceRecordId]), SourceSystem = "UbiSim", SourceRecordId = r[SourceRecordId],
        DateKey = r[DateKey], SessionDate = r[SessionDate], SessionDateTime = r[SessionDateTime],
        ServiceKey = if r[MappedServiceKey] = null then 4 else r[MappedServiceKey],
        Program = "Nursing – Undergraduate (PLP)", CourseNumber = null, LearnerKey = r[LearnerKey],
        ServiceDetail = r[ScenarioName], ParticipantCount = 1, DurationHours = r[DurationHours], IsLearner = r[IsLearner],
        IsFuture = r[SessionDateTime] <> null and r[SessionDateTime] > pRefreshDateTime, IsVR = true,
        AttemptNumber = r[AttemptNumber], BookingId = null, RoomLabel = null,
        DurationBasis = "Recorded VR attempt", MappingNeedsReview = true,
        SurveyFinished = null, SurveyProgressPercent = null, SurveyResponseType = null,
        SurveyCompletionStatus = "Not applicable", IsUnfinishedSurvey = false, IsSurveyPreview = false
    ]), Common),
    B = Table.FromRecords(List.Transform(Table.ToRecords(Bookings), (r) => [
        ActivityId = r[ActivityId], SourceSystem = r[SourceSystem], SourceRecordId = r[SourceRecordId],
        DateKey = r[DateKey], SessionDate = r[SessionDate], SessionDateTime = r[SessionDateTime],
        ServiceKey = if r[ServiceKey] = null then 0 else r[ServiceKey], Program = r[Program], CourseNumber = r[CourseNumber],
        LearnerKey = r[LearnerKey], ServiceDetail = r[ServiceDetail], ParticipantCount = r[ParticipantCount],
        DurationHours = r[DurationHours], IsLearner = r[IsLearner], IsFuture = r[IsFuture] = true,
        IsVR = r[IsVR], AttemptNumber = null, BookingId = r[BookingId], RoomLabel = r[LocationCode],
        DurationBasis = "Scheduled attendee place", MappingNeedsReview = true,
        SurveyFinished = null, SurveyProgressPercent = null, SurveyResponseType = null,
        SurveyCompletionStatus = "Not applicable", IsUnfinishedSurvey = false, IsSurveyPreview = false
    ]), Common),
    Combined = Table.Combine({Q, U, B}, Common),
    AddProgramKey = Table.AddColumn(Combined, "ProgramKey", each ProgramKey([Program], [CourseNumber]), type text),
    AddService = Table.NestedJoin(AddProgramKey, {"ServiceKey"}, DimService, {"ServiceKey"}, "Service", JoinKind.LeftOuter),
    Expanded = Table.ExpandTableColumn(AddService, "Service", {"IsReportable"}),
    Quality = Table.AddColumn(Expanded, "Quality", each AssessMetricInputs([SessionDate], [ParticipantCount], [DurationHours],
        ReportingWindow[StartDate], ReportingWindow[EndDate], pReviewMaxParticipants, pReviewMaxDurationHours), type record),
    QualityExpanded = Table.ExpandRecordColumn(Quality, "Quality", {"IsWithinReportingWindow", "DateQualityIssue",
        "ParticipantCountQualityIssue", "DurationQualityIssue", "HasDataQualityIssue", "DataQualityIssues"}),
    // All rows remain auditable by SessionDate; only in-window dates link to DimDate.
    WithoutDateKey = Table.RemoveColumns(QualityExpanded, {"DateKey", "IsFuture"}),
    ReportingDateKey = Table.AddColumn(WithoutDateKey, "DateKey", each
        if [IsWithinReportingWindow] then Date.ToText([SessionDate], "yyyyMMdd") else null, type nullable text),
    FutureFlag = Table.AddColumn(ReportingDateKey, "IsFuture", each
        [SessionDate] <> null and [SessionDate] > ReportingWindow[EndDate], type logical),
    Reasons = Table.AddColumn(FutureFlag, "ExclusionReason", each
        if [SourceSystem] = "UbiSim" then "Validation only — Bookings authoritative"
        else if not [IsLearner] then "Non-learner role"
        else if [ServiceKey] = 0 then "Unmapped service"
        else if [IsReportable] <> true then "Excluded service / pending decision"
        else if not [IsWithinReportingWindow] then [DateQualityIssue]
        else if [DurationHours] <> null and [DurationHours] < 0 then "Invalid duration"
        else if [ParticipantCount] <> null and ([ParticipantCount] < 0 or Number.RoundDown([ParticipantCount]) <> [ParticipantCount]) then "Invalid participant count"
        else if [SourceSystem] <> "Qualtrics" and [DurationHours] = null then "Missing duration"
        else null, type nullable text),
    Eligible = Table.AddColumn(Reasons, "CountsTowardMetrics", each [ExclusionReason] = null, type logical),
    MissingInputs = Table.AddColumn(Eligible, "MissingContactInputs", each [DurationHours] = null or [ParticipantCount] = null, type logical),
    MissingDate = Table.AddColumn(MissingInputs, "MissingDate", each [SessionDate] = null, type logical),
    ModelKeys = Table.TransformColumns(Table.SelectColumns(MissingDate, {"ActivityId"}),
        {{"ActivityId", each Text.Upper(Text.TrimEnd(_), "en-US"), type text}}),
    Validated = if Table.RowCount(ModelKeys) <> Table.RowCount(Table.Distinct(ModelKeys))
        then error "Duplicate ActivityId under case-insensitive comparison: review overlapping exports before loading." else MissingDate
in
    Validated
