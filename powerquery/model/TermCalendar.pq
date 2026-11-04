// Dates carried from the proposed schema, not newly certified here.
// Before Fall 2024 and after the last defined end: Term pending confirmation.
#table(type table [Term = text, Semester = text, AcademicYear = text, TermStartDate = date, TermSortOrder = Int64.Type], {
    {"Fall 2024", "Fall", "2024-25", #date(2024, 8, 26), 20243},
    {"Spring 2025", "Spring", "2024-25", #date(2025, 1, 13), 20251},
    {"Summer 2025", "Summer", "2024-25", #date(2025, 5, 19), 20252},
    {"Fall 2025", "Fall", "2025-26", #date(2025, 8, 25), 20253},
    {"Spring 2026", "Spring", "2025-26", #date(2026, 1, 12), 20261},
    {"Summer 2026", "Summer", "2025-26", #date(2026, 5, 26), 20262},
    {"Fall 2026", "Fall", "2026-27", #date(2026, 8, 24), 20263},
    {"Spring 2027", "Spring", "2026-27", #date(2027, 1, 11), 20271},
    {"Summer 2027", "Summer", "2026-27", #date(2027, 5, 24), 20272}
})
