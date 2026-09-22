# Data Source Field Mapping, Data Dictionary & Data Quality Findings

**Scope:** Qualtrics "Sim Setup Info" survey, Microsoft Bookings exports, and UbiSim session exports — profiled in full (every row, not a sample) as the input to the SD-16 star schema and the Power BI dashboard.

**Target metrics:** number of learners served, total learner contact hours, broken down by term / program / activity type.

**Related:** SD-15 (data source inventory), SD-16 (target schema), SD-17 (Qualtrics Power Query transform)

**Profiled on:** 2026-09-21

> **Note on identifiers.** This repo is shared, so student names and emails from the source files have been replaced with placeholders such as `<student name>` throughout. Staff and equipment identifiers are retained because they are operational, not personal-education, records. The raw files under `Sample source/` are **not** committed and were not modified.

---

## 0. Summary — what the profiling changes

Five findings drive the schema design and should be read before the detail:

1. **The three sources do not overlap in time.** Qualtrics covers **Feb–Apr 2025**; Bookings covers **Jan–Nov 2026**; UbiSim covers **Mar 2024–Sep 2026**. Qualtrics and Bookings share **zero** days. As delivered, these cannot be joined or cross-validated on date.
2. **All three sources have a different grain.** Bookings is one row *per attendee per booking*; UbiSim is one row *per attempt per learner*; Qualtrics is one row *per session* with a participant count. Conforming these is the central modelling decision for SD-16.
3. **Qualtrics Feb/Mar sheets contain manually-added subtotal rows** that are not survey responses. They are currently indistinguishable from data by row position, and SD-17's transform would load them as facts.
4. **VR activity appears in both Bookings and UbiSim** (691 Bookings rows vs. 4,074 UbiSim rows; 133 of 148 UbiSim learners also appear in Bookings). Whether a given session is recorded in both has not been established row-by-row — but the overlap is large enough that summing hours across the two sources risks double-counting VR, and a system of record must be chosen (§4.3, Q11).
5. **Campus is 100% blank in UbiSim and absent entirely from Bookings.** No source currently supports campus-level reporting.

---

## 1. Qualtrics — "Sim Setup Info" survey

**File:** `Qualtrics RAW Data.xlsx` (currently in a local Downloads folder, **not** in `Sample source/` — see Open Question Q1).
**Structure:** one worksheet per month — `Feb 25`, `Mar 25`, `April 25`, `May 25`, `June 25`. `May 25` and `June 25` are entirely empty.

### 1.1 Row counts — corrected

| Sheet | Rows below header | Actual survey responses | Non-response rows |
| --- | --- | --- | --- |
| Feb 25 | 21 | **19** | 2 subtotal rows |
| Mar 25 | 47 | **45** | 2 subtotal rows |
| April 25 | 54 | **54** | 0 |
| May 25 / June 25 | 0 | 0 | — |
| **Total** | **122** | **118** | **4** |

> **Correction to SD-15.** SD-15 §1 records 21 / 47 / 54 responses. Those figures count the subtotal rows described in §1.3. The true response counts are **19 / 45 / 54 = 118**.

### 1.2 Column offset between months — confirmed

`Feb 25` and `Mar 25` have 40 columns. `April 25` has 57: it retains the 17 standard Qualtrics export metadata columns (`Start Date` … `User Language`) that the other two do not.

Verified: **after removing those 17 columns, all three sheets' headers are byte-identical** (40 canonical survey columns, same order). SD-15's finding holds, and SD-17's strip-by-header-name approach is the correct one — column position is not stable.

### 1.3 Subtotal rows — systemic in Feb/Mar, absent in April

Each of `Feb 25` and `Mar 25` ends with **two** rows that have no simulation date and no department, course, room or manikin — every descriptive field is null. They are hand-entered aggregates:

| Sheet | Σ participants over dated rows | Σ hours over dated rows | Trailing row 1 | Trailing row 2 |
| --- | --- | --- | --- | --- |
| Feb 25 | 164 | 38 | participants `164`, hours `38` | hours `6232` |
| Mar 25 | 459 | 75 | participants `459`, hours `75` | hours `34425` |

The first trailing row reproduces the column totals exactly. The second is the **product** of those totals:

- `164 × 38 = 6232` ✅
- `459 × 75 = 34425` ✅

**This is significant beyond data cleaning.** It tells us the client already computes contact hours as *session length × number of participants* — which answers SD-15's open question about the intended definition. But the calculation is performed on the **aggregates** (Σparticipants × Σhours) rather than per session (Σ of participantsᵢ × hoursᵢ), which is arithmetically wrong and inflates the result by **one to two orders of magnitude**.

The mechanism: `Σp × Σh` sums every participant count against every *other* session's hours, so it scales with `n²` while the correct `Σ(pᵢ×hᵢ)` scales with `n`. The exact ratio is `n / (1 + cov(p,h) / (p̄·h̄))` — it approaches the session count `n` only when participants and hours are uncorrelated, and is **not** equal to it in general. Measured per sheet below: Feb lands exactly on `n`, but Mar (46.0 vs. n=45) and April (50.0 vs. n=54) do not.

