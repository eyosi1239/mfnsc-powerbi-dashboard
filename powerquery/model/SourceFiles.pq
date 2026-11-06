// Read only the exact active folders. Archive and nested folders never enter the model.
let
    Files = SharePoint.Files(pSiteUrl, [ApiVersion = 15]),
    Active = Table.SelectRows(Files, each
        List.Contains({pBookingsFolderUrl, pQualtricsFolderUrl, pUbiSimFolderUrl}, [Folder Path])
        and [Attributes]?[Hidden]? <> true),
    Tagged = Table.AddColumn(Active, "InputSource", each
        if [Folder Path] = pBookingsFolderUrl then "Bookings"
        else if [Folder Path] = pQualtricsFolderUrl then "Qualtrics" else "UbiSim", type text),
    DataFiles = Table.SelectRows(Tagged, each
        ([InputSource] = "Bookings" and Text.Lower([Extension]) = ".tsv")
        or ([InputSource] <> "Bookings" and Text.Lower([Extension]) = ".csv")),
    Missing = List.Difference({"Bookings", "Qualtrics", "UbiSim"}, List.Distinct(DataFiles[InputSource])),
    Checked = if not List.IsEmpty(Missing) then
        error Error.Record("Missing input files",
            "Upload exports to the active source folders, then refresh. If files are already there, check the configured Folder Path and access.",
            [Sources = Text.Combine(Missing, ", ")])
        else DataFiles
in
    Checked
