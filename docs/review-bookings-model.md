# Review: Bookings-authoritative model

## Branch scope and recovery

Branch `feat/bookings-authoritative-model` starts from current `origin/main` at
`28a2079` (PR #11 merged). It does **not** inherit the prototype commit or the full
implementation branch's extra history. Renaming the original branch would not
remove already-committed prototype files from a future push.

This is a source/preparation review, **not a tested or deployable report release**.
Changes are staged only: no commit, push, PR or deployment was made for this review.

Local layout:

- This review checkout is now the main project folder, on
  `feat/bookings-authoritative-model`, with the lightweight changes staged.
- Full working version: `output/full-dashboard-work/`, on
  `feat/bookings-authoritative-dashboard`, with its uncommitted code intact.
  A Git worktree is a second checkout with its own branch and staging area but
  shared repository history. Private samples and generated outputs remain in the
  main project folder; they were not copied into the full-code checkout.
- The switch also preserved both code states and patches under
  `output/switch-preservation/`; all transferred files were hash-verified.
- Extra recovery copy: original-root
  `output/review-preservation/full-working-code-before-slim-review.tar.gz`.
  All 100 code/documentation files were hash-verified against `file-sha256.json`;
  a tracked-change patch and Git-status record sit alongside it. No raw/prepared
  data, identity secrets or caches are in this archive. It is a local backup only.
- `test/integrated-dashboard-prototype` still points to `007ec59`. That historical
  commit does not include the later uncommitted work.

Do not stage the entire original working copy to prepare this smaller change.
Keeping its files locally preserves progress without making the commits the user
explicitly asked to defer.

## Why so many queries existed

The old layout contained three layers: original raw-source queries under
`powerquery/` and `powerquery/bookings/`, maintained integration queries under
`powerquery/prototype/`, and generated copies (`PrototypeModel.pq` plus eleven
`references/` files). References only select a table, e.g.
`PrototypeModel[FactActivity]`; they are not independent transformations. The large
bundle repeats maintained code to make pasting into Power Query practical.

This branch has **one maintained set in `powerquery/model/`**. Seven earlier source
files are replaced by their prepared-input counterparts at the new paths. Their
previous versions remain in Git history and the original working copy. Generated
bundle/reference files now go into ignored `output/powerquery/` on demand.

There are eighteen maintained queries, but only eleven model tables. Seven queries
are internal loaders, transformations or lookups. Separate files keep business
rules reviewable without maintaining a second thousand-line implementation.

```text
Restricted exports -> Python preparation using external key
 -> one prepared release + manifest
 -> PreparedFiles -> Qualtrics / Bookings / Ubisim
 -> ActivityStaging -> FactActivity + shared dimensions
 -> DAX headline metrics and separate UbiSim evidence
```

## Each maintained Power Query file

All paths below are under `powerquery/model/`.

| File | What it does | Why included now |
|---|---|---|
| `PreparedFiles.pq` | Retrieves binaries from one exact local/SharePoint prepared folder; checks manifest version, file set and byte sizes. | Operational input boundary preventing raw, archived or stale files entering the model. |
| `Qualtrics.pq` | Combines prepared monthly CSVs, aligns headers, parses types and removes descriptor-free subtotals. | Keeps genuine group sessions, including unknown dates; never invents learner identities. |
| `Bookings.pq` | Parses services/staff/resources, creates attendee ordinals and scheduled hours, retains otherwise-eligible VR rows. | Authoritative attendee activity without multiplying by appointment signup totals. |
| `Ubisim.pq` | Parses prepared attempts, roles, dates, durations and outcomes. | Retains validation evidence, including repeated attempts and non-learner roles. |
| `ServiceMap.pq` | Maps known UbiSim scenarios to provisional service keys. | Existing taxonomy for validation breakdowns; does not infer new alias equivalences. |
| `TermCalendar.pq` | Provisional academic term starts and sort order. | Dependency of the existing date dimension; calendar approval remains pending. |
| `ActivityStaging.pq` | Aligns source grains, assigns keys, duration basis, eligibility, exclusions and missing-input flags. | Central policy: Bookings VR counts, all UbiSim is validation-only. |
| `FactActivity.pq` | Selects/types common fact columns. | Core model table; a row is a group session, attendee place or person-attempt, not universally a session. |
| `DimDate.pq` | Calendar, month sorting and provisional terms. | Shared time filtering; no made-up dates for undated activity. |
| `DimProgram.pq` | Unique program/course combinations with stable text keys. | Shared program/course breakdowns without refresh-dependent numbering. |
| `DimService.pq` | Service labels/groups, sort order and provisional reportability. | Shared breakdowns and explicit excluded/unknown categories. |
| `DimLearner.pq` | Pseudonymous identities and first recorded source/date. | Existing star-schema dimension; headline distinct counts use eligible fact keys. |
| `BookingsActivityFacilitators.pq` | Activity-to-staff assignment links. | Existing optional bridge; avoids multiplying fact rows. |
| `BookingsActivityResources.pq` | Activity-to-equipment assignment links. | Existing optional bridge; keeps resource assignments separate from participation. |
| `DimFacilitator.pq` | Distinct pseudonymous staff codes. | Required by retained facilitator bridge; no staff-name lookup is shipped. |
| `DimEquipmentResource.pq` | Distinct equipment labels. | Required by retained resource bridge; not room capacity or occupancy. |
| `SourceCoverage.pq` | Source rows, date ranges, missing-input counts and cutoff. | Refresh-time diagnostics; source gaps do not establish zero usage. |
| `ModelChecks.pq` | Duplicate/orphan key checks, bridge integrity and UbiSim headline-exclusion check. | In-model operational acceptance checks, not a separate development test suite. |

The four assignment bridge/dimension files are optional for the first page, but
kept to preserve the existing schema and assignments. Removing them would reduce
model functionality rather than merely eliminate generated duplication. They do
not require bidirectional filters or inflate headline measures. Coverage and checks
are disconnected diagnostics, unaffected by report slicers.

### Old-to-new path mapping

| Previous main path | Replacement in `powerquery/model/` |
|---|---|
| `powerquery/qualtrics_sim_setup_ingest.pq` | `Qualtrics.pq` |
| `powerquery/ubisim_sessions_ingest.pq` | `Ubisim.pq` |
| `powerquery/bookings/bookings_sessions_ingest.pq` | `Bookings.pq` |
| `powerquery/bookings/bookings_activity_facilitators.pq` | `BookingsActivityFacilitators.pq` |
| `powerquery/bookings/bookings_activity_resources.pq` | `BookingsActivityResources.pq` |
| `powerquery/bookings/bookings_dim_facilitator.pq` | `DimFacilitator.pq` |
| `powerquery/bookings/bookings_dim_equipment_resource.pq` | `DimEquipmentResource.pq` |

Older design documents can reference historical paths/rules. Use this guide and
the combined data-quality review for current interpretation. NilsQuist's PR #10
remains open at inspection and must be reconciled deliberately before merging
changes touching these paths. This branch reuses the existing source transforms;
it does not integrate that PR or replace teammates' original authorship claims.

## Every other staged file and its justification

| File | Purpose | Why it belongs in this review |
|---|---|---|
| `dax/measures.dax` | Eighteen measures: scheduled hours, encounters, distinct identified learners, source counts, missing inputs, coverage dates, optional assigned hours and three UbiSim evidence measures. | Actual model logic, not report layout or test code. |
| `scripts/prepare_inputs.py` | Whitelists raw columns, normalizes emails, uses an external HMAC key, removes direct learner identities, codes staff, rejects known export overlaps and creates prepared inputs/manifest. | Required upstream operation; the data steward runs it before Power BI refresh. |
| `scripts/verify_prepared_release.py` | Checks file set, row counts, byte sizes and SHA256 hashes against the manifest. | Steward's pre-upload/refresh integrity check. M checks names/sizes but not SHA256. This is operational, not agent-only testing. |
| `scripts/build_model_bundle.py` | Generates a pasteable bundle and eleven table references into ignored output. | Enables browser authoring without committing duplicate generated code; never reads data or evaluates M. |
| `.gitignore` | Excludes output, prepared data, keys, caches and private report containers. | Prevents sensitive/generated artifacts being staged accidentally. |
| `README.md` | Current policy, layout and entry point to this guide. | Stops authors following obsolete query paths or prototype build instructions. |
| `docs/review-bookings-model.md` | This file: inclusion decisions, deferred inventory, recovery, build steps and pending acceptance. | Requested review record; consolidates overlapping handoff guides. |

`CONTRIBUTING.md`, existing schema/source-inventory documents, the combined review
and `scripts/verify_bookings_output.py` are inherited from main **unchanged**.
That verifier checks the historical saved Bookings workbook under the old policy;
it is neither a new addition nor an acceptance test for these new totals.
No new tests directory or development-validation scripts are staged.

## Deferred files explained

These remain in the original full working copy and the code recovery archive.
They are deferred from this review, not deleted or considered useless.

| Original file/path | Purpose | Reason deferred |
|---|---|---|
| `powerquery/prototype/PrototypeModel.pq` | Generated copy of the maintained M implementation. | Reproducible; new generator writes it under ignored output. |
| `powerquery/prototype/references/*.pq` (11) | One-line table selectors from that bundle. | Reproducible packaging, not independent logic. |
| `scripts/build_powerbi_project.py` | Generates PBIP/TMSL model and PBIR report layout from M/DAX. | Useful later, but the project has not been engine-refreshed or rendered. |
| `scripts/export_meeting_snapshot.py` | Creates Excel tables from prepared data for one-time web import. | Static meeting fallback, not the intended refresh pipeline. |
| `scripts/package_prototype.py` | Creates code and optional prepared-data transfer ZIPs separately. | Handoff convenience, unnecessary for source review. |
| `scripts/verify_prototype_snapshot.py` | Calculates reference totals from raw Bookings and saved Qualtrics/UbiSim outputs. | Development/reference validation requested to stay local for now. |
| `scripts/verify_powerbi_project.py` | Checks generated field bindings, key types and optional sample reconciliation. | Applies to deferred project; not engine execution. |
| `scripts/check_powerquery.cjs` | Parses M syntax with Microsoft's parser. | Development tool, not required by Power BI refresh. |
| `scripts/check_report_schema.cjs` | Validates generated report metadata against Microsoft JSON schemas. | Development tool for deferred report; not a rendering test. |
| `scripts/audit_booking_exports.py` | Reports cross-export exact subsets/conflicts without printing identities. | Useful future steward aid; preparation already rejects overlapping exports. |
| `tests/test_prototype.py` | Nine synthetic tests of identities, preparation, duplicate/stale rejection, manifest integrity and bundle synchronization. | Deferred as requested; valuable for eventual maintained automation. |
| `dax/validate-prototype.dax` | Queries for actual DAX-engine acceptance. | Validation asset deferred from this source review; needed before production acceptance. |
| `docs/validation/*.json` (2) | Aggregate baseline and additional-export overlap evidence. | Detailed validation output stays local; totals summarized below. |
| `docs/prototype-*.md` (4) | Historical model, Desktop build, validation and handoff guides. | Old prototype rules; omitted to avoid contradictory instructions. |
| `docs/meeting-snapshot-online.md` | Earlier Excel snapshot import instructions. | Static-snapshot route is not the intended refreshable model. |
| `docs/bookings-authoritative-implementation.md` | Full implementation and validation record. | Preserved detailed record; this guide serves the smaller branch. |
| `docs/sharepoint-refresh-runbook.md` | Full access/preparation/deployment history and instructions. | Essential steps are below; detailed notes remain in the full copy. |
| `AGENTS.md`, `docs/integrated-model-handoff.md` | Existing local agent guidance and supplied task context. | Preserved untouched; not staged as product/runtime deliverables. |

The old `prepare_prototype_inputs.py` and `build_prototype_bundle.py` become
`prepare_inputs.py` and `build_model_bundle.py` here; their functionality is retained.
The updated optional file-selection version of `verify_bookings_output.py` remains
in the full copy; this branch leaves main's existing version unchanged.

### The deferred Power BI project files

PBIR stores a visual per file. That is normal format structure, not many datasets.
The draft contains 29 files; none is staged in this branch.

| File/group under `powerbi/` | Purpose |
|---|---|
| `MFNSC.pbip` | Project entry point. |
| `MFNSC.SemanticModel/definition.pbism` | Model-format declaration. |
| `MFNSC.SemanticModel/model.bim` | Generated 11-table, 18-measure model, M partitions and eight relationships; no data cache. |
| `MFNSC.Report/definition.pbir` | Links report to model. |
| `MFNSC.Report/definition/report.json` | Report settings/theme metadata. |
| `MFNSC.Report/definition/version.json` | Report format version. |
| `MFNSC.Report/definition/pages/pages.json` | Page order and initial page. |
| `.../overview/page.json`, `.../validation/page.json` | Page names, sizes and settings. |
| `.../overview/visuals/card_0/visual.json` | Encounters card. |
| `.../overview/visuals/card_1/visual.json` | Identified learners card. |
| `.../overview/visuals/card_2/visual.json` | Provisional scheduled-hours card. |
| `.../overview/visuals/slicer_0/visual.json` | Month slicer. |
| `.../overview/visuals/slicer_1/visual.json` | Program slicer. |
| `.../overview/visuals/slicer_2/visual.json` | Service-group slicer. |
| `.../overview/visuals/trend/visual.json` | Monthly scheduled-hours chart by source. |
| `.../overview/visuals/program/visual.json` | Program breakdown bar chart. |
| `.../overview/visuals/services/visual.json` | Service breakdown table. |
| `.../overview/visuals/definitions/visual.json` | Visible metric definitions. |
| `.../overview/visuals/caveats/visual.json` | Coverage, missing-date and provisional-rule notes. |
| `.../validation/visuals/validation_card_0/visual.json` | UbiSim learner-attempt count. |
| `.../validation/visuals/validation_card_1/visual.json` | UbiSim recorded learner hours. |
| `.../validation/visuals/validation_card_2/visual.json` | UbiSim identified learners. |
| `.../validation/visuals/validation_month/visual.json` | Validation month slicer. |
| `.../validation/visuals/validation_trend/visual.json` | Attempt trend. |
| `.../validation/visuals/validation_note/visual.json` | Explains validation-only scope and absence of appointment matching. |
| `.../validation/visuals/coverage/visual.json` | Source coverage table. |
| `.../validation/visuals/checks/visual.json` | Model checks table. |
| `.../validation/visuals/exclusions/visual.json` | Exclusion and missing-input diagnostics. |

## Using the retained model

### 1. Prepare and upload

The user confirmed a data steward will manually prepare each first release on an
approved computer. Use selected, non-overlapping raw exports and a new separate
output folder. Keep the stable HMAC key outside Git, SharePoint data folders and
Power BI. The previous temporary key path was unavailable: recover it or deliberately
establish a replacement and rebuild the complete history. Never mix keys/releases.

```sh
python3 scripts/prepare_inputs.py --source /approved/selected-raw \
  --output /approved/prepared/RELEASE_ID --key-file /approved/secure/identity.key
python3 scripts/verify_prepared_release.py /approved/prepared/RELEASE_ID
```

Qualtrics uses non-overlapping monthly exports; UbiSim uses exactly one full-history
export; Bookings uses non-overlapping periods with all attendee rows preserved.
Corrected exports replace previous versions. Prepared records remain pseudonymous,
not public; review future free text before transfer.

Upload one complete verified release to
`Shared Documents/Qualtrics_Booking_Files/normalized/RELEASE_ID/`, manifest last.
Do not modify the release being refreshed. Keep raw originals restricted and prior
releases separate. The user created raw/normalized/archive folders; the connector
still returns null metadata and the site homepage requested access. The user has
requested site access; approval and a successful retry are pending. No authenticated
connector file inventory or cloud refresh has been verified.

### 2. Generate and load Power Query

Run `python3 scripts/build_model_bundle.py`. Settings are near the top of its bundle
header: source mode, local folder, site, exact prepared-folder URL and explicit
source-local cutoff. Local mode is the default; SharePoint paths are placeholders
until verified. Use the exact Folder Path returned by SharePoint, not a sharing link.
Rebuild after maintained source/settings edits.

Create a blank query named `IntegratedModel` in Power Query online, paste
`output/powerquery/IntegratedModel.pq`, and keep this record-returning helper out of
model load. Expose eleven table queries using the generated `references/` files.
The exact helper-load controls must be verified in the user's tenant. Do not also
load all eighteen maintained/internal queries separately. The user enters their
organizational credentials; Power BI never runs Python or receives the identity key.

### 3. Relationships and measures

Keep these active, one-to-many, **single-direction from one side to many side**:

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

Keys are text on both sides except ServiceKey (whole number). Blank fact date and
learner keys are intentional. Mark DimDate[Date] as the date column. Sort MonthName
by MonthNumber, YearMonth by YearMonthSort, Term by TermSortOrder and Service by
SortOrder. Hide technical keys and raw numeric inputs from routine visual authoring.
SourceCoverage and ModelChecks remain disconnected.

Create each definition in `dax/measures.dax` separately on FactActivity. Core
measures apply eligibility inside the calculation. Do not apply a report-level
eligibility filter, which would hide UbiSim evidence. Encounters are repeat attendee
places/group participants; identified learners are distinct eligible Bookings keys
only. Bookings customers being learners remains provisional. Qualtrics supplies no
individual identities. Scheduled hours are not attendance proof. UbiSim evidence
measures count all recorded learner attempts, including short/repeated/future rows,
independently of headline eligibility. Optional facilitator assigned hours are not
additive across staff and are not verified staff workload.

### 4. Accept in Power BI before deployment

Refresh all eleven tables, verify every ModelChecks failure count is zero, reconcile
DAX, check keys and relationship directions, date/program/service slicers, unknown
dates, missing inputs, distinct totals and UbiSim exclusion/evidence visibility.
Then build the cards, trend, program/service breakdowns and separate validation
section using verified fields. No room-utilization percentages or no-show claims.
Automated matching remains deferred; there is no assumed shared appointment ID.

The disposable old web report may be replaced once the new result is validated and
the exact destination is identified. Browser authoring in My workspace is the current
route to investigate; no Windows installation is required merely to review this code.
Shared publishing license/role/destination remain pending separately from SharePoint.

## Evidence and reviewer checklist

The full version passed nine Python tests, M parsing and report JSON schema checks.
Those did not execute Power Query or DAX or render a report. This slim version is
also **not runtime validated**; tests and acceptance assets remain preserved locally.

Frozen cutoff: **2026-10-28 00:00**, source-local. Reference Python totals:

| Source | Fact rows | Eligible rows | Encounters | Scheduled hours | Headline identified learners |
|---|---:|---:|---:|---:|---:|
| Qualtrics | 118 | 118 | 1,070 | 1,978.50 | unavailable |
| Bookings | 1,580 | 1,572 | 1,572 | 1,257.916667 | 344 |
| UbiSim | 4,074 | 0 | 0 | 0 | excluded |
| Total | 5,772 | 1,690 | 2,642 | 3,236.416667 | 344 |

No-row DAX results can be BLANK instead of zero. UbiSim validation has 3,991 learner
attempts, 882.805278 recorded hours and 144 identified learners. Three Qualtrics rows
are undated (27 encounters/54 hours); two lack contact-hour inputs. Distinct totals
are not additive. Bookings has 1,419 eligible appointment IDs, not encounters.
Additional exports (9)/(10) exactly duplicate subsets of (6)/(7); select complete
sample exports (6), (7), (8), not all five. These are frozen sample expectations,
not today's usage or evidence that the new M/DAX has executed.

Before committing, review:

- One maintained query set and the old-to-new path moves.
- Operational purpose/ownership of preparation, release verification and bundling.
- Eligibility in ActivityStaging/Bookings; remaining exclusions/categories are provisional.
- Retained optional assignment bridges and the overlap with open Qualtrics PR #10.
- Deferred report/test work and the requirement for real engine acceptance.

From **this worktree**, inspect `git status --short`, `git diff --cached --stat`
and `git diff --cached`. After your review, you control when to commit and push.
Main changes require a PR and one approval under CONTRIBUTING.md. Staged files
are source/documentation only; raw data and keys are never part of a commit.
