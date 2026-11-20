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
dax/measures/                      one DAX measure per file
```

Developers run `python3 scripts/build_model_bundle.py` when changing the query
code. Install the generated `output/powerquery/IntegratedModel.pq` and its eleven
`references/` queries in Power Query. This script does not execute M, upload data,
configure relationships, publish a report or trigger refresh. Megan never needs
to run it. Normal data refreshes reuse the installed queries.

Name the container query `IntegratedModel` and disable its load. Enable load for
the eleven reference queries. The three files in `dax/measures/` contain the
measures for the planned visuals. In Power BI, select `FactActivity` >
**New measure**, then paste one file's contents. These are DAX measures, not
Power Query queries. The builder does not install measures or relationships.

Use `Contact Hours` for total contact hours in the current filter context (for
example, use `DimDate[YearMonth]` for a monthly trend),
`Eligible Activity Rows` by `DimService[Service]` or `DimProgram[ProgramCourse]`
for activity-type/program counts, and `Qualtrics Participant Encounters` for
the learner-count trend. The learner count is Qualtrics participants per
session summed across sessions, not unique people. Eligible Bookings are
included in contact hours and activity counts; UbiSim is excluded by the
eligibility logic. Use `DimDate[YearMonth]` on time axes and sort it by
`DimDate[YearMonthSort]`.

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
