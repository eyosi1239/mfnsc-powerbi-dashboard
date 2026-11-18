# Review: direct SharePoint model

## Scope

Branch: `feat/bookings-authoritative-model`. This is a source/model review, not a
deployed or engine-validated report. Commit and push remain the user's decision.

The client removed the pseudonymization requirement. Raw SharePoint exports now
feed Power Query directly. There is no preparation script, secret key, prepared
release, manifest or recurring Python task. Email keys use trim/lowercase only;
no domain corrections or guessed identity merges are applied. Bookings remains
authoritative for VR encounters and scheduled hours; UbiSim is validation only.

The separate full implementation, old workflow notes and recovery artifacts are
local and ignored, outside this branch's tracked files. They are not installation
instructions for this version. Historical design/review documents may describe
older rules; this guide describes the current maintained queries.

## Megan's update workflow

1. Upload a new non-overlapping Bookings/Qualtrics period to its source folder.
2. For a correction or overlapping cumulative export, replace the superseded file
   or move it to archive outside the active source folder before adding the new one.
   Keep the rest of the history: do not remove a whole older export if the new file
   replaces only part of its period. Obtain complete non-overlapping exports instead.
3. Keep one selected UbiSim CSV. Replace it only with an export covering the history
   intended for the validation report. Monthly-only exports must not silently replace
   full history; multiple UbiSim files need a separately agreed loading rule.
4. Finish all uploads/moves, then refresh Power BI. Do not refresh partway through
   replacing files. No automatic upload-triggered refresh or schedule is configured.
5. If refresh flags overlapping files, read its file list and move only superseded
   versions to archive. If both records are genuine, ask the model author to review;
   the model never silently chooses a winner or deletes repeated attempts.

Only files directly in the configured source folders are read. Nested folders and
archive are excluded. Bookings reads TSV; Qualtrics and UbiSim read CSV. Filenames
can change, but column headers and the source-folder placement matter. Do not put
unrelated CSV/TSV files in these folders. No folders or data have been changed remotely.

## SharePoint configuration and first test

Site: `https://mnscu.sharepoint.com/teams/MNSU-Simulation-Gold-Team`

Library/parent: `Shared Documents/Simulation_Dashboard_Data/`

| Active folder | Initial raw files |
|---|---|
| `raw/Bookings/` | `BookingsReportingData (6).tsv`, `BookingsReportingData (7).tsv`, `BookingsReportingData (8).tsv` |
| `raw/Qualtrics/` | `Qualtrics RAW Data(Feb 25).csv`, `Qualtrics RAW Data(Mar 25).csv`, `Qualtrics RAW Data(April 25).csv` |
| `raw/UbiSim/` | `sessions-done (4).csv` |

Leave Bookings (9)/(10), newer UbiSim exports, the newer Qualtrics survey export,
PDFs and Excel workbooks out of the first comparison. Additional exports need a
separate coverage/schema review. UbiSim (4) contains 4,074 raw records; it is the
selected historical baseline, not a claim that every future export is cumulative.

The builder uses the site root and exact folder URLs, with spaces and trailing
slashes, derived from the supplied folder links. Sharing-link query parameters
are not retained. The user reports access; the assistant has not authenticated to
SharePoint or verified its file inventory. Check `Folder Path` in the connector
and correct the settings if its returned paths differ. Credentials belong in Power
BI's organizational sign-in connection, not the repository.

## Author setup

Run:

```sh
python3 scripts/build_model_bundle.py
```

Create a blank query called `IntegratedModel`, paste the generated
`output/powerquery/IntegratedModel.pq`, and keep this record-returning helper out of
model load. Create the eleven table queries using `output/powerquery/references/`.
The tenant's authoring/load controls still need testing. Do not also load all
internal queries independently. Rebuild/reinstall only when changing query code.

The initial `pRefreshDateTime` remains `#datetime(2026, 10, 28, 0, 0, 0)` to keep
the baseline comparison reproducible. It controls future-activity exclusion, not
refresh timing. Before ongoing use, agree the center-local cutoff/timezone policy;
leaving this value fixed would continue excluding later bookings. Changing it will
change expected totals. Automatic date advancement/scheduling is not implemented.

Refresh all tables after switching from hashed to readable keys. Do not combine
old cached/prepared tables with these new outputs. The schema and DAX remain the
same, but identifier values and readable facilitator labels change.

## Maintained files and why they exist

There are eighteen M definitions and eleven exposed model tables. Internal
transformations/lookup tables are bundled, not independently loaded.

| File under `powerquery/model/` | Responsibility |
|---|---|
| `SourceFiles.pq` | Lists SharePoint files, filters exact source folders and extensions, and flags missing source families. Replaces the prepared-file/manifest loader. |
| `Bookings.pq` | Reads raw attendee rows, normalizes emails, preserves original booking IDs/names, parses services/staff/equipment, rejects cross-file booking overlap and assigns attendee ordinals. |
| `Qualtrics.pq` | Combines survey exports, validates required headers, creates row IDs, rejects repeated response IDs/possible cross-file duplicate sessions, parses values and removes subtotal-like rows. |
| `Ubisim.pq` | Requires one raw export, normalizes emails, creates record IDs while retaining repeated attempts, parses roles/durations/outcomes and retains names. |
| `ActivityStaging.pq` | Aligns the three grains; assigns keys, duration basis, eligibility, exclusion reasons and missing-input flags. All UbiSim remains validation-only. |
| `FactActivity.pq` | Selects/types the common activity columns. A row is not universally a session or a person. |
| `DimService.pq` | Service taxonomy, labels, ordering and provisional reportability. |
| `ServiceMap.pq` | Known UbiSim scenario-to-service mapping, not appointment matching. |
| `TermCalendar.pq` | Provisional academic term boundaries. |
| `DimDate.pq` | Continuous calendar with month sorting and term attributes. |
| `DimProgram.pq` | Distinct program/course combinations and stable keys. |
| `DimLearner.pq` | Normalized email keys and first recorded activity date/source. Count eligible fact keys for headline learners, not dimension rows. |
| `BookingsActivityFacilitators.pq` | Separate activity/staff assignments; does not multiply fact rows. |
| `BookingsActivityResources.pq` | Separate activity/equipment assignments; does not imply occupancy or utilization. |
| `DimFacilitator.pq` | Distinct readable staff names. |
| `DimEquipmentResource.pq` | Distinct equipment labels. |
| `SourceCoverage.pq` | Refresh-time counts/date coverage/missing inputs/cutoff; disconnected from slicers. |
| `ModelChecks.pq` | Duplicate/orphan key checks, bridge integrity and zero UbiSim headline contributors. |

