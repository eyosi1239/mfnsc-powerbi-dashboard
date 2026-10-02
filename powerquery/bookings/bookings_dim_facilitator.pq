let
    Source = Table.SelectColumns(BookingsActivityFacilitators, {"FacilitatorName"}),
    AssignedOnly = Table.SelectRows(Source, each [FacilitatorName] <> null and Text.Trim([FacilitatorName]) <> ""),
    FinalOutput = Table.Sort(Table.Distinct(AssignedOnly), {{"FacilitatorName", Order.Ascending}})
in
    FinalOutput