| Measure over the 116 usable real rows | Value |
| --- | --- |
| Σ participants | 1,070 |
| Σ session hours (these 116 rows) | 212.0 |
| Σ session hours (all 118 real rows) | **214.0** |
| **Σ (participants × hours) — correct per-session method** | **1,978.5** |

Per sheet:

| Sheet | Sessions (n) | Correct Σ(pᵢ×hᵢ) | Sheet's Σp × Σh | Measured inflation |
| --- | --- | --- | --- | --- |
| Feb 25 | 19 | 328.0 | 6,232 | **19.00×** *(= n, coincidentally)* |
| Mar 25 | 45 | 748.0 | 34,425 | **46.02×** *(n = 45)* |
| April 25 | 54 | 902.5 | *(not computed on the sheet)* | 50.02× if applied *(n = 54)* |
| **Total** | **118** | **1,978.5** | — | — |

This should be raised with Megan directly (Q4): the dashboard should reproduce her *intent* but not her *formula*.

> **Read the two hours figures carefully.** 116 of the 118 real rows have both fields populated; the other two are covered by Q-10 below. **214.0** is the total *delivered session hours* for the period; **212.0** is the subset used for the contact-hours calculation. A dashboard period total should use 214.0. The two sessions with a missing participant count are **excluded** from the 1,978.5, not counted as zero — their true contact hours are unknown, not nil. **1,978.5 is therefore a floor, not an exact total.**

**Pattern:** systemic for the two manually-maintained sheets, absent from the clean April export. Detection must be by predicate (no simulation date), **not** by row position.

### 1.4 Field mapping

Grain: **one row per simulation session.** Learner counts come from `Number of Participants`, not from row counts.

| Source column | Proposed standardized field | Type | Notes |
| --- | --- | --- | --- |
| `Enter the date of the simulation:` | `SessionDate` | date | **Stored as text**, mixed formats — see §1.5 |
| `Simulation Branch` | `SimulationBranch` | text | 118 `Academic`, 4 blank (the subtotal rows) — no variance; low analytic value today |
| `Operator/Sim Tech: - Selected Choice` | `OperatorSimTech` | text (multi-value) | Comma-delimited, up to 3 names. Split to a bridge table |
| `Operator/Sim Tech: - Other - Text` | — | — | **100% blank — drop** |
| `Start time of pre-brief/session.` | `SessionStartTime` | time | Free text, highly inconsistent — see §1.5 |
| `Scheduled total length … (hours): - Hours` | `ScheduledHours` | decimal | Contact-hours driver. Real values 0.5/1/2/4 |
| `Recording Name/Patient Name (…)` | `RecordingPatientName` | text | Identifies the scenario + section, e.g. `<patient name> - Section 6` |
| `Simulation Room Number:` | `SimulationRoomNumber` | text | e.g. `Med-Surg 1` |
| `Debrief loction - Selected Choice` | `DebriefLocation` | text | (source header misspells "location") |
| `Debrief loction - Other - Text` | — | — | 99% blank — drop unless Megan needs it |
| `Other locations used - Selected Choice` | `OtherLocationsUsed` | text | |
| `Other locations used - Other - Text` | — | — | **100% blank — drop** |
| `Manikin Used` | `ManikinUsed` | text | 15 distinct + `None`; candidate activity-type input (§1.6) |
| `Number of Participants:` | `NumberOfParticipants` | integer | Learner-count driver |
| `Was there a simulated participant/standardized patient…` | `SimulatedParticipantUsed` | text (Yes/No) | Candidate activity-type input |
| `Name (s) of simulated participant:` | `SimulatedParticipantNames` | text | 93% blank |
| `Number of simulated participants used: - Selected Choice` | `SimulatedParticipantCount` | integer | 92% blank |
| `Number of simulated participants used: - Other - Text` | — | — | 97% blank — drop |
| `Department - Selected Choice` | `Department` | text | **Primary program dimension.** 3 values (§1.6) |
| `Department - Other - Text` | — | — | **100% blank — drop** |
| `Nursing Course Number - Selected Choice` | `CourseNumber` | text | **Primary course dimension.** 9 values, 14% blank |
| `Nursing Course Number - OTHER - Text` | — | — | **100% blank — drop** |
| `Athletic Training Cases - Selected Choice` | `AthleticTrainingCase` | text | 93% blank (only populated for the 8 AT sessions) |
| `Athletic Training Cases - Other - Text` | — | — | **100% blank — drop** |
| `Speech Cases - Selected Choice` / `- Other - Text` | — | — | **100% blank — drop** |
| `Learner Types: - Selected Choice` / `- Other - Text` | — | — | **100% blank — drop.** See §1.7 |
| `Workforce Partner - Selected Choice` / `- Other - Text` | — | — | **100% blank — drop** |
| `Mayo Clinic Health System Projects` | — | — | **100% blank — drop** |
| `South Central - Selected Choice` / `- Other - Text` | — | — | **100% blank — drop** |
| `Funding Source: - Selected Choice` + 6 `- Text` sub-fields | — | — | **All 7 columns 100% blank — drop.** See Q5 |
| *(derived)* | `SourceMonthSheet` | text | Audit column — which sheet the row came from |
| *(derived)* | `IsSubtotalRow` | boolean | Filter flag, `true` where `SessionDate` is null (§1.3) |

**14 of the 40 canonical columns are 100% blank** and carry no information in this extract.

