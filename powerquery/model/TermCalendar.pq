let
    Dates = List.RemoveNulls(FactActivity[SessionDate]) & {Date.From(pRefreshDateTime)},
    FirstYear = Date.Year(List.Min(Dates)),
    LastYear = Date.Year(List.Max(Dates)),
    Overrides = pCalendarSettings[Overrides],
    InvalidOverrides = List.Select(Overrides, each not List.Contains({"Spring", "Summer", "Fall"}, [Semester])
        or [Year] < 1 or [Year] > 9999 or Number.RoundDown([Year]) <> [Year]),
    Years = if not List.IsEmpty(InvalidOverrides) then error "Invalid year or semester in calendar overrides."
        else {FirstYear..LastYear},
    Calendar = Table.Combine(List.Transform(Years, each AcademicTermsForYear(_, pCalendarSettings)))
in
    Calendar