`dax/measures/` contains the three measures used by the planned visuals, one
per `.dax` file. Create each separately on `FactActivity` using **New measure**
and the file's contents. These are DAX measures, not Power Query queries. The developer-only
`scripts/build_model_bundle.py` packages the M definitions and table references;
it does not execute queries, create measures, relationships/visuals or deploy anything.

Source names/emails remain available in the internal Bookings/UbiSim queries.
Normalized email is exposed as `LearnerKey` in the existing fact/learner tables;
readable staff names flow into assignment tables. Additional source columns remain
in the original SharePoint files. No contact list, appointment matching, or no-show
classification has been added; those require separate reporting requirements.

## Identifier and overlap limits

- Bookings: original Booking ID plus attendee ordinal. Multiple attendees within
  one export are allowed; the same Booking ID in different files blocks refresh.
  Reordering attendees may change their technical row IDs, not learner identity.
- Qualtrics: original Response ID with a source prefix when available; otherwise
  filename plus row number. Renaming/reordering a no-ID export changes those IDs.
  Repeated response IDs block refresh. Identical selected survey fields across
  files also flag possible overlap, including older months without Response IDs.
  This cannot detect every corrected/reformatted duplicate without a source ID;
  it can also flag genuinely identical sessions. It never automatically deduplicates.
- UbiSim: a JSON composite of normalized email, role, source timestamp, scenario
  and attempt plus an occurrence number. No hash or key. Repeated records stay
  separate. This is a technical record identifier, not a shared appointment ID.

## Relationships and measures

Use active one-to-many relationships, **single-direction from one to many**:

| One side | Many side |
|---|---|
| DimDate[DateKey] | FactActivity[DateKey] |
| DimProgram[ProgramKey] | FactActivity[ProgramKey] |
| DimService[ServiceKey] | FactActivity[ServiceKey] |
| DimLearner[LearnerKey] | FactActivity[LearnerKey] |
| FactActivity[ActivityId] | BookingsActivityFacilitators[ActivityId] |
| DimFacilitator[FacilitatorName] | BookingsActivityFacilitators[FacilitatorName] |
| FactActivity[ActivityId] | BookingsActivityResources[ActivityId] |
| DimEquipmentResource[EquipmentResourceName] | BookingsActivityResources[EquipmentResourceName] |

Keys are text except ServiceKey (whole number). Blank learner/date keys are
intentional. Mark DimDate[Date] as the date column. Sort MonthName by MonthNumber,
YearMonth by YearMonthSort, Term by TermSortOrder and Service by SortOrder.
SourceCoverage and ModelChecks stay disconnected. Hide technical keys and raw
numeric inputs from routine visual authoring; do not add bidirectional filters.

Create the definitions in `dax/measures/` separately on FactActivity. Contact
hours and activity counts include eligible Bookings and Qualtrics rows; the
learner-count visual uses Qualtrics participant encounters only. Qualtrics
participant encounters count participation per session, not unique people.
UbiSim remains excluded by `CountsTowardMetrics`. Do not add a report-wide
eligibility filter.

Scheduled hours are not attendance. Staff assigned hours are not additive
across staff. Service/program mappings, terms and Bookings customers being
learners remain provisional. No room utilization or unmatched-booking/no-show
claim is supported.

## Acceptance before deployment

The historical Python reference totals at the frozen cutoff are:

| Source | Fact rows | Eligible rows | Encounters | Scheduled hours | Headline identified learners |
|---|---:|---:|---:|---:|---:|
| Qualtrics | 118 | 118 | 1,070 | 1,978.50 | unavailable |
| Bookings | 1,580 | 1,572 | 1,572 | 1,257.916667 | 344 |
| UbiSim | 4,074 | 0 | 0 | 0 | excluded |
| Total | 5,772 | 1,690 | 2,642 | 3,236.416667 | 344 |

UbiSim validation: 3,991 learner attempts, 882.805278 recorded hours, 144 identified
learners. Three Qualtrics sessions are undated (27 encounters/54 hours); two lack
contact inputs. Bookings has 1,419 eligible booking IDs. These are baseline targets,
not evidence that the new Power Query/DAX has executed. No-row DAX can return BLANK.

Refresh eleven tables, check every ModelChecks failure count is zero, reconcile
DAX totals, test slicers/relationships/missing dates, and inspect source coverage.
Test an overlapping export in a disposable test setup: refresh should fail with an
actionable message, then succeed after the superseded file is removed. Verify that
UbiSim evidence stays visible without entering headlines. Only then build/validate
the first report and agree its deployment destination. Shared publishing access
and licenses remain a separate issue.

Review staged changes with `git diff --cached`. No raw inputs, caches, local tests,
retirement notes or preserved work belong in the commit. Main changes require a PR
and one approval under CONTRIBUTING.md. The user commits and pushes after testing.