### 1.5 Data quality findings — Qualtrics

| # | Finding | Rows | Pattern |
| --- | --- | --- | --- |
| Q-1 | **Subtotal rows mixed into the data** (§1.3) | 4 | **Systemic** (Feb/Mar) |
| Q-2 | **`SessionDate` is text with mixed formats** — 92 `MM/DD/YYYY`, 16 loose `M/D/YYYY`, 7 two-digit-year `MM/DD/YY` | 115 | **Systemic** |
| Q-3 | **`SessionDate` contains a typo'd separator**: `04/17:2025` (colon instead of `/`) | 1 | One-off |
| Q-4 | **`SessionDate` holds a patient/section name** instead of a date: `<patient name> - 01`, `<patient name> (II) - Section 6`. Verified **not** a column shift — every other field on those rows is correct, and the value duplicates that row's `Recording Name/Patient Name` cell. Data-entry error | 2 | One-off |
| Q-5 | **`Start time` is unconstrained free text** — `12:30`, `12:30 pm`, `12:30 p.m.`, `10 am`, `10:00 a.m.` all appear. No reliable 12/24-hour parse | ~118 | **Systemic** |
| Q-6 | **`Manikin Used` has spelling/case variants of one another**: `SimMan 16- Light` (missing space), `SImMan 15 - Light` (capital I), `Super Tory` vs `Super Tory,Victoria 1/2` | ~6 | **Systemic** — needs a lookup |
| Q-7 | **`Operator/Sim Tech` is comma-delimited multi-value** (up to 3 operators). Names are `First Last`, so comma-splitting is safe here | 32 | **Systemic** by design |
| Q-8 | `Simulation Branch` is `Academic` on every real row — no variance | 118 | **Systemic** |
| Q-10 | **`Number of Participants` blank on 2 genuine dated sessions** (`Mar 25` r15 — which also has blank hours — and `April 25` r37, a 2-hour session). These contribute 0 contact hours, so the 1,978.5 total is a floor | 2 | One-off |
| Q-9 | `CourseNumber` blank on 17 rows — includes the 8 Athletic Training and 2 Dietetics sessions, which legitimately have no nursing course | 17 | Expected |

### 1.6 Distinct values for the key dimensions

`Department` (3 values + blank): `Nursing - Undergraduate (PLP)` 106 · `Athletic Training` 8 · `Dietetics` 2 · blank 6

`CourseNumber` (9 values): `NURS 365` 35 · `NURS 364` 20 · `NURS 336` 14 · `NURS 466` 8 · `NURS 317` 7 · `NURS 435` 7 · `NURS 436` 6 · `NURS 433` 5 · `NURS 464` 3 · blank 17

`ScheduledHours`: `2` 92 · `1` 14 · `0.5` 8 · `4` 3 (plus the 4 subtotal-row values)

`NumberOfParticipants`: range 2–17 on real rows (modal value 8). The apparent outliers `164` and `459` are the subtotal rows, **not** genuine sessions.

### 1.7 `Learner Types` is unusable — affects SD-15 and SD-17

`Learner Types: - Selected Choice` is **blank on all 122 rows**. SD-15 §1.2 lists it as an available field, and `powerquery/qualtrics_sim_setup_ingest.pq` maps it into `SchemaRenameMap` and `FinalColumnOrder`. As it stands that produces an always-null column in the fact table. Either the question was added to the survey but never answered, or it is not being exported — Q6.

---

## 2. Microsoft Bookings

**Files:** `BookingsReportingData (6).tsv`, `(7).tsv`, `(8).tsv` — tab-separated, 21 columns, **schema byte-identical across all three**.

### 2.1 Row counts, date coverage and overlap

| File | Rows | First booking | Last booking |
| --- | --- | --- | --- |
| `(6)` | 1,325 | 2026-01-12 | 2026-04-30 |
| `(7)` | 73 | 2026-05-01 | 2026-08-28 |
| `(8)` | 182 | 2026-09-01 | 2026-11-20 |
| **Total** | **1,580** | **2026-01-12** | **2026-11-20** |

**Overlap check (task item 4): there is no overlap. Coverage looks continuous, but continuity cannot be proven from the data.**

- Date windows are contiguous and mutually exclusive: Jan 12–Apr 30, May 1–Aug 28, Sep 1–Nov 20.
- `Booking Id` intersection between every pair of files is **0**.
- 1,580 rows carry 1,427 distinct `Booking Id`s — all duplication is *within* a file and is explained by grain (§2.2), not by re-export.

The three files can therefore be appended with **no dedupe step** — the overlap half of this is proven.

The *gap* half is not, and should not be over-claimed: an export's window boundaries aren't recoverable from its contents, so a file that had been truncated early would look exactly like this. What can be said is that there is **no observable gap**: Apr 30 (Thu) → May 1 (Fri) is consecutive, and Aug 28 (Fri) → Sep 1 (Tue) leaves only Mon **Aug 31** unrepresented — plausible for the week before term, but not demonstrably a complete window. Combined with the drop to just 73 rows across the whole summer, the export windows should be confirmed rather than assumed (Q7).

