let
    Identified = Table.SelectRows(FactActivity, each [LearnerKey] <> null),
    First = Table.Group(Identified, {"LearnerKey"}, {{"First", each
        let Dated = Table.SelectRows(_, each [SessionDate] <> null),
            Candidates = if Table.IsEmpty(Dated) then _ else Dated
        in Table.First(Table.Sort(Candidates, {{"SessionDate", Order.Ascending}, {"SourceSystem", Order.Ascending}, {"ActivityId", Order.Ascending}})), type record}}),
    Expanded = Table.ExpandRecordColumn(First, "First", {"SessionDate", "SourceSystem"}, {"FirstActivityDate", "FirstSourceSystem"}),
    Typed = Table.TransformColumnTypes(Expanded, {{"LearnerKey", type text}, {"FirstActivityDate", type date}, {"FirstSourceSystem", type text}})
in
    Typed
