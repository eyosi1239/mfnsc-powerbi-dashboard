# MFNSC simulation-center model

**Bookings supplies VR encounters and scheduled hours. UbiSim is validation
only for now; Qualtrics supplies group sessions without individual learner identities.**

The model reads raw exports directly from three SharePoint folders. Megan uploads
new exports or replaces superseded ones. No automatic pulling yet.

This is partial validation: Power BI rejected the fact-to-facilitator
relationship because of a uniqueness error. Its cause remains unresolved despite
the passing query checks. Relationship and DAX validation are not complete.

```text
SharePoint raw/Bookings, raw/Qualtrics, raw/UbiSim
  -> SourceFiles -> source transformations -> ActivityStaging
  -> FactActivity + dimensions -> DAX measures -> report

powerquery/model/                  maintained M queries
scripts/build_model_bundle.py      developer-only query packaging
dax/measures.dax                   headline and validation measures
```

Developers run `python3 scripts/build_model_bundle.py` when changing the query
code. Install the generated `output/powerquery/IntegratedModel.pq` and its eleven
`references/` queries in Power Query. This script does not execute M, upload data,
configure relationships, publish a report or trigger refresh. Megan never needs
to run it. Normal data refreshes reuse the installed queries.

Name the container query `IntegratedModel` and disable its load. Enable load for
the eleven reference queries. Create each definition in `dax/measures.dax` as a
separate measure; the builder does not install measures or relationships.

The intended relationships are active, one-to-many, with single-direction
filtering from the first table to the second:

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

**Some of this relationship was rejected I am still trying to find out why. The fact-to-facilator relathionship because of uniquness error this shouldn't be happening because the activityId is unique. also e** 

Source folders are configured in the builder. The initial test cutoff remains
**2026-10-28 00:00**, source-local, for comparison with the existing baseline.
It is a reporting eligibility cutoff, not an automatically advancing clock or
refresh schedule. Confirm the production cutoff/timezone policy before scheduling.

Qualtrics and Bookings are not reconciled against each other: combined totals
require confirmation that their eligible activity does not overlap. Scheduled
hours are not attendance, and participant encounters are not unique learners.
Academic terms are manually configured in `TermCalendar.pq`; `DimDate.pq` also
has a July 31, 2027 mapping boundary. Both need maintenance for future terms.
Older schema and data-quality documents describe historical designs and results.

<<<<<<< Updated upstream
=======
`DimDate[IsSlicerYear]` is true for years 2024 through the current year at query
refresh. To bound report visuals, filter this column to `True` under **Filters
on all pages**, and use `DimDate[Year]` in the Between slicer. This uses the
existing DimDate-to-FactActivity relationship; no separate year table or
relationship is required. The flag updates on refresh. Power Query's
`DateTime.LocalNow()` may use UTC in the Power BI Service, so its year can differ
from local time briefly around New Year.

Qualtrics input now requires the direct **Sim Set Up Info CSV export**, with field
IDs on the first row, descriptive question labels on the second, and ImportId
metadata on the third. Export choice labels rather than numeric choice codes.
Do not convert the older monthly spreadsheets to CSV or remove the export's header
rows manually. Required questions and the three-row layout are checked before
responses are read; unsupported files fail with an explanatory message.

Place the CSV directly in `Shared Documents/Simulation_Dashboard_Data/raw/Qualtrics/`.
Keep only non-overlapping exports in that active folder. The November 2 direct
export shares all 54 April response IDs with the older April file; do not append
both. Verify history coverage before moving superseded files to archive outside
the active folder. Repeated response IDs and possible cross-file content overlap
block refresh instead of silently choosing a version.

Unfinished responses are retained and are not excluded merely because the survey
is unfinished. Existing date, duration, participant-count and service eligibility
rules still apply; missing counts or hours are not filled with zero. FactActivity
now exposes `SurveyFinished`, `SurveyCompletionStatus`, `SurveyProgressPercent`,
`SurveyResponseType`, `IsUnfinishedSurvey` and `IsSurveyPreview`. Completion status
is `Finished`, `Unfinished`, `Unknown`, or `Not applicable` for non-Qualtrics rows.

