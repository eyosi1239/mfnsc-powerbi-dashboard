// Native M regression tests. Create standalone function queries ActivityKey and
// AcademicTermsForYear from powerquery/model, plus CalendarSettings from its file.
// Paste this into a blank query. Every Passed value must be true.
let
    Fixtures = #table({"Year", "Semester", "Start", "End"}, {
        {2025, "Fall", #date(2025,8,25), #date(2025,12,12)},
        {2026, "Fall", #date(2026,8,24), #date(2026,12,11)},
        {2027, "Fall", #date(2027,8,23), #date(2027,12,10)},
        {2028, "Fall", #date(2028,8,21), #date(2028,12,8)},
        {2026, "Spring", #date(2026,1,12), #date(2026,5,8)},
        {2027, "Spring", #date(2027,1,11), #date(2027,5,7)},
        {2028, "Spring", #date(2028,1,10), #date(2028,5,5)},
        {2029, "Spring", #date(2029,1,8), #date(2029,5,4)},
        {2026, "Summer", #date(2026,5,26), #date(2026,7,31)},
        {2027, "Summer", #date(2027,5,24), #date(2027,7,30)},
        {2028, "Summer", #date(2028,5,22), #date(2028,7,28)},
        {2029, "Summer", #date(2029,5,21), #date(2029,7,27)}
    }),
    FixtureChecks = List.Transform(Table.ToRecords(Fixtures), (f) =>
        let term = Table.SelectRows(AcademicTermsForYear(f[Year], CalendarSettings), each [Semester] = f[Semester]){0}
        in {f[Semester] & " " & Text.From(f[Year]), term[TermStartDate] = f[Start] and term[TermEndDate] = f[End]}),
    SyntheticIds = {"AbC123|1", "abc123|1", "AbC123|2", "é|1", "É|1"},
    Keys = List.Transform(SyntheticIds, each ActivityKey("Bookings", _)),
    Override = [Year = 2030, Semester = "Fall", StartDate = #date(2030,8,26), EndDate = #date(2030,12,13)],
    SettingsWithOverride = Record.Combine({CalendarSettings, [Overrides = {Override}]}),
    Changed = Table.SelectRows(AcademicTermsForYear(2030, SettingsWithOverride), each [Semester] = "Fall"){0},
    DuplicateOverride = try Table.RowCount(AcademicTermsForYear(2030, Record.Combine({CalendarSettings, [Overrides = {Override, Override}]}))),
    Overlap = try Table.RowCount(AcademicTermsForYear(2030, Record.Combine({CalendarSettings,
        [Overrides = {[Year = 2030, Semester = "Spring", StartDate = #date(2030,1,14), EndDate = #date(2030,9,1)]}]}))),
    Terms2026 = AcademicTermsForYear(2026, CalendarSettings),
    MatchDate = (d as date) as number => Table.RowCount(Table.SelectRows(Terms2026, each [TermStartDate] <= d and d <= [TermEndDate])),
    OtherChecks = {
        {"Case-sensitive identities stay distinct in case-insensitive comparisons", List.Count(List.Distinct(Keys, Comparer.OrdinalIgnoreCase)) = 5},
        {"Key encoding is deterministic", ActivityKey("Bookings", "AbC123|1") = ActivityKey("Bookings", "AbC123|1")},
        {"Source namespaces stay separate", ActivityKey("Bookings", "x") <> ActivityKey("Qualtrics", "x")},
        {"Override wins", Changed[TermStartDate] = Override[StartDate] and Changed[TermEndDate] = Override[EndDate] and Changed[CalendarBasis] = "Explicit override"},
        {"Duplicate override rejected", DuplicateOverride[HasError]},
        {"Overlapping semesters rejected", Overlap[HasError]},
        {"Semester start included", MatchDate(#date(2026,1,12)) = 1},
        {"Semester end included", MatchDate(#date(2026,5,8)) = 1},
        {"Break excluded", MatchDate(#date(2026,5,9)) = 0},
        {"Future years generated", Table.RowCount(AcademicTermsForYear(2035, CalendarSettings)) = 3}
    }
in
    #table(type table [Check = text, Passed = logical], FixtureChecks & OtherChecks)
