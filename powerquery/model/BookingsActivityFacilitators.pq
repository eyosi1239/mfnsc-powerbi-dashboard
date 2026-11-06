let
    Source = Table.SelectColumns(Bookings, {"ActivityId", "FacilitatorNames"}),
    AssignedOnly = Table.SelectRows(Source, each [FacilitatorNames] <> null and Text.Trim([FacilitatorNames]) <> ""),
    Lists = Table.TransformColumns(AssignedOnly, {{"FacilitatorNames", each Text.Split(_, "; "), type list}}),
    Expanded = Table.ExpandListColumn(Lists, "FacilitatorNames"),
    Renamed = Table.RenameColumns(Expanded, {{"FacilitatorNames", "FacilitatorName"}}),
    FinalOutput = Table.Distinct(Table.TransformColumnTypes(Renamed, {{"FacilitatorName", type text}}))
in
    FinalOutput