**Two caveats:**
- **11 rows are dated after today (2026-09-21)**, running to 2026-11-20 — these are *future scheduled* bookings carrying 11.0 attendee-hours. "Learners served" and "contact hours delivered" must exclude them, or the dashboard reports activity that has not happened.
- These are 2026 dates only, with **no overlap whatsoever** with the Qualtrics 2025 window.

### 2.2 Grain — one row per attendee, per booking

This is the single most important structural fact about this source.

- `Event Type = Single` → 1,360 rows, 1,360 distinct `Booking Id` (1:1).
- `Event Type = Group` → 220 rows across only **67** distinct `Booking Id`s.
- For all **67/67** group bookings, `Signed Up Attendees Count` **exactly equals the number of rows** for that booking.

So each row is one attendee's place in a booking, and `Signed Up Attendees Count` is a booking-level attribute repeated down the rows.

> **Consequence for Power BI: never `SUM(Signed Up Attendees Count)`.** Doing so squares the group sizes (a 9-person booking would contribute 81). The attendee count is the **row count**; `Signed Up Attendees Count` is only valid as a booking-level `MAX`/`MIN` after grouping by `Booking Id`.

There are **no exact duplicate rows** in any file.

### 2.3 Field mapping

| Source column | Proposed standardized field | Type | Notes |
| --- | --- | --- | --- |
| `Date Time` | `BookingStartDateTime` | datetime | `M/D/YYYY h:mm AM/PM`; parses 1,580/1,580 cleanly |
| `Customer Name` | `LearnerName` | text | Unreliable as a key — see B-4 |
| `Customer Email` | `LearnerEmail` | text | Best available learner key, but see B-5 |
| `Customer Phone` | — | — | **Do not map.** Contains custom-field answers, not phone numbers — see B-6 |
| `Customer Address` | — | — | 88–100% blank — drop |
| `Staff` | — | — | **100% blank in all three files — drop.** See §2.4 |
| `Staff Name` | `FacilitatorNames` + `EquipmentResourceNames` | text (multi-value) | **Split into two dimensions** — see §2.4 |
| `Staff Email` | `FacilitatorEmails` | text (multi-value) | 14.3% blank in `(6)`, 0% in `(7)`/`(8)` |
| `Service` | `ActivityName`, `ActivitySubType`, *(discard trailing name)* | text | **Parses reliably** — see §2.5 |
| `Location` | `LocationCode` | text | 93.8% blank in `(6)`. Values: `VR` 142, `MS3` 69, `Teams` 13, `MS1` 1 |
| `Duration (mins.)` | `DurationMinutes` | integer | 1,580/1,580 integer-clean. Contact-hours driver |
| `Pricing Type` | `PricingType` | text | Effectively constant (`Not set`) |
| `Price` | — | — | `0` on every row — drop |
| `Currency` | — | — | **100% blank — drop** |
| `Cc Attendees` | — | — | 97.5–100% blank — drop |
| `Signed Up Attendees Count` | `BookingAttendeeCount` | integer | **Booking-level, repeated. Do not SUM** (§2.2) |
| `Text Notifications Enabled` | — | — | Operational flag, no analytic value — drop |
| ` Custom Fields` (note **leading space** in header) | `ScenarioChoice`, `PartnerName`, `SupportNeeds` | text | JSON — **parses 100% cleanly**, see §2.6 |
| `Event Type` | `BookingEventType` | text | `Single` / `Group` — required to interpret grain |
| `Booking Id` | `BookingId` | text | **Not unique** — unique only with the attendee (§2.2) |
| `Tracking Data` | — | — | 99.2–100% blank — drop |
| *(derived)* | `IsAdministrativeBlock` | boolean | Excludes closures/time-off — see B-1 |
| *(derived)* | `IsFutureBooking` | boolean | `BookingStartDateTime > today` (§2.1) |

> The `Custom Fields` header has a **leading space** (` Custom Fields`). Power Query will preserve it — reference it exactly or trim headers on import.

### 2.4 `Staff` vs `Staff Name` — two dimensions in one column

**Premise correction:** the task brief describes `Staff`/`Staff Name` as mixing facilitators and equipment. In fact **`Staff` is 100% blank in all three files** and should be dropped; the mixing is entirely inside **`Staff Name`**, which has 26 distinct values.

`Staff Name` interleaves two genuinely different dimensions:

- **VR equipment resources** — `VALT#1`, `VALT#2`, `VALT#3`, `Valt#4`, `VRHEADSET#1`…`#6`. These are bookable hardware, not people.
- **Human facilitators** — 8 individuals, formatted `Last, First M`.

They should become **two separate dimensions** (`DimFacilitator`, `DimEquipmentResource`), each with a bridge table, since a booking can have several of both.

**Parsing challenge — this is harder than it looks.** The field is comma-delimited, *but human names themselves contain a comma*. A naive `Text.Split(",")` on:

```
Dohm, Megan M, Bracken, Stephanie, Glogowski, Katherine L, Jain, Srajan, …, VRHEADSET#1, …, , ,
```

yields `Dohm` / `Megan M` / `Bracken` / `Stephanie` — shredding every person into two fake facilitators. The workable rule:

1. Split on `,` and trim.
2. Classify each token against `^(VALT|VRHEADSET)#\d+$` **case-insensitively** → equipment.
3. Re-pair the *remaining* tokens two at a time (`Last` + `First M`) → facilitators.
4. Discard empty tokens — 4 rows have trailing `, ,` padding, and one row's entire value is `,`.

