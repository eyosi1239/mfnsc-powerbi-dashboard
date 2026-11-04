# MFNSC simulation-center model

**Bookings supplies VR encounters and scheduled hours. UbiSim is validation
only; Qualtrics supplies group sessions without individual learner identities.**

The model reads raw exports directly from three SharePoint folders. Megan uploads
new exports or replaces superseded ones, then refreshes Power BI. No Python,
pseudonymization key, prepared files or manifest is required for that workflow.

Start with [the model and refresh guide](docs/review-bookings-model.md) for the
initial test files, folder settings, overlap errors, relationships and measures.
Power Query refresh, DAX execution and report rendering still need runtime testing.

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

Source folders are configured in the builder. The initial test cutoff remains
**2026-10-28 00:00**, source-local, for comparison with the existing baseline.
It is a reporting eligibility cutoff, not an automatically advancing clock or
refresh schedule. Confirm the production cutoff/timezone policy before scheduling.

Names, normalized emails and original source identifiers are no longer
pseudonymized. Raw data stays in SharePoint; data files and generated artifacts
stay out of Git. The separate full model/report draft and recovery backups remain
under ignored `output/` and are not part of this review branch.
