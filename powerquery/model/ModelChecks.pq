let
    DuplicateCount = (t as table, columns as list) as number => Table.RowCount(t) - Table.RowCount(Table.Distinct(t, columns)),
    Orphans = (key as text, dimension as table) as number =>
        Table.RowCount(Table.NestedJoin(Table.SelectRows(FactActivity, each Record.Field(_, key) <> null),
            {key}, dimension, {key}, "Missing", JoinKind.LeftAnti)),
    Checks = #table(type table [Check = text, Failures = Int64.Type], {
        {"UbiSim rows contributing to headlines", Table.RowCount(Table.SelectRows(FactActivity, each [SourceSystem] = "UbiSim" and [CountsTowardMetrics]))},
        {"Duplicate activity IDs", DuplicateCount(FactActivity, {"ActivityId"})},
        {"Duplicate date keys", DuplicateCount(DimDate, {"DateKey"})},
        {"Duplicate program keys", DuplicateCount(DimProgram, {"ProgramKey"})},
        {"Duplicate service keys", DuplicateCount(DimService, {"ServiceKey"})},
        {"Duplicate learner keys", DuplicateCount(DimLearner, {"LearnerKey"})},
        {"Orphan date keys (nonblank)", Orphans("DateKey", DimDate)},
        {"Orphan program keys", Orphans("ProgramKey", DimProgram)},
        {"Orphan service keys", Orphans("ServiceKey", DimService)},
        {"Orphan learner keys (nonblank)", Orphans("LearnerKey", DimLearner)},
        {"Duplicate scenario mappings", DuplicateCount(ServiceMap, {"ScenarioName"})},
        {"Facilitator links without an activity", Table.RowCount(Table.NestedJoin(BookingsActivityFacilitators, {"ActivityId"}, FactActivity, {"ActivityId"}, "Missing", JoinKind.LeftAnti))},
        {"Resource links without an activity", Table.RowCount(Table.NestedJoin(BookingsActivityResources, {"ActivityId"}, FactActivity, {"ActivityId"}, "Missing", JoinKind.LeftAnti))}
    })
in
    Checks