| # | Finding | Rows | Pattern |
| --- | --- | --- | --- |
| B-7 | Human names contain commas inside a comma-delimited list | 5 multi-value rows | **Systemic** |
| B-8 | Case inconsistency: `VALT#1/2/3` uppercase but `Valt#4` is **always** lowercase (23/23). Match case-insensitively or `Valt#4` becomes a fourth, phantom resource | 27 | **Systemic** |
| B-9 | Trailing empty tokens (`, ,`); one row is just `,` | 5 | Minor/systemic |
| B-10 | `Staff Name` blank on 189 rows (14.3%) — all in file `(6)`; 0% in `(7)`/`(8)` | 189 | **Systemic to `(6)`** |

Note that one facilitator also appears as a *customer* in other rows — staff book sessions themselves. Do not assume the facilitator and learner populations are disjoint.

### 2.5 `Service` parsing — reliable (task item 2)

`Service` embeds activity, sub-activity and student name in one string. **It parses well.**

Separator counts: 0 → 224 rows · 1 → 828 rows · 2 → 528 rows.

The structure is `Activity [ - SubActivity] - StudentName`. Validating the trailing segment against `Customer Name` on the 1,353 rows that have a separator and a non-blank customer:

- **1,351 match (99.85%)**
- **2 do not** — both are `Athletic Training - Virtual Visit Simulation`, where the trailing segment is a sub-activity, not a name.

**Verdict: the trailing-name strip is safe**, provided the rule is "strip the trailing segment *only where it matches `Customer Name`*" rather than "always strip the last segment". That single guard handles the Athletic Training exception correctly.

The leading segment yields a clean, small activity taxonomy — **16 distinct values**:

`VR: 1st Semester Scenarios` 393 · `NURS 313` 305 · `VR: 2nd Semester Scenarios` 279 · `IV MED ADMIN` 73 · `NURS 317 Final Performance Evaluation` 71 · `NURS 357 Final Performance Evaluation` 67 · `NURS 357` 66 · `357 PP/Foley Competency Eval` 34 · `VR: 3rd Semester Scenarios` 18 · `NURS 317 Final Retest` 18 · `Athletic Training` 13 · `Reverse Simulation Recordings` 7 · `NURS313` 5 · `NURS 357 Foley/PP Retest` 5 · `MLK` 1 · `TEST        VR: 1st Semester Scenarios` 1

Sub-activities (the middle segment) are equally clean: `Diabetes Competency` 80, `Respiratory Competency` 75, `2nd SEMESTER TEST OUTS` 73, `Med Admin Competency Check` 70, `Assessment Competency Checks` 68, `Enteral Testout` 66, `Clinical Replacement` 17, `Med Admin ONLY` 16, and so on.

The 224 rows with **no** separator are not failures — they are activities with no per-student booking: `Sim Center Scavenger Hunt` 138, `Open Lab w/Grace` 55, `IV ARM PRACTICE SESSION (SIGN UP WITH PARTNER)` 27, plus the 4 administrative blocks.

| # | Finding | Rows | Pattern |
| --- | --- | --- | --- |
| B-1 | **Administrative blocks booked as bookings**: `MLK - Center Closed` (1,440 min), `Spring Btreak` (7,200 min = 5 days, also a typo), `Time off` ×2 (1,440 min each). All have blank `Customer Name`. **Must be excluded** from learner counts and contact hours — these 4 rows alone would add **192.0 spurious hours** (216.0 if `DISASTER SIM` is also a block, B-11) | 4 | **Systemic** |
| B-2 | `NURS 313` (305) vs `NURS313` (5) — inconsistent spacing splits one course into two | 5 | **Systemic** |
| B-3 | `TEST        VR: 1st Semester Scenarios` — a test booking with padded whitespace | 1 | One-off |
| B-11 | `DISASTER SIM` at 1,440 min with blank customer — likely an all-day event block rather than a bookable session; confirm with Megan | 1 | One-off |

`Duration (mins.)` is otherwise tightly clustered — `60` (776), `30` (590), `45` (146), `120` (35), `20` (15), `25` (13) — so the 1,440/7,200 values are a reliable secondary signal for administrative blocks.

### 2.6 `Custom Fields` — JSON, and it carries the scenario

` Custom Fields` is populated on 56–64% of rows and is **valid JSON on every populated row (0 parse failures)**. Keys:

| Key | Rows |
| --- | --- |
| `What is your partner's name?` | 690 |
| `Please indicate which scenario you will be completing.` | 394 |
| `Please choose which scenario you will be completing.` | 279 |
| `Name of your partner:` | 34 |
| `Do you need assistance?` | 7 |
| `What supplies (if any) do you need ready and available?` | 6 |
| `What supplies (if any) do you need ready and available? (empty bed, manikin, crutches, meds, ect.)` | 1 |

**This is more valuable than it first appears:** 673 rows carry a learner-selected **scenario**, which is the most promising join key to UbiSim's `Scenario` field (§4.3).

| # | Finding | Rows | Pattern |
| --- | --- | --- | --- |
| B-12 | The **same question exists under two different keys** — `Please indicate which…` vs `Please choose which…`, and `What is your partner's name?` vs `Name of your partner:`. The form was edited mid-year; both variants must be coalesced or 279 scenario answers are lost | 673 / 724 | **Systemic** |
| B-13 | The supplies question exists in a long and short form (differing only by an examples list, including a `ect.` typo) | 7 | Minor |

