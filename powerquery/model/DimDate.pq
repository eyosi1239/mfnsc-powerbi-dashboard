let
    Dates = List.RemoveNulls(FactActivity[SessionDate]) & {Date.From(pRefreshDateTime)},
    Start = Date.StartOfYear(List.Min(Dates)),
    End = Date.EndOfYear(List.Max(Dates)),
    Base = Table.FromColumns({List.Dates(Start, Duration.Days(End - Start) + 1, #duration(1, 0, 0, 0))}, type table [Date = date]),
    Key = Table.AddColumn(Base, "DateKey", each Date.ToText([Date], "yyyyMMdd"), type text),
    Year = Table.AddColumn(Key, "Year", each Date.Year([Date]), Int64.Type),
    Month = Table.AddColumn(Year, "MonthNumber", each Date.Month([Date]), Int64.Type),
    MonthName = Table.AddColumn(Month, "MonthName", each Date.ToText([Date], "MMM", "en-US"), type text),
    YearMonth = Table.AddColumn(MonthName, "YearMonth", each Date.ToText([Date], "yyyy-MM"), type text),
    YearMonthSort = Table.AddColumn(YearMonth, "YearMonthSort", each [Year] * 100 + [MonthNumber], Int64.Type),
    Calendar = Table.Buffer(TermCalendar),
    Terms = Table.AddColumn(YearMonthSort, "TermRecord", each
        let CurrentDate = [Date],
            Candidates = Table.SelectRows(Calendar, each [TermStartDate] <= CurrentDate and CurrentDate <= [TermEndDate]),
            Latest = Table.Sort(Candidates, {{"TermStartDate", Order.Descending}})
        in if Table.IsEmpty(Latest)
            then [Term = "Between terms", Semester = "Unassigned", AcademicYear = "Unassigned", TermSortOrder = 0, CalendarBasis = "Outside semester dates"]
            else Table.First(Latest), type record),
    Expanded = Table.ExpandRecordColumn(Terms, "TermRecord", {"Term", "Semester", "AcademicYear", "TermSortOrder", "CalendarBasis"}),
    Typed = Table.TransformColumnTypes(Expanded, {{"Term", type text}, {"Semester", type text}, {"AcademicYear", type text}, {"TermSortOrder", Int64.Type}})
in
    Typed
