// Review warnings do not automatically exclude an otherwise eligible activity.
(sessionDate as nullable date, participants as nullable number, hours as nullable number,
 startDate as date, endDate as date, maxParticipants as nullable number, maxHours as nullable number) as record =>
let
    WindowValid = if startDate > endDate then error "Reporting start date is after the refresh date." else true,
    InWindow = if not WindowValid or sessionDate = null then false else sessionDate >= startDate and sessionDate <= endDate,
    DateIssue = if sessionDate = null then "Missing or invalid session date"
        else if sessionDate < startDate then "Before reporting start"
        else if sessionDate > endDate then "After refresh date" else null,
    CountIssue = if participants = null then "Missing or invalid participant count"
        else if participants < 0 or Number.RoundDown(participants) <> participants then "Invalid participant count"
        else if participants = 0 then "Zero participant count"
        else if maxParticipants <> null and participants > maxParticipants then "Participant count above review threshold" else null,
    HoursIssue = if hours = null then "Missing or invalid duration"
        else if hours < 0 then "Negative duration"
        else if hours = 0 then "Zero duration"
        else if maxHours <> null and hours > maxHours then "Duration above review threshold" else null,
    Issues = List.RemoveNulls({DateIssue, CountIssue, HoursIssue})
in
    [IsWithinReportingWindow = InWindow, DateQualityIssue = DateIssue,
     ParticipantCountQualityIssue = CountIssue, DurationQualityIssue = HoursIssue,
     HasDataQualityIssue = not List.IsEmpty(Issues), DataQualityIssues = Text.Combine(Issues, "; ")]
