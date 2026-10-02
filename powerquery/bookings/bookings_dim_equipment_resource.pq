let
    Source = Table.SelectColumns(BookingsActivityResources, {"EquipmentResourceName"}),
    AssignedOnly = Table.SelectRows(Source, each [EquipmentResourceName] <> null and Text.Trim([EquipmentResourceName]) <> ""),
    FinalOutput = Table.Sort(Table.Distinct(AssignedOnly), {{"EquipmentResourceName", Order.Ascending}})
in
    FinalOutput
