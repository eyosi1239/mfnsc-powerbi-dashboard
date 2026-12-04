let
    Dates = List.RemoveNulls(FactActivity[SessionDate]),
    Start = Date.StartOfYear(List.Min(Dates & {#date(2024, 1, 1)})),
    End = Date.EndOfYear(List.Max(Dates & {#date(2027, 7, 31)})),
    Base = Table.FromColumns({List.Dates(Start, Duration.Days(End - Start) + 1, #duration(1, 0, 0, 0))}, type table [Date = date]),
    Key = Table.AddColumn(Base, "DateKey", each Date.ToText([Date], "yyyyMMdd"), type text),
    Year = Table.AddColumn(Key, "Year", each Date.Year([Date]), Int64.Type),
    CurrentYear = Date.Year(Date.From(DateTime.LocalNow())),
    IsSlicerYear = Table.AddColumn(Year, "IsSlicerYear", each [Year] >= 2024 and [Year] <= CurrentYear, type logical),
    Month = Table.AddColumn(IsSlicerYear, "MonthNumber", each Date.Month([Date]), Int64.Type),
    MonthName = Table.AddColumn(Month, "MonthName", each Date.ToText([Date], "MMM", "en-US"), type text),
    YearMonth = Table.AddColumn(MonthName, "YearMonth", each Date.ToText([Date], "yyyy-MM"), type text),
    YearMonthSort = Table.AddColumn(YearMonth, "YearMonthSort", each [Year] * 100 + [MonthNumber], Int64.Type),
    Terms = Table.AddColumn(YearMonthSort, "TermRecord", each
        let CurrentDate = [Date],
            Candidates = Table.SelectRows(TermCalendar, each [TermStartDate] <= CurrentDate),
            Latest = Table.Sort(Candidates, {{"TermStartDate", Order.Descending}})
        in if Table.IsEmpty(Latest) or CurrentDate > #date(2027, 7, 31)
            then [Term = "Term pending confirmation", Semester = "Unassigned", AcademicYear = "Unassigned", TermSortOrder = 0]
            else Table.First(Latest), type record),
    Expanded = Table.ExpandRecordColumn(Terms, "TermRecord", {"Term", "Semester", "AcademicYear", "TermSortOrder"}),
    Typed = Table.TransformColumnTypes(Expanded, {{"Term", type text}, {"Semester", type text}, {"AcademicYear", type text}, {"TermSortOrder", Int64.Type}})
in
    Typed
