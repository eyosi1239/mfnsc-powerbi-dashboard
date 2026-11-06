let
    Observed = Table.Distinct(Table.SelectColumns(ActivityStaging, {"ProgramKey", "Program", "CourseNumber"})),
    Labels = Table.AddColumn(Observed, "ProgramCourse", each [Program] & " · " &
        (if [CourseNumber] = null then "(unspecified course)" else [CourseNumber]), type text),
    Sorted = Table.Sort(Labels, {{"Program", Order.Ascending}, {"CourseNumber", Order.Ascending}})
in
    Sorted
