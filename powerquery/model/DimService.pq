// Provisional taxonomy from docs/star-schema.md. Unknowns stay visible but excluded.
#table(type table [ServiceKey = Int64.Type, Service = text, ServiceGroup = text, IsReportable = logical, SortOrder = Int64.Type], {
    {0, "Unmapped service", "Unmapped", false, 99},
    {1, "VR Simulation – 1st Semester", "VR Simulation", true, 1},
    {2, "VR Simulation – 2nd Semester", "VR Simulation", true, 2},
    {3, "VR Simulation – 3rd Semester", "VR Simulation", true, 3},
    {4, "VR Simulation – Semester Unassigned", "VR Simulation", true, 4},
    {5, "Manikin Simulation", "Manikin Simulation", true, 5},
    {6, "Standardized Patient Simulation", "Other Simulation", true, 6},
    {7, "Skills Competency Check", "Skills Evaluation", true, 7},
    {8, "Final Performance Evaluation", "Skills Evaluation", true, 8},
    {9, "Skills Retest", "Skills Evaluation", true, 9},
    {10, "Orientation", "Practice & Orientation", true, 10},
    {11, "Open Lab / Practice", "Practice & Orientation", true, 11},
    {12, "Virtual Visit Simulation", "Other Simulation", true, 12},
    {13, "Reverse Simulation", "Other Simulation", true, 13},
    {14, "Disaster Simulation", "Other Simulation", false, 14},
    {90, "Administrative Block", "Excluded", false, 90},
    {91, "Test Booking", "Excluded", false, 91}
})