### 2.7 Learner identity — the weak point

| # | Finding | Detail | Pattern |
| --- | --- | --- | --- |
| B-4 | **`Customer Name` format is inconsistent** — 1,573 non-blank values, **412 distinct**, but only 344 distinct emails. 583 are `Last, First M`; the rest are `First Last`; 64 are entirely lowercase; 8 are an **email address** typed into the name field; 2 contain two people (`<name> and <name>`). Name cannot be a learner key | 1,573 | **Systemic** |
| B-5 | **Email domains contain typos.** Alongside legitimate domains (`mnsu.edu` 207, `gmail.com` 57, `go.minnstate.edu` 52) there are clear misspellings: `go.minnstate.exu`, `gominnstate.edu`, `mnsu.com`, `msnu.edu`, `mnus.edu`, `go.mnstate.edu`, `go.minnesota.edu`. Each splits one learner into two | ~8 | **Systemic** |
| B-6 | **`Customer Phone` is polluted.** On group bookings it mirrors the custom-field answer rather than holding a phone number — e.g. three rows for one learner carry `5`, `4`, `2`, matching that row's `"Name of your partner:"` value. Blank on 6–33%. Unusable | ~1,200 | **Systemic** |

Personal (`gmail.com`, `icloud.com`, `yahoo.com`, `hotmail.com` — 65 rows) and other-institution addresses (`go.minnstate.edu`, `my.smsu.edu`, `my.rctc.edu`, `mayo.edu`, `go.stcloudstate.edu`, …) also mean **email domain is not a reliable proxy for institution or campus**.

---

## 3. UbiSim

**File:** `sessions-done (4).csv` — 4,074 data rows, 13 columns, comma-separated with quoted headers.

### 3.1 Date coverage

**2024-03-11 to 2026-09-11**, parsing cleanly (`YYYY-MM-DD HH:MM:SS`) on 4,074/4,074 rows. This is by far the widest window of the three sources — it spans **two and a half years**, against Bookings' 2026 and Qualtrics' spring 2025.

### 3.2 Field mapping

Grain: **one row per attempt, per learner, per scenario** (`Attempt` runs 1–10).

| Source column | Proposed standardized field | Type | Notes |
| --- | --- | --- | --- |
| `User` | `LearnerName` | text | 148 distinct, consistent `First Last` — cleaner than Bookings |
| `Role` | `ParticipantRole` | text | **Filter field** — see §3.3 |
| `Email` | `LearnerEmail` | text | 148 distinct, **100% `mnsu.edu`**, no typo'd domains. The **cleanest learner key of any source** |
| `Scenario` | `ScenarioName` | text | 38 distinct — see U-4 |
| `Critical Actions` | `CriticalActionsCount` | integer | 0–23; no nulls |
| `Performance Gaps` | `PerformanceGapsCount` | integer | 0–23; modal value 0 (1,714 rows) |
| `Quiz Score` | `QuizScorePercent` | integer (%) | Stored as `NN%` text — strip `%`. **See U-3 before averaging** |
| `Campus` | — | — | **100% blank — drop.** See §3.4 |
| `Cohort` | `Cohort` | text | **93.6% blank.** See §3.4 |
| `Date` | `SessionDateTime` | datetime | Clean |
| `Duration` | `DurationMinutes` | decimal | `HH:MM:SS` text → convert. Contact-hours driver |
| `Attempt` | `AttemptNumber` | integer | 1–10. Required to interpret grain |
| `Facilitator` | `FacilitatorName` | text | **`-` is the null placeholder, not blank** — see U-2 |
| *(derived)* | `IsLearnerRow` | boolean | `Role = 'Learner'` (§3.3) |

### 3.3 Role filtering — confirmed (task item 3)

| `Role` | Rows |
| --- | --- |
| `Learner` | 3,991 |
| `Administrator` | 72 |
| `Trainer` | 11 |

**83 rows (2.0%) are not learners and must be excluded** from learner counts and contact hours.

Impact of applying the filter:

| Measure | All roles | **Learner only** |
| --- | --- | --- |
| Rows | 4,074 | 3,991 |
| Distinct people | 148 | **144** |
| Total hours | 903.9 | **882.8** |

So the filter removes 4 people and 21.1 hours.

### 3.4 Campus and Cohort — confirmed gap (task item 3)

**Confirmed exactly as suspected:**

- **`Campus` is blank on 100% of rows (4,074/4,074).** It has exactly one distinct value: the empty string.
- **`Cohort` is blank on 93.6% of rows (3,814/4,074).** The only populated value is `1227`, on 260 rows — an opaque numeric code with no accompanying lookup.

**Against the reporting requirement this is a hard blocker for UbiSim.** Requirements call for breakdowns by term / program / activity type:

- **Campus-level reporting from UbiSim is impossible.** The field is not sparse — it is entirely empty. Bookings has no campus field at all, and Qualtrics has none either, so **no source currently supports campus reporting.**
- **Cohort** could serve as a program/term proxy, but at 6.4% coverage and with an undocumented code it cannot carry a dimension today.
- `Scenario` names (`VR: 1st/2nd/3rd Semester Scenarios` in Bookings) imply a **semester** level that UbiSim itself does not record.