To hide unfinished responses in a visual, filter `IsUnfinishedSurvey` to false;
clear that filter to include them. This retains Bookings/UbiSim and unknown
completion statuses. Use `SurveyCompletionStatus` separately when unknown values
also need review. Filtering `SurveyFinished` to true instead would remove the
non-Qualtrics rows because their survey completion is not applicable. Existing DAX
measures respect these filters. SourceCoverage adds unfinished, unknown-completion
and preview counts; it is a refresh-time summary and does not respond to slicers.

Preview responses are flagged but receive no new automatic exclusion rule in this
change. Confirm that policy before treating previews as delivered activity.
The direct sample has 571 response rows: 563 finished, 8 unfinished, and 7 preview
responses (previews are among the finished responses). These are source-profile
counts, not validated new Power BI headline totals. There are invalid or implausible
entered dates, including year 2926; current parsing does not correct these, and
DimDate can expand to cover them. Review date quality before using the new calendar.

After updating query code, rebuild and replace the installed `IntegratedModel`
query, refresh the eleven table queries, and verify the new fields appear in the
semantic model. The fixed October 28 cutoff still applies; no new cutoff or
timezone policy is introduced here. The old 118-row Qualtrics baseline no longer
describes this direct export.

For synthetic reader checks, create a temporary function query named
`ReadQualtricsExport` from `powerquery/model/ReadQualtricsExport.pq`, then create a
temporary query from `tests/qualtrics_direct_export_tests.pq`. Keep both out of model
load and require all twelve `Passed` values to be true. These test the reader, not
the full SharePoint/model/DAX workflow. Run them in Power Query; Python bundle
generation and M syntax checks do not execute these tests.


### Calendar configuration and key regression checks

The default rules match the university's published Fall 2025–2028 and
Spring/Summer 2026–2029 dates:
[official academic calendar overview](https://admin.mnsu.edu/academic-affairs/university-calendars/academic-calendars/academic-calendars-overview/).
Fall begins on the Monday on/before August 27 and ends 109 days later. Spring
begins on the Monday on/before January 14 and ends 116 days later. Summer starts
17 days after spring ends (Tuesday if that Monday is Memorial Day) and ends
84 days after spring ends. These are inferred rules, not a promise that future
or historical university calendars follow them. Historical assignments may differ
from the former hardcoded table. Check official dates before relying on them.
`DimDate[CalendarBasis]` identifies calculated assignments versus explicit overrides.

To change the calendar **in Power BI**, open Power Query's Advanced Editor for
`IntegratedModel` and edit the `pCalendarSettings` record near the top. You can
change anchors/offsets or replace `Overrides = {}` with, for example:

```powerquery
// Synthetic example, not a confirmed university semester.
Overrides = {
    [Year = 2030, Semester = "Fall",
     StartDate = #date(2030, 8, 26), EndDate = #date(2030, 12, 13)]
}
```

Overrides replace that semester's dates; they must remain within the named year.
Duplicate overrides and overlapping semesters raise errors. A Spring override
does not recalculate Summer: override Summer separately if needed. Changes apply
on refresh. This is an editable M configuration record, not a report slicer or
an automatically created Manage Parameters UI. For maintained source changes,
edit `powerquery/model/CalendarSettings.pq` and rebuild. Copy any Power BI-only
edits back there before regenerating, otherwise the next bundle replaces them.
The calendar uses `pRefreshDateTime` plus source dates, not the computer's clock;
implausible source years must still be corrected at the source.

`tests/activity_keys_and_calendar_tests.pq` contains 22 native M checks covering
case-distinct synthetic IDs, the 12 published semester ranges, overrides,
overlap rejection, inclusive boundaries, breaks, and future-year generation.
Its header explains the three standalone queries needed to run it in Power Query.
These checks are not executed by the Python builder or the M syntax parser.
Refresh the model, confirm ModelChecks is zero, and recreate/verify both
FactActivity-to-helper one-to-many relationships in Power BI before claiming
runtime validation of this key fix.
>>>>>>> Stashed changes
