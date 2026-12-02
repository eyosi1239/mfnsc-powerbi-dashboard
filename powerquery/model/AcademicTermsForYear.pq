// Rules match published Fall 2025-2028 and Spring/Summer 2026-2029.
// Other years are projections; use settings[Overrides] for official exceptions.
(year as number, settings as record) as table =>
let
    FallStart = Date.StartOfWeek(#date(year, settings[FallAnchorMonth], settings[FallAnchorDay]), Day.Monday),
    SpringStart = Date.StartOfWeek(#date(year, settings[SpringAnchorMonth], settings[SpringAnchorDay]), Day.Monday),
    SpringEnd = Date.AddDays(SpringStart, settings[SpringLengthDays]),
    MemorialDay = Date.StartOfWeek(#date(year, 5, 31), Day.Monday),
    SummerBase = Date.AddDays(SpringEnd, settings[SummerStartAfterSpringDays]),
    SummerStart = if settings[ShiftMemorialDayStart] and SummerBase = MemorialDay then Date.AddDays(SummerBase, 1) else SummerBase,
    Defaults = {
        [Semester = "Spring", StartDate = SpringStart, EndDate = SpringEnd, Sort = 1],
        [Semester = "Summer", StartDate = SummerStart, EndDate = Date.AddDays(SpringEnd, settings[SummerEndAfterSpringDays]), Sort = 2],
        [Semester = "Fall", StartDate = FallStart, EndDate = Date.AddDays(FallStart, settings[FallLengthDays]), Sort = 3]
    },
    Rows = List.Transform(Defaults, (term) =>
        let
            Matches = List.Select(settings[Overrides], each [Year] = year and [Semester] = term[Semester]),
            Dates = if List.Count(Matches) > 1 then error "Duplicate calendar override for a semester."
                else if List.IsEmpty(Matches) then term else Matches{0},
            Start = Dates[StartDate],
            End = Dates[EndDate],
            AcademicStart = if term[Semester] = "Fall" then year else year - 1
        in if Start > End or Date.Year(Start) <> year or Date.Year(End) <> year
            then error "Calendar term must start and end in its named year, with start <= end."
            else [Term = term[Semester] & " " & Text.From(year, "en-US"), Semester = term[Semester],
                AcademicYear = Text.From(AcademicStart, "en-US") & "-" & Text.End(Text.From(AcademicStart + 1, "en-US"), 2),
                TermStartDate = Start, TermEndDate = End, TermSortOrder = year * 10 + term[Sort],
                CalendarBasis = if List.IsEmpty(Matches) then "Calculated rule" else "Explicit override"]),
    Output = Table.FromRecords(Rows, type table [Term = text, Semester = text, AcademicYear = text,
        TermStartDate = date, TermEndDate = date, TermSortOrder = Int64.Type, CalendarBasis = text]),
    Sorted = Table.Sort(Output, {{"TermStartDate", Order.Ascending}}),
    Checked = if Sorted{0}[TermEndDate] >= Sorted{1}[TermStartDate] or Sorted{1}[TermEndDate] >= Sorted{2}[TermStartDate]
        then error "Calendar semesters overlap; review rules and overrides." else Sorted
in
    Checked
