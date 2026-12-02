// Direct raw SharePoint exports. Original identities and booking IDs are retained.
// SD-26: One row per attendee; eligible VR rows contribute to headline metrics.
let
    RefreshDateTime = pRefreshDateTime,

    NormalizeText = (value as nullable text) as nullable text =>
        if value = null then null else
        let trimmed = Text.Trim(value)
        in if trimmed = "" then null else trimmed,

    CollapseSpaces = (value as nullable text) as nullable text =>
        if value = null then null else NormalizeText(
            Text.Combine(List.Select(Text.SplitAny(value, " #(tab)#(cr)#(lf)"), each _ <> ""), " ")
        ),

    RequiredColumns = {
        "Date Time", "Customer Name", "Customer Email", "Staff Name", "Service",
        "Location", "Duration (mins.)", "Event Type", "Booking Id"
    },

    Source = SourceFiles,
    ExportFiles = Table.Sort(Table.SelectRows(Source, each
        [InputSource] = "Bookings"
        and Text.Lower([Extension]) = ".tsv"
    ), {{"Folder Path", Order.Ascending}, {"Name", Order.Ascending}}),

    ReadExport = (content as binary, fileName as text) as table =>
        let
            csv = Csv.Document(content, [Delimiter = "#(tab)", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]),
            promoted = Table.PromoteHeaders(csv, [PromoteAllScalars = true]),
            selected = Table.SelectColumns(promoted, RequiredColumns),
            indexed = Table.AddIndexColumn(selected, "SourceRowNumber", 1, 1, Int64.Type),
            tagged = Table.AddColumn(indexed, "SourceFile", each fileName, type text)
        in tagged,

    ReadFiles = Table.AddColumn(ExportFiles, "Data", each ReadExport([Content], [Name])),
    Combined = if Table.IsEmpty(ExportFiles) then
        error "Upload a Bookings TSV export to raw/Bookings, then refresh."
        else Table.Combine(ReadFiles[Data]),

    SchemaRenameMap = {
        {"Date Time", "SessionDateTime"}, {"Customer Name", "LearnerName"},
        {"Customer Email", "LearnerEmail"}, {"Staff Name", "StaffNamesRaw"},
        {"Service", "ServiceRaw"}, {"Location", "LocationCode"},
        {"Duration (mins.)", "DurationMinutes"}, {"Event Type", "BookingEventType"},
        {"Booking Id", "BookingId"}
    },
    Renamed = Table.RenameColumns(Combined, SchemaRenameMap),
    WithLearnerKey = Table.AddColumn(Renamed, "LearnerKey", each
        if NormalizeText([LearnerEmail]) = null then null else Text.Lower(Text.Trim([LearnerEmail])), type nullable text),
    TextColumns = {"LearnerKey", "LearnerName", "LearnerEmail", "StaffNamesRaw", "ServiceRaw", "LocationCode", "BookingEventType", "BookingId"},
    TextColumnsNormalized = Table.TransformColumns(WithLearnerKey,
        List.Transform(TextColumns, each {_, NormalizeText, type nullable text})
    ),
    BookingFiles = Table.Group(TextColumnsNormalized, {"BookingId"}, {
        {"Files", each List.Distinct([SourceFile]), type list}
    }),
    Overlaps = Table.SelectRows(BookingFiles, each List.Count([Files]) > 1),
    CheckedExports = if Table.IsEmpty(TextColumnsNormalized) then
        error "The Bookings exports have no attendee rows. Upload a populated export, then refresh."
        else if List.Contains(TextColumnsNormalized[BookingId], null) then
        error "A Bookings row has no Booking Id. Correct or replace its export, then refresh."
        else if not Table.IsEmpty(Overlaps) then
            error Error.Record("Overlapping Bookings exports",
                "The same bookings appear in multiple files. Move superseded exports to archive outside raw/Bookings, keep one complete version of each period, then refresh.",
                [Files = Text.Combine(List.Sort(List.Distinct(List.Combine(Overlaps[Files]))), ", ")])
        else TextColumnsNormalized,
    TypedColumns = Table.TransformColumns(CheckedExports, {
        {"SessionDateTime", each try DateTime.FromText(_, "en-US") otherwise null, type nullable datetime},
        {"DurationMinutes", each try Int64.From(Number.FromText(_, "en-US")) otherwise null, Int64.Type}
    }),

    ParseService = (service as nullable text, customer as nullable text) as record =>
        let
            parts = if service = null then {} else List.Transform(Text.Split(service, " - "), CollapseSpaces),
            normalizedCustomer = CollapseSpaces(customer),
            hasName = if List.Count(parts) < 2 or normalizedCustomer = null then false else
                Comparer.OrdinalIgnoreCase(List.Last(parts), normalizedCustomer) = 0,
            activityParts = if hasName then List.RemoveLastN(parts, 1) else parts,
            activity = if List.IsEmpty(activityParts) then null else activityParts{0},
            detail = if List.Count(activityParts) < 2 then null else NormalizeText(Text.Combine(List.Skip(activityParts), " - ")),
            withoutName = if List.IsEmpty(activityParts) then null else Text.Combine(activityParts, " - "),
            upper = if withoutName = null then "" else Text.Upper(withoutName),
            compact = Text.Remove(if activity = null then "" else Text.Upper(activity), " "),
            courseDigits = if Text.StartsWith(compact, "NURS") then Text.Start(Text.Range(compact, 4), 3)
                else if Text.StartsWith(compact, "357PP/FOLEY") then "357" else null,
            course = if courseDigits = null then null else
                if Text.Length(courseDigits) = 3 and Text.Select(courseDigits, {"0".."9"}) = courseDigits
                then "NURS " & courseDigits else null,
            isVR = Text.Contains(upper, "VR:"),
            isTestBooking = Text.StartsWith(upper, "TEST "),
            isAdministrative = List.Contains({"TIME OFF", "MLK - CENTER CLOSED", "SPRING BTREAK", "SPRING BREAK"}, upper),
            serviceKey = if isTestBooking then 91 else if isAdministrative then 90
                else if Text.StartsWith(upper, "VR: 1ST SEMESTER SCENARIOS") then 1
                else if Text.StartsWith(upper, "VR: 2ND SEMESTER SCENARIOS") then 2
                else if Text.StartsWith(upper, "VR: 3RD SEMESTER SCENARIOS") then 3
                else if Text.Contains(upper, "RETEST") then 9
                else if Text.Contains(upper, "FINAL PERFORMANCE EVALUATION") then 8
                else if Text.Contains(upper, "COMPETENCY") or Text.Contains(upper, "TESTOUT")
                    or Text.Contains(upper, "TEST OUT") then 7
                else if upper = "SIM CENTER SCAVENGER HUNT" then 10
                else if upper = "OPEN LAB W/GRACE" or upper = "IV ARM PRACTICE SESSION (SIGN UP WITH PARTNER)" then 11
                else if upper = "ATHLETIC TRAINING - VIRTUAL VISIT SIMULATION" then 12
                else if upper = "REVERSE SIMULATION RECORDINGS" then 13
                else if upper = "DISASTER SIM" then 14 else null
        in [
            CourseNumber = course, ActivityName = activity, ActivitySubType = detail,
            StudentName = if hasName then List.Last(parts) else null,
            ServiceKey = serviceKey,
            ActivityType = if serviceKey = 7 then "Skills Competency Check"
                else if serviceKey = 8 then "Final Performance Evaluation"
                else if serviceKey = 9 then "Skills Retest"
                else if serviceKey = 1 then "VR Simulation – 1st Semester"
                else if serviceKey = 2 then "VR Simulation – 2nd Semester"
                else if serviceKey = 3 then "VR Simulation – 3rd Semester"
                else if serviceKey = 10 then "Orientation"
                else if serviceKey = 11 then "Open Lab / Practice"
                else if serviceKey = 12 then "Virtual Visit Simulation"
                else if serviceKey = 13 then "Reverse Simulation"
                else if serviceKey = 14 then "Disaster Simulation"
                else if serviceKey = 90 then "Administrative Block"
                else if serviceKey = 91 then "Test Booking" else null,
            ServiceDetail = detail, IsTestingSession = List.Contains({7, 8, 9}, serviceKey),
            IsVRService = isVR, IsAdministrativeBlock = isAdministrative, IsTestBooking = isTestBooking
        ],

    WithService = Table.AddColumn(TypedColumns, "ParsedService", each ParseService([ServiceRaw], [LearnerName])),
    ServiceExpanded = Table.ExpandRecordColumn(WithService, "ParsedService", {
        "CourseNumber", "ActivityName", "ActivitySubType", "StudentName", "ServiceKey",
        "ActivityType", "ServiceDetail", "IsTestingSession", "IsVRService", "IsAdministrativeBlock", "IsTestBooking"
    }),

    IsResource = (token as text) as logical =>
        let
            upper = Text.Upper(token),
            suffix = if Text.StartsWith(upper, "VRHEADSET#") then Text.Range(upper, 10)
                else if Text.StartsWith(upper, "VALT#") then Text.Range(upper, 5) else ""
        in suffix <> "" and Text.Select(suffix, {"0".."9"}) = suffix,

    ParseStaff = (staff as nullable text) as record =>
        let
            tokens = if staff = null then {} else List.Select(List.Transform(Text.Split(staff, ","), Text.Trim), each _ <> ""),
            resources = List.Distinct(List.Transform(List.Select(tokens, IsResource), Text.Upper)),
            humanTokens = List.Select(tokens, each not IsResource(_)),
            // Human names use "Last, First" inside the comma-delimited staff list.
            humans = if Number.Mod(List.Count(humanTokens), 2) <> 0 then
                error "Unpaired human Staff Name token; review this booking."
                else List.Distinct(List.Transform(List.Split(humanTokens, 2), each Text.Combine(_, ", ")))
        in [
            FacilitatorNames = NormalizeText(Text.Combine(humans, "; ")),
            EquipmentResourceNames = NormalizeText(Text.Combine(resources, "; "))
        ],

    WithStaff = Table.AddColumn(ServiceExpanded, "ParsedStaff", each ParseStaff([StaffNamesRaw])),
    StaffExpanded = Table.ExpandRecordColumn(WithStaff, "ParsedStaff", {"FacilitatorNames", "EquipmentResourceNames"}),
    AddIsVR = Table.AddColumn(StaffExpanded, "IsVR", each [IsVRService] or
        ([EquipmentResourceNames] <> null and Text.Contains([EquipmentResourceNames], "VRHEADSET#")), type logical),

    // BookingId + email has collisions; retain an ordinal for every attendee.
    OrderedAttendees = Table.Sort(AddIsVR, {{"SourceFile", Order.Ascending}, {"SourceRowNumber", Order.Ascending}}),
    AttendeesByBooking = Table.Group(OrderedAttendees, {"BookingId"}, {{"Attendees", each
        Table.AddIndexColumn(Table.Sort(_, {{"SourceFile", Order.Ascending}, {"SourceRowNumber", Order.Ascending}}),
            "AttendeeOrdinal", 1, 1, Int64.Type), type table
    }}),
    IndexedAttendees = if Table.IsEmpty(OrderedAttendees) then
        Table.AddIndexColumn(OrderedAttendees, "AttendeeOrdinal", 1, 1, Int64.Type)
        else Table.Combine(AttendeesByBooking[Attendees]),

    AddSourceRecordId = Table.AddColumn(IndexedAttendees, "SourceRecordId", each
        if [BookingId] = null then error "A Bookings row has no Booking Id."
        else [BookingId] & "|" & Text.From([AttendeeOrdinal], "en-US"), type text),
    AddActivityId = Table.AddColumn(AddSourceRecordId, "ActivityId", each ActivityKey("Bookings", [SourceRecordId]), type text),
    AddSourceSystem = Table.AddColumn(AddActivityId, "SourceSystem", each "Bookings", type text),
    AddSessionDate = Table.AddColumn(AddSourceSystem, "SessionDate", each
        if [SessionDateTime] = null then null else DateTime.Date([SessionDateTime]), type nullable date),
    AddDateKey = Table.AddColumn(AddSessionDate, "DateKey", each
        if [SessionDate] = null then null else Date.ToText([SessionDate], "yyyyMMdd"), type nullable text),
    AddDurationHours = Table.AddColumn(AddDateKey, "DurationHours", each
        if [DurationMinutes] = null then null else [DurationMinutes] / 60, type nullable number),
    AddParticipantCount = Table.AddColumn(AddDurationHours, "ParticipantCount", each 1, Int64.Type),
    AddIsLearner = Table.AddColumn(AddParticipantCount, "IsLearner", each true, type logical),
    AddIsFuture = Table.AddColumn(AddIsLearner, "IsFuture", each
        if [SessionDateTime] = null then null else [SessionDateTime] > RefreshDateTime, type nullable logical),
    AddCountsTowardMetrics = Table.AddColumn(AddIsFuture, "CountsTowardMetrics", each
        [SessionDateTime] <> null and [DurationHours] <> null and [DurationHours] >= 0
        and [IsFuture] = false and not [IsAdministrativeBlock] and not [IsTestBooking]
        and [ServiceKey] <> null and [ServiceKey] <> 14, type logical),
    AddAttemptNumber = Table.AddColumn(AddCountsTowardMetrics, "AttemptNumber", each null, Int64.Type),
    AddProgram = Table.AddColumn(AddAttemptNumber, "Program", each
        if [CourseNumber] <> null or [ActivityName] = "IV MED ADMIN" or List.Contains({1, 2, 3}, [ServiceKey]) then "Nursing – Undergraduate (PLP)"
        else if [ServiceKey] = 12 then "Athletic Training"
        else "Unassigned", type text),

    ParsedColumnsTyped = Table.TransformColumnTypes(AddProgram, {
        {"CourseNumber", type text}, {"ActivityName", type text}, {"ActivitySubType", type text},
        {"StudentName", type text}, {"ServiceKey", Int64.Type}, {"ActivityType", type text},
        {"ServiceDetail", type text}, {"IsTestingSession", type logical},
        {"IsVRService", type logical}, {"IsAdministrativeBlock", type logical}, {"IsTestBooking", type logical},
        {"FacilitatorNames", type text}, {"EquipmentResourceNames", type text}
    }),
    FinalColumnOrder = {
        "ActivityId", "SourceSystem", "SourceRecordId", "DateKey", "SessionDate", "SessionDateTime",
        "ServiceKey", "ActivityType", "ServiceDetail", "Program", "CourseNumber",
        "LearnerKey", "ParticipantCount", "DurationHours", "IsLearner", "IsFuture", "CountsTowardMetrics",
        "IsVR", "IsTestingSession", "IsAdministrativeBlock", "IsTestBooking",
        "AttemptNumber", "BookingId", "LearnerName", "LearnerEmail", "StudentName",
        "ActivityName", "ActivitySubType", "FacilitatorNames", "EquipmentResourceNames",
        "LocationCode", "BookingEventType", "SourceFile", "SourceRowNumber", "AttendeeOrdinal"
    },
    FinalOutput = Table.Sort(Table.SelectColumns(ParsedColumnsTyped, FinalColumnOrder),
        {{"SourceFile", Order.Ascending}, {"SourceRowNumber", Order.Ascending}})
in
    FinalOutput