This needs to be raised with Megan before the star schema is fixed (Q8, Q9).

### 3.5 Data quality findings — UbiSim

| # | Finding | Rows | Pattern |
| --- | --- | --- | --- |
| U-1 | **`Campus` 100% blank; `Cohort` 93.6% blank** (§3.4) | 4,074 / 3,814 | **Systemic** |
| U-2 | **`Facilitator` uses `-` as a null placeholder** on **3,298 rows (81%)** — the column is never technically blank, so a naive `IS BLANK` test finds nothing and `-` becomes the largest "facilitator" in any visual. Must be mapped to null on import | 3,298 | **Systemic** |
| U-3 | **`Quiz Score` is `0%` on 2,648 rows (65%)**, with `100%` the next most common (511). A two-thirds genuine-zero rate is implausible; `0%` almost certainly means "no quiz in this scenario" rather than a scored zero. **Averaging as-is would understate performance badly.** Needs confirmation (Q10) | 2,648 | **Systemic** |
| U-4 | **Near-duplicate scenario names.** `Stacey Jones  - Post-op Pain Management` (183) and `Stacey Jones  - Postoperative Pain Management` (168) are almost certainly the same scenario renamed mid-period — they would appear as two rows in any scenario breakdown. Separately, 3 scenario names contain a **double space** after the patient name (`Stacey Jones  -` ×2, `Santiago Ramos  -`). These are UbiSim's own fictional scenario characters, not real people, so the literal strings are given here to make the finding actionable | 351 | **Systemic** |
| U-5 | **Very short sessions.** 44 rows under 30 seconds, 105 under 1 minute, 383 under 5 minutes (median session is 12.6 min). These look like aborted or mis-launched sessions, not training. Including them inflates the session count and understates average duration | 383 | **Systemic** |
| U-6 | **One implausibly long session** at 155 minutes (next longest 106 min) — probably a headset left running | 1 | One-off |
| U-7 | No blank values in any column other than `Campus`/`Cohort`; `Duration` parses 4,074/4,074 | — | Clean |

---

## 4. Cross-source integration

### 4.1 Date coverage — the headline risk

```
2024        2025                    2026
 │           │                       │
 │      Qualtrics ▓▓▓ (Feb–Apr 2025) │
 │                                   │
 │                    Bookings  ▓▓▓▓▓▓▓▓▓▓▓ (Jan–Nov 2026)
 │                                   │
 UbiSim ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓ (Mar 2024–Sep 2026)
```

| Pair | Overlap |
| --- | --- |
| Qualtrics ∩ Bookings | **none** |
| Qualtrics ∩ UbiSim | Feb–Apr 2025 only |
| Bookings ∩ UbiSim | Jan 2026 – Sep 2026 |

**Qualtrics and Bookings share no days at all.** A dashboard combining them would show manikin-based activity for spring 2025 and Bookings/VR activity for 2026, with no period where both contribute — so no period totals are comparable, and the two cannot be cross-validated against each other. This must be resolved before the star schema is built (Q1).

### 4.2 Three different grains

| Source | One row = | Learner count | Contact hours |
| --- | --- | --- | --- |
| **Qualtrics** | one **session** | `SUM(NumberOfParticipants)` | `SUM(ScheduledHours × NumberOfParticipants)` |
| **Bookings** | one **attendee per booking** | `COUNTROWS` (never `SUM(Signed Up Attendees Count)`) | `SUM(DurationMinutes)/60` |
| **UbiSim** | one **attempt per learner** | `DISTINCTCOUNT(Email)` where `Role='Learner'` | `SUM(DurationMinutes)/60` |

A conformed fact table must state its grain explicitly and convert each source into it. Qualtrics cannot be exploded to learner level (it has counts, not identities), so the natural conformed grain is **session-level with a participant measure**, with Bookings and UbiSim aggregated up to it.

### 4.3 VR double-count risk

| Evidence | Value |
| --- | --- |
| Bookings rows with a `VR:` activity | 691 |
| Attendee-hours in those rows | 690.0 |
| UbiSim learner rows | 3,991 |
| UbiSim learner hours | 882.8 |
| UbiSim emails also present in Bookings | **133 of 148 (90%)** |

A VR session is plausibly recorded **twice** — once as a Bookings reservation and once as one-or-more UbiSim session records. The 30-minute Bookings slot versus the 12.6-minute UbiSim median suggests roughly **one booking → N UbiSim attempts**. Naively summing contact hours across both sources would double-count VR by up to ~690 hours.

`Custom Fields` scenario answers (§2.6, 673 rows) and the shared `mnsu.edu` emails are the most promising keys for reconciling the two. **Recommendation:** pick one system as the system of record for VR contact hours — UbiSim measures *actual* headset time, whereas Bookings measures *scheduled* slot time — and use the other for attendance/no-show analysis only. This needs Megan's decision (Q11).

### 4.4 Learner identity across sources

| Source | Key | Quality |
| --- | --- | --- |
| UbiSim | `Email` | **Best** — 148 distinct, 100% `mnsu.edu`, no typos |
| Bookings | `Customer Email` | Usable, but ~8 typo'd domains and 2.5% blank |
| Qualtrics | *(none)* | **No learner identity at all** — counts only |

