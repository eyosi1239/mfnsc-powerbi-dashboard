# Combined data-quality review

Reviewed on 2026-11-04 against `main` at `7f8feae`, the local sample exports, and the saved query output in `Test_ouput_1.xlsx`. This document synthesizes Tyler's and Nils's independent reviews and records the cross-check results. It does not change Power Query or approve business rules.

## Contributions and evidence

- **TylerWay17:** [PR #8](https://github.com/eyosi1239/mfnsc-powerbi-dashboard/pull/8), commit `b032adb`, `docs/data-quality-review/tyler.md`. Cross-source completeness, raw totals, identity overlap, and differences between duration measures.
- **NilsQuist:** [PR #9](https://github.com/eyosi1239/mfnsc-powerbi-dashboard/pull/9), commit `60e18bf`, `docs/nils-data-quality-review.md`. Role-specific UbiSim counts, repeated attempts, duration outliers, scenario variants, and limitations of facilitator/cohort fields.
- **Integration cross-check:** independently recalculated aggregate counts from three Bookings TSVs, three Qualtrics CSVs, and `sessions-done (4).csv`; inspected the current source queries and saved workbook tables; ran the existing Bookings output verifier.

Nils's section titled **Bookings** describes **UbiSim**: its 4,074 records, 13 columns, roles, scenarios, and durations match the UbiSim export. Interpret those findings under UbiSim. His Qualtrics figures of 61 rows and 104 contact hours do not reconcile to the supplied three monthly exports; their source scope needs clarification.

Raw files and individual identities remain outside this document. PR #10 and the separate integrated-dashboard prototype are outside this review's implementation baseline.

## Verified totals and their meaning

| Source and scope | Records | People / participants | Hours | Interpretation |
|---|---:|---|---:|---|
| Bookings, all raw rows | 1,580 | 344 distinct nonblank normalized email addresses; 38 rows without email | 1,476.92 | Sum of scheduled duration across attendee rows; not confirmed attendance or an approved learner metric |
| Bookings, one row per Booking ID | 1,427 IDs | Not a learner count | 1,378.92 | Scheduled appointment hours, not occupied room hours |
| Bookings, current eligibility rules at the saved snapshot cutoff | 871 | Attendee records, not unique learners | 564.42 | Eligible scheduled attendee-hours; exclusions described below |
| Qualtrics, retained session rows | 118 | 1,070 reported participant encounters; unique learners unavailable | 1,978.50 | Sum of each session's scheduled hours multiplied by its participant count |
| UbiSim, all roles | 4,074 | 148 distinct accounts | 903.87 | Recorded duration including administrators and trainer |
| UbiSim, Role = Learner | 3,991 | 144 distinct learner email addresses | 882.81 | Recorded learner-hours across attempts |

Identity counts use trimmed, lowercase, nonblank emails. Email identity is a matching convention, not proof of a person's identity or enrollment status. The Bookings sample has no equivalent verified learner-role filter.

The Bookings eligibility result uses **2026-10-01T23:00:00** to reproduce the saved workbook. Future-appointment classification depends on refresh time; this is not a claim about today's eligible total.

## Qualtrics findings

**Confirmed from raw exports and the saved output:**

| Export label | Raw rows | Retained sessions | Participants | Scheduled session hours | Provisional contact hours |
|---|---:|---:|---:|---:|---:|
| Feb 25 | 21 | 19 | 164 | 38 | 328.0 |
| Mar 25 | 47 | 45 | 459 | 75 | 748.0 |
| April 25 | 54 | 54 | 447 | 101 | 902.5 |
| Total | 122 | 118 | 1,070 | 214 | 1,978.5 |

These are export labels, not necessarily the dates on which sessions occurred. The four excluded rows are hand-added subtotals, two each in February and March. Tyler's overall participant and hour totals are confirmed.

The retained output still has **3 null session dates**, **1 missing duration**, **2 missing participant counts**, **2 missing departments**, and **13 missing nursing course numbers**. Missing course values may be appropriate for non-nursing activity. The 1,978.5-hour total sums available row products; missing inputs are not evidence of zero activity.

Tyler's four blank raw date cells refer to the subtotal rows. They do not mean every retained date parses successfully. Do not remove all null-date rows: that would also discard genuine sessions with unreadable dates. His raw completeness percentages use a different denominator from the retained output above.

Nils's date entry lists two nulls alongside 0% and “Fully populated”; that is internally inconsistent. His 61-row scope and blanket completeness claims cannot be applied to this combined sample. His conclusion that Qualtrics cannot identify unique learners is confirmed. Activity reporting is limited, but department, course, room, and branch fields do exist; saying activity types cannot be determined at all is too broad.

**Already handled in the current query:** headers are matched by name, metadata is removed, and subtotal rows are excluded using missing session descriptors. Genuine rows with unreadable dates are retained. The older claims in `star-schema.md` that nine header mappings are broken, and in `data-source-field-mapping.md` that the query still loads subtotal rows, are stale for this baseline.

**Still unresolved:** missing dates and contact-hour inputs; appropriate reporting categories; whether the proposed rowwise contact-hours definition is approved. The mapping document records the client-confirmed product of monthly totals as a separate summary metric; do not substitute that calculation for rowwise contact hours.

## Bookings findings

Tyler's raw totals are confirmed: **1,580 rows**, **1,427 booking IDs**, **344 email addresses**, **944 raw service strings**, **38 missing emails**, and **1,355 missing locations (85.76%)**. Service, date/time, duration, and booking ID are populated in the sample. The 944 service strings are not 944 meaningful service categories: many contain customer names.

Shared booking IDs represent multiple attendee records and must not automatically be deduplicated. The current query creates an attendee ordinal and sets `ParticipantCount = 1` per row. Multiplying every row by the appointment's signed-up attendee count would risk counting participants repeatedly.

**Already handled in the current query:** service normalization and classification; removal of a trailing customer name when it matches the customer field; separation of facilitators and equipment; attendee identifiers; metric-eligibility flags. `CountsTowardMetrics` excludes future appointments, VR, administrative blocks, test bookings, unmapped services, and disaster simulation, and requires a valid date and nonnegative duration.

VR classification includes headset assignments as well as service labels: **708 rows** are flagged, including **17 headset-only rows**. With the saved cutoff, the current rules produce **871 eligible rows / 564.42 hours**. The older **884 / 570.92** figures in `star-schema.md` omit the effect of 13 otherwise eligible headset-assigned rows and should not be used as current query validation targets.

**Still unresolved:** whether the eligibility rules match the client's definitions, whether a scheduled booking represents attendance, and whether all headset-assigned activity should be excluded from Bookings metrics. Excluding VR bookings avoids a potential overlap with UbiSim; it does not establish a matched, deduplicated event history. Sparse locations and missing room availability prevent a defensible room-utilization percentage.

## UbiSim findings

Tyler's 148-account / 903.87-hour figures are correct for **all roles**, but labeling those accounts “learners” is incorrect. Nils's role split is confirmed: **3,991 learner rows**, **72 administrator rows**, and **11 trainer rows**; learner-only results are **144 emails / 882.81 hours**.

The following findings were independently reproduced:

- **38 raw scenario names** and **no exact duplicate rows**.
- Campus missing on **4,074 rows**, Cohort on **3,814**, and Facilitator on **3,298** when `-` is treated as missing. Cohort `1227` covers **67 distinct learners**; cohort reporting would cover only a subset.
- **3,220 rows** share scenario, timestamp, and duration with another row. Learner rows collapse to **2,388 such groups / 524.30 hours**. This is an exploratory grouping, not a verified session identifier or room-hours calculation.
- **344 repeated user/scenario/attempt keys**, with **617 rows beyond the first occurrence**. For **355 of 1,916 user/scenario pairs**, row count differs from maximum attempt number. Attempt number alone is unsuitable as a unique key; these observations do not prove all repeats are erroneous.
- **105 rows under one minute**, including **101 learner rows**; **383 under five minutes**, including **356 learner rows**. Four records exceed one hour, and seven learner records exceed 45 minutes.
- **2,648 quiz values are `0%`**. Their meaning is unconfirmed; do not automatically replace them with missing values.
- Facilitator equals the user on **435 rows**. This is insufficient evidence for identifying instructional staff or calculating staff workload.

**Already handled in the current query:** duration conversion, `IsLearner`, and conversion of the facilitator placeholder to null. The query retains all roles and attempts; downstream learner metrics must apply `IsLearner = true`. Email text is trimmed but not lowercased by this source query, so any integration key needs an explicit normalization rule.

**Still unresolved:** scenario alias equivalence, short-session interpretation, and the meaning of quiz zeros. Nils's proposed scenario merges, abandoned-launch explanation, and academic-calendar explanation are hypotheses requiring confirmation. Do not delete short/repeated attempts or merge similarly named scenarios solely on those hypotheses. Detailed monthly-count, name/email-mapping, and minute-level duplicate claims were not independently audited in this synthesis and are not adopted as validated rules.

## Cross-source conclusions and client decisions

Tyler's **133 overlapping email addresses** is confirmed across all Bookings and UbiSim accounts. Restricting UbiSim to learners gives **132**, before Bookings metric-eligibility exclusions. Neither figure is an eligible combined learner count. Qualtrics has no learner-level identifiers, so its participant encounters cannot be added to a distinct-email count and labeled unique learners.

The reviews agree on the central limitation: Bookings and Qualtrics supply scheduled duration, while UbiSim supplies recorded attempt duration. A combined total needs an explicit definition and source breakdown; it should not imply all three sources measure confirmed attendance in the same way.

Resolve these decisions before treating the prototype as an official reporting product:

1. Does “usage” mean participant encounters, distinct learners, appointments, contact hours, or occupied room time?
2. Is rowwise duration × participants the approved contact-hours formula, and how should missing inputs be disclosed?
3. Which Bookings exclusions are appropriate, and what establishes attendance or cancellation?
4. Should all UbiSim learner attempts count, including brief/restarted attempts? Which scenario aliases are truly equivalent?
5. Which program, course, service, and room breakdowns are required? Room utilization also needs reliable room assignments, occupancy intervals, and available capacity/time.

## Validation and follow-up

The independent CSV/TSV calculations reproduced the aggregate findings marked confirmed above. The saved workbook supplied typed Qualtrics output and Bookings eligibility results. The existing Bookings verifier passed all **1,580 rows and 34 columns**, plus both mapping tables and both facilitator/resource dimensions:

```sh
python3 scripts/verify_bookings_output.py \
  --workbook 'Sample source/Test_ouput_1.xlsx' \
  --refresh 2026-10-01T23:00:00
```

This was source-code inspection, independent aggregate calculation, and comparison with saved output, not a fresh execution of Power Query in Power BI. No model relationships or DAX measures were validated by this review.

Follow up separately on stale schema/mapping documentation, missing-value diagnostics, and approved identity/category mappings. No query changes are needed merely to reproduce these verified findings. Keep the reviewers' original documents intact as historical contributions; use this synthesis for the corrected scope and interpretation.
