// One complete prepared release only. Never recurse into raw/archive folders.
let
    Files = if pSourceMode = "Local" then Folder.Contents(pSourceFolder)
        else if pSourceMode = "SharePoint" then
            Table.SelectRows(SharePoint.Files(pSiteUrl, [ApiVersion = 15]),
                each [Folder Path] = pPreparedFolderUrl)
        else error "pSourceMode must be Local or SharePoint.",
    Visible = Table.SelectRows(Files, each [Attributes]?[Hidden]? <> true),
    Manifests = Table.SelectRows(Visible, each [Name] = "manifest.json"),
    Manifest = if Table.RowCount(Manifests) <> 1 then error "Exactly one prepared manifest is required."
        else Json.Document(Manifests{0}[Content]),
    Entries = if Manifest[format] <> 2 then error "Regenerate inputs with preparation manifest format 2."
        else Manifest[files],
    Names = List.Transform(Entries, each [name]),
    DataFiles = Table.SelectRows(Visible, each List.Contains({".csv", ".tsv"}, Text.Lower([Extension]))),
    Checked = if List.Count(Names) <> List.Count(List.Distinct(Names))
        or not List.IsEmpty(List.Difference(Names, DataFiles[Name]))
        or not List.IsEmpty(List.Difference(DataFiles[Name], Names))
        or Table.RowCount(DataFiles) <> List.Count(Names)
        then error "Prepared release is missing files or contains stale/duplicate files."
        else DataFiles,
    Sized = Table.AddColumn(Checked, "VerifiedContent", each
        let FileName = [Name], Entry = List.Single(List.Select(Entries, each [name] = FileName)),
            Content = Binary.Buffer([Content])
        in if Binary.Length(Content) <> Entry[bytes] then error "Prepared file size differs from manifest."
            else Content, type binary),
    Result = Table.RenameColumns(Table.RemoveColumns(Sized, {"Content"}), {{"VerifiedContent", "Content"}})
in
    Result
