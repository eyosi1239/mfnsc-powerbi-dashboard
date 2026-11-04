# MFNSC simulation-center model

Review-stage integration: **Bookings supplies VR encounters and scheduled hours;
UbiSim is validation evidence only; Qualtrics supplies anonymous group sessions.**
Power Query refresh, DAX execution and report rendering are still unverified.

Start with [the file-by-file review guide](docs/review-bookings-model.md).
It explains the staged files, deferred work, input preparation, relationships,
expected sample totals and the checks required before publishing.

```text
powerquery/model/                  maintained M queries (one implementation)
dax/measures.dax                    headline and validation measures
scripts/prepare_inputs.py           steward-run whitelisting/pseudonymization
scripts/verify_prepared_release.py  integrity check before upload/refresh
scripts/build_model_bundle.py       generates pasteable queries under output/
```

Run `python3 scripts/build_model_bundle.py`. Use the generated
`output/powerquery/IntegratedModel.pq` and its `references/` queries in Power Query.
Generated files are reproducible and intentionally ignored. The full PBIP/report
draft, new tests and development utilities are deferred from this review branch,
not deleted from the original working copy.

Never commit raw exports, prepared row-level inputs, keys, caches or data-bearing
report files. The existing `scripts/verify_bookings_output.py` is inherited from
main and checks a historical workbook under the old policy; it is not the new
model's acceptance test.
