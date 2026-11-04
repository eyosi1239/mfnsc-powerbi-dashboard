let
    Source = Table.SelectColumns(Bookings, {"ActivityId", "EquipmentResourceNames"}),
    AssignedOnly = Table.SelectRows(Source, each [EquipmentResourceNames] <> null and Text.Trim([EquipmentResourceNames]) <> ""),
    Lists = Table.TransformColumns(AssignedOnly, {{"EquipmentResourceNames", each Text.Split(_, "; "), type list}}),
    Expanded = Table.ExpandListColumn(Lists, "EquipmentResourceNames"),
    Renamed = Table.RenameColumns(Expanded, {{"EquipmentResourceNames", "EquipmentResourceName"}}),
    FinalOutput = Table.Distinct(Table.TransformColumnTypes(Renamed, {{"EquipmentResourceName", type text}}))
in
    FinalOutput