Because Qualtrics carries no learner identifier, **an unduplicated "learners served" count across all three sources is not possible** with the current extracts. It can be produced for Bookings + UbiSim only. This is a requirements-level constraint worth surfacing early (Q2).

---

## 5. Open questions for Megan

**Coverage and access**

- **Q1 — Non-overlapping date windows.** Qualtrics covers Feb–Apr 2025 and Bookings covers Jan–Nov 2026, with no shared days. Is there a **2026 Qualtrics export** (`May 25`/`June 25` are empty — did logging stop, or move elsewhere?) and/or a **2025 Bookings export**? Without one of these the sources cannot be reported on a common timeline.
- **Q2 — Unduplicated learner counts.** Qualtrics records only a participant *count*, not learner identities. Is a true unduplicated "learners served" figure required across all activity, or is a per-source count acceptable? If unduplicated is required, Qualtrics needs a roster or a learner-ID question.
- **Q3 — The second Qualtrics survey.** The brief refers to *two* Qualtrics surveys; the workbook supplied contains **one** ("Sim Setup Info") across five month sheets. What is the second survey, and can we get an export?

**Metric definitions**

- **Q4 — Contact-hours formula.** The Feb/Mar subtotal rows compute `Σparticipants × Σhours` (`164 × 38`, `459 × 75`). This confirms the intended definition is *length × participants*, but the aggregate-level calculation overstates the result by **one to two orders of magnitude** — 19.0× for Feb (6,232 vs. a correct 328.0) and 46.0× for Mar (34,425 vs. 748.0) — versus the correct per-session `Σ(participantsᵢ × hoursᵢ)`, which totals 1,978.5 hours across all three months. Confirm we should implement the per-session method — and whether any previously reported figures used the aggregate one.
- **Q10 — `Quiz Score = 0%`.** 65% of UbiSim rows show `0%`. Does this mean "scenario has no quiz" (→ exclude from averages) or a genuine score of zero (→ include)? The answer changes every performance visual.
- **Q11 — VR system of record.** Should VR contact hours come from UbiSim (actual headset time) or Bookings (scheduled slot time)? They cannot both be summed (§4.3).
- **Q12 — Future bookings.** 11 Bookings rows are scheduled after today. Confirm that "learners served" and "contact hours" count only *delivered* activity.

**Missing dimensions**

- **Q8 — Campus.** `Campus` is 100% blank in UbiSim and does not exist in Bookings or Qualtrics. Is campus-level reporting actually required? If so, no current source can supply it — we would need either UbiSim configuration changes or a learner→campus lookup.
- **Q9 — Cohort `1227`.** Populated on only 260 of 4,074 UbiSim rows. What does the code mean, is a lookup available, and should it be populated going forward?
- **Q5 — Funding Source.** All 7 funding columns are 100% blank. Is funding attribution in scope for the dashboard? If so, the survey is not capturing it.
- **Q6 — `Learner Types`.** 100% blank despite being a survey question (and mapped by SD-17). Was it never answered, or is it not exported?
- **Q13 — Term boundaries.** Reporting is requested "by term", but no source has a term field. Confirm the MNSU academic-term date ranges so `SessionDate` can be mapped to a term dimension.
- **Q14 — Activity type taxonomy.** There is no explicit activity-type field. Bookings' `Service` yields a workable 16-value taxonomy (§2.5), but Qualtrics would need it derived from `Manikin Used` / simulated-participant fields. Does Megan have a preferred taxonomy these should map onto?

**Operational**

- **Q7 — Summer volume.** Bookings file `(7)` has only 73 rows for May–Aug versus 1,325 for Jan–Apr. Genuine low season, or a partial export?
- **Q15 — Administrative blocks.** `Time off`, `MLK - Center Closed`, `Spring Btreak`, `DISASTER SIM` are booked as bookings. Confirm all should be excluded — and whether `DISASTER SIM` is a real (large) simulation event that *should* be counted.
- **Q16 — Equipment vs. facilitators.** Confirm `VALT#n`/`VRHEADSET#n` are equipment resources, that the 8 named individuals are the complete facilitator roster, and that `Valt#4`'s lowercase spelling is the same resource as `VALT#1–3`.

---

## 6. Recommended next steps

1. **Resolve Q1 before SD-16 is finalized** — the date-coverage gap is the one finding that could change the schema's shape.
2. **Add a subtotal-row filter to SD-17** (`SessionDate is null`) before that transform is used. Without it, Feb and Mar participant counts load twice — once as 19/45 real rows and again as the subtotal rows carrying 164 and 459.
3. **Correct SD-15's response counts** from 21/47/54 to 19/45/54.
4. **Drop `Learner Types` from SD-17's `SchemaRenameMap`** and `FinalColumnOrder` until Q6 is answered — it currently produces an always-null fact column.
5. **Build the Bookings `Service` parser** with the match-against-`Customer Name` guard (§2.5) — it is 99.85% reliable and unlocks the activity dimension.
6. **Model facilitators and equipment as two dimensions**, using the case-insensitive regex + name-repairing rule in §2.4.
7. **Agree a single system of record for VR hours** (Q11) before any contact-hours measure is published.
