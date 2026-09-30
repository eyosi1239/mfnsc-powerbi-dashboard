# Target Star Schema — MFNSC Simulation Metrics Dashboard

**Ticket:** SD-16
**Status:** Draft for review. Items in §10 need client confirmation before the Power Query transforms and DAX measures are finalized.
**Written:** 2026-09-25, from a full profile of every file in `Sample source/` (Qualtrics Feb/Mar/April 25 CSVs, Bookings `(6)`/`(7)`/`(8)` TSVs, UbiSim `sessions-done (4).csv`).
**Related:** [data-source-field-mapping.md](data-source-field-mapping.md) (standardized field names and data-quality findings; finding IDs such as `B-1`, `U-4` and question IDs such as `Q11` refer to that document), SD-17 (Qualtrics transform), SD-18 (UbiSim transform).

**Core metrics:** learners served and total contact hours, by **term**, **program** and **Service**.

> **Note on identifiers.** This repo is shared. No student names or emails appear in this document; a student name embedded in a source value is shown as `<name>`. UbiSim scenario names are UbiSim's own fictional patient characters, not real people, and are given verbatim so the mapping is actionable. Qualtrics `Recording Name/Patient Name` values are not listed; the Service mapping does not need them.

---

## 0. Decisions this schema is built on

These were decided before this document and are not revisited here.

| # | Decision | Where it shows up |
| --- | --- | --- |
| D1 | One fact table, `FactActivity`. Every row carries `ParticipantCount` and `DurationHours`, so one formula works for every source: `Contact Hours = SUMX(FactActivity, DurationHours * ParticipantCount)` | §1, §3 |
| D2 | Terms are MSU academic years with Fall / Spring / Summer semesters, held in `DimDate` | §6 |
| D3 | "Activity type" in the project description is called **Service** everywhere the client sees it (her term, from Bookings). The dimension is `DimService` | §4, §5 |
| D4 | No raw names or emails in the model. `DimLearner` is keyed on a salted hash of the email. The salt is never stored in the workbook | §7 |
| D5 | UbiSim is the source of truth for VR usage (SD-18). Every UbiSim session record is its own row; attempts are not collapsed | §1, §3 |

---

## 1. Model overview and grain

**Grain of `FactActivity`: one row per recorded activity occurrence, as each source records it.**

| Source | One `FactActivity` row = | `ParticipantCount` | `DurationHours` | `LearnerKey` |
| --- | --- | --- | --- | --- |
| Qualtrics "Sim Setup Info" | one simulation **session** (anonymous group) | `Number of Participants` | `Scheduled total length … (hours)` | null (sessions are anonymous) |
| UbiSim | one **session record** (one attempt by one person) | `1` | `Duration` (HH:MM:SS → hours) | hash of `Email` |
| Bookings | one **attendee's place in one booking** | `1` (never `Signed Up Attendees Count`, see §2.2 of the mapping doc) | `Duration (mins.)` / 60 | hash of `Customer Email` |

Because `ParticipantCount` is 1 on every UbiSim and Bookings row, `DurationHours * ParticipantCount` is per-learner hours for those sources and per-session learner-hours for Qualtrics. One `SUMX` covers all three.

```mermaid
erDiagram
    DimDate ||--o{ FactActivity : "DateKey"
    DimService ||--o{ FactActivity : "ServiceKey"
    DimProgram ||--o{ FactActivity : "ProgramKey"
    DimLearner |o--o{ FactActivity : "LearnerKey (null for Qualtrics)"

    FactActivity {
        string ActivityId PK
        string SourceSystem
        string SourceRecordId
        string DateKey FK
        datetime SessionDateTime
        int ServiceKey FK
        int ProgramKey FK
        string LearnerKey FK
        string ServiceDetail
        int ParticipantCount
        decimal DurationHours
        boolean IsLearner
        boolean IsFuture
        boolean CountsTowardMetrics
        int AttemptNumber
        string BookingId
    }

    DimDate {
        string DateKey PK
        date Date
        int Year
        int MonthNumber
        string MonthName
        string YearMonth
        string AcademicYear
        string Semester
        string Term
        int TermSortOrder
    }

    DimService {
        int ServiceKey PK
        string Service
        string ServiceGroup
        boolean IsReportable
        int SortOrder
    }

    DimProgram {
        int ProgramKey PK
        string Program
        string CourseNumber
        string ProgramCourse
    }

    DimLearner {
        string LearnerKey PK
        date FirstActivityDate
        string FirstSourceSystem
    }
```

Two lookup tables live in the workbook but **not** in the model. Power Query merges them in during load, and the client can edit them without touching code:

- `TermCalendar`: one row per term with its start date (§6).
- `ServiceMap`: one row per raw source value, giving its `ServiceKey`, `ProgramKey` and `ServiceDetail` (§5).

Facilitators, equipment (VALT/VR headsets) and UbiSim performance scores (`CriticalActionsCount`, `QuizScorePercent`, …) are outside the two core metrics and are not modelled here. They can be added later as bridge tables or a separate performance fact without changing this grain.

---

## 2. Tables

### 2.1 `FactActivity`

| Column | Type | Key | Qualtrics source | UbiSim source | Bookings source |
| --- | --- | --- | --- | --- | --- |
| `ActivityId` | text | **PK** | `SourceSystem & "\|" & SourceRecordId` | same | same |
| `SourceSystem` | text | | `"Qualtrics"` | `"UbiSim"` | `"Bookings"` |
| `SourceRecordId` | text | | `Response ID` where present (April export); otherwise month sheet + row number (Feb/Mar have no response ID) | `LearnerKey \| Date \| Scenario \| Attempt` (verified unique on 4,074/4,074 rows) | `Booking Id \| ordinal within booking` (`Booking Id` + email is **not** unique: 3 collisions) |
| `DateKey` | text `yyyyMMdd` | **FK** → `DimDate` | `Enter the date of the simulation:` | `Date` | `Date Time` |
| `SessionDateTime` | datetime (nullable) | | null (start time is unparseable free text, Q-5) | `Date` | `Date Time` |
| `ServiceKey` | integer | **FK** → `DimService` | rule in §5.3 | `Scenario` via `ServiceMap` (§5.2) | parsed `Service` via `ServiceMap` (§5.1) |
| `ProgramKey` | integer | **FK** → `DimProgram` | `Department - Selected Choice` + `Nursing Course Number - Selected Choice` | constant (§5.2, pending) | parsed `Service` via `ServiceMap` (§5.1) |
| `LearnerKey` | text (64 hex) | **FK** → `DimLearner`, nullable | null | HMAC of normalized `Email` | HMAC of normalized `Customer Email`; null when blank |
| `ServiceDetail` | text (nullable) | | `Athletic Training Cases` value, else `Manikin Used` | `Scenario` (whitespace-collapsed) | sub-activity from `Service`, student name removed |
| `ParticipantCount` | integer (nullable) | | `Number of Participants:` | `1` | `1` |
| `DurationHours` | decimal (nullable) | | `Scheduled total length … (hours): - Hours` | `Duration` | `Duration (mins.)` / 60 |
| `IsLearner` | boolean | | `true` | `Role = "Learner"` | `true` (no role field, see §10 P12) |
| `IsFuture` | boolean | | `false` | `false` | `Date Time` > refresh time |
| `CountsTowardMetrics` | boolean | | see §3.1 | see §3.1 | see §3.1 |
| `AttemptNumber` | integer (nullable) | | null | `Attempt` | null |
| `BookingId` | text (nullable) | | null | null | `Booking Id` |

### 2.2 `DimDate`

One row per calendar day, covering the full range of all sources (currently 2024-01-01 to 2027-07-31; extend as data arrives).

| Column | Type | Key | Derivation |
| --- | --- | --- | --- |
| `DateKey` | text `yyyyMMdd` | **PK** | Matches the `DateKey` the SD-17/SD-18 scripts already emit |
| `Date` | date | | |
| `Year` | integer | | calendar year |
| `MonthNumber` | integer | | 1–12 |
| `MonthName` | text | | `Jan` … `Dec` (sort by `MonthNumber`) |
| `YearMonth` | text | | `yyyy-MM` |
| `AcademicYear` | text | | from `TermCalendar` (§6), e.g. `2025-26` |
| `Semester` | text | | `Fall` / `Spring` / `Summer`, from `TermCalendar` |
| `Term` | text | | e.g. `Fall 2025`, from `TermCalendar` |
| `TermSortOrder` | integer | | from `TermCalendar`, so terms sort chronologically not alphabetically |

### 2.3 `DimService`

The shared Service list. Full definitions and mappings are in §5.

| Column | Type | Key | Notes |
| --- | --- | --- | --- |
| `ServiceKey` | integer | **PK** | |
| `Service` | text | | Client-facing name, e.g. `VR Simulation – 1st Semester` |
| `ServiceGroup` | text | | Roll-up for visuals: `VR Simulation`, `Manikin Simulation`, `Skills Evaluation`, `Practice & Orientation`, `Other Simulation`, `Excluded` |
| `IsReportable` | boolean | | `false` for administrative blocks and test bookings; they stay visible in the table but never count |
| `SortOrder` | integer | | Display order |

### 2.4 `DimProgram`

One row per program + course. Every program also has an `(unspecified course)` row for activity that names a program but no course.

| Column | Type | Key | Notes |
| --- | --- | --- | --- |
| `ProgramKey` | integer | **PK** | |
| `Program` | text | | `Nursing – Undergraduate (PLP)`, `Athletic Training`, `Dietetics`, `Unassigned` |
| `CourseNumber` | text (nullable) | | Normalized `NURS nnn`, e.g. `NURS 313` (Bookings' `NURS313` and `357 …` are normalized, B-2) |
| `ProgramCourse` | text | | Display label, e.g. `Nursing – Undergraduate (PLP) · NURS 313` |

Rows seen in the sample: Nursing with `NURS 313`, `317`, `336`, `357`, `364`, `365`, `433`, `435`, `436`, `464`, `466` and unspecified; Athletic Training (unspecified); Dietetics (unspecified); Unassigned.

### 2.5 `DimLearner`

| Column | Type | Key | Notes |
| --- | --- | --- | --- |
| `LearnerKey` | text (64 hex chars) | **PK** | HMAC-SHA256 of the normalized email (§7). Produced upstream, never in Power Query |
| `FirstActivityDate` | date | | Earliest activity across sources; supports "new learners" visuals |
| `FirstSourceSystem` | text | | Source of that first activity |

No name, email, email domain or institution column. Email domain is not a reliable institution proxy anyway (mapping doc §2.7).

---

## 3. Metric logic

### 3.1 The `CountsTowardMetrics` flag

A row counts toward **both** metrics only when **all** of these are true. The flag is computed in Power Query at refresh, so each rule is visible in one place:

1. `IsLearner = true`. This drops UbiSim Administrator and Trainer rows (83 rows).
2. `DimService.IsReportable = true`. This drops administrative blocks and the test booking (B-1, B-3).
3. `IsFuture = false`. This drops Bookings scheduled after the refresh (Q12).
4. The row is **not** a Bookings VR row. UbiSim is the system of record for VR (D5), so Bookings `VR:` rows stay in the table for attendance analysis but do not add hours or learners. Otherwise VR would be counted twice, about 690 hours in the sample (§4.3 of the mapping doc).
5. **Provisional:** the row is not `DISASTER SIM` until Q15 is answered (§10 P13).

The same flag drives both measures, so hours and learners always describe the same set of activity.

### 3.2 Contact hours

**Plain terms:** for every counting row, multiply its hours by its number of participants, then add them all up. For a Qualtrics session that is session length × group size; for a UbiSim or Bookings row it is that one learner's hours.

```DAX
Contact Hours :=
CALCULATE (
    SUMX ( FactActivity, FactActivity[DurationHours] * FactActivity[ParticipantCount] ),
    FactActivity[CountsTowardMetrics] = TRUE ()
)
```

A Qualtrics session with a blank participant count contributes nothing (blank × hours is blank), so its hours are unknown rather than zero. This keeps the existing finding that the Qualtrics total is a floor (Q-10).

### 3.3 Learners served

Qualtrics sessions are anonymous, so learners served has to be two different kinds of count. They are kept as separate measures and only added together under a label that says so.

**Unique learners (UbiSim + Bookings):** the number of different hashed learners with at least one counting row. A student who did 12 VR attempts and 3 competency checks counts once.

```DAX
Unique Learners :=
CALCULATE (
    DISTINCTCOUNTNOBLANK ( FactActivity[LearnerKey] ),
    FactActivity[CountsTowardMetrics] = TRUE ()
)
```

**Qualtrics participants (learner-encounters):** the sum of participant counts on counting Qualtrics sessions. A student in three sessions counts three times, because the survey records a count, not identities.

```DAX
Qualtrics Participants :=
CALCULATE (
    SUM ( FactActivity[ParticipantCount] ),
    FactActivity[SourceSystem] = "Qualtrics",
    FactActivity[CountsTowardMetrics] = TRUE ()
)
```

**Combined (not unduplicated):**

```DAX
Learners Served (unique + Qualtrics encounters) :=
[Unique Learners] + [Qualtrics Participants]
```

Caveats to show next to this number on the dashboard:

- The combined figure is **not** an unduplicated headcount. A student can appear in a Qualtrics count and also as a unique UbiSim/Bookings learner (Q2).
- The 32 counting Bookings rows with a blank email add hours but no learners.
- Bookings has no role field, and staff sometimes book sessions themselves (mapping doc §2.4). They count as learners unless the upstream step removes known staff emails (§10 P12).

### 3.4 Expected values from the sample files

For validating the transforms and measures once they exist. Bookings figures use a refresh date of 2026-09-25 for `IsFuture`.

| Source | Counting rows | Contact hours | Learners |
| --- | --- | --- | --- |
| Qualtrics | 118 sessions | 1,978.5 | 1,070 participants (encounters) |
| UbiSim | 3,991 | 882.81 | 144 unique |
| Bookings (non-VR, excluding blocks, test, DISASTER SIM and 7 future rows) | 884 | 570.92 | 294 distinct emails, before domain-typo fixes (B-5) |
| **All** | | **3,432.23** | 306 unique across UbiSim ∪ Bookings (132 in both), plus 1,070 Qualtrics encounters |

The sources still do not overlap in time (Qualtrics: spring 2025, Bookings: 2026, Q1), so the combined totals mix periods.

---

## 4. Data dictionary

| Term | Table.Column | Definition |
| --- | --- | --- |
| **Service** | `DimService.Service` | The kind of activity delivered, in the client's own word (from Bookings). **Service = "activity type" in the project description.** Examples: VR Simulation – 1st Semester, Skills Competency Check |
| Service group | `DimService.ServiceGroup` | Roll-up of Services for summary visuals |
| Service detail | `FactActivity.ServiceDetail` | The source's own finer label: UbiSim scenario, Bookings sub-activity, Qualtrics manikin or case. Used for drill-through, never for grouping totals |
| Reportable service | `DimService.IsReportable` | `false` for Bookings entries that are not learner activity (center closures, time off, test bookings) |
| Program | `DimProgram.Program` | Academic program the activity served. Qualtrics `Department`; for Bookings, derived from the course in the Service label |
| Course | `DimProgram.CourseNumber` | Course number, normalized to `NURS nnn` |
| Term | `DimDate.Term` | One specific semester: `Semester` plus its calendar year, e.g. `Spring 2026` (§6). Use it to compare individual terms over time; sort by `TermSortOrder` |
| Academic year | `DimDate.AcademicYear` | MSU academic year: Fall, then Spring, then Summer, e.g. `2025-26` = Fall 2025 + Spring 2026 + Summer 2026 |
| Semester | `DimDate.Semester` | The semester name only: `Fall`, `Spring` or `Summer`, with no year. Not redundant with `Term`: it groups the same semester across years (e.g. every Fall), while `Term` names one occurrence (`Fall 2025`) |
| Learner | `DimLearner` | A person identified only by `LearnerKey`, a keyed hash of their normalized email. Exists for UbiSim and Bookings only |
| Participant count | `FactActivity.ParticipantCount` | People served by the row: the group size for a Qualtrics session, `1` for UbiSim and Bookings rows |
| Duration hours | `FactActivity.DurationHours` | Length of the activity in hours. Qualtrics: scheduled session length including pre-brief and debrief. UbiSim: actual headset time. Bookings: scheduled slot length |
| Contact hours | measure | Σ(`DurationHours` × `ParticipantCount`) over counting rows (§3.2) |
| Unique learners | measure | Distinct `LearnerKey` over counting rows (§3.3) |
| Qualtrics participants | measure | Σ `ParticipantCount` over counting Qualtrics sessions; counts a student once per session (§3.3) |
| Counts toward metrics | `FactActivity.CountsTowardMetrics` | Whether the row feeds contact hours and learners served (§3.1) |
| Is learner | `FactActivity.IsLearner` | `false` for UbiSim Administrator/Trainer rows |
| Is future | `FactActivity.IsFuture` | Bookings dated after the last refresh; not yet delivered |
| Source system | `FactActivity.SourceSystem` | `Qualtrics`, `UbiSim` or `Bookings` |
| Attempt number | `FactActivity.AttemptNumber` | UbiSim attempt counter for that learner and scenario (1–10). Degenerate column: **always null on Qualtrics and Bookings rows by design**, because those sources have no attempts. A null here is not missing data |
| Booking ID | `FactActivity.BookingId` | Bookings booking identifier; a group booking has one row per attendee. Degenerate column: **always null on Qualtrics and UbiSim rows by design**, because those sources have no bookings. A null here is not missing data |

---

## 5. Service taxonomy

### 5.0 The shared Service list

Sources describe activity at very different levels: Bookings names specific course events, UbiSim names VR scenarios, and Qualtrics has no service field at all. The shared list sits at the level the client already uses in Bookings, **with the course moved out** into `DimProgram`. Without that, "by Program" and "by Service" would encode the course twice. The source's own label is kept in `ServiceDetail`.

Counts are sample rows (all roles, all dates) and are sorted so the largest items get reviewed first. ⚠ marks a mapping that needs client confirmation (§10).

| Key | Service | Service group | Reportable | Qualtrics rows | UbiSim rows | Bookings rows |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | VR Simulation – 1st Semester | VR Simulation | yes | — | 2,202 | 393 |
| 2 | VR Simulation – 2nd Semester | VR Simulation | yes | — | 1,673 | 279 |
| 3 | VR Simulation – 3rd Semester | VR Simulation | yes | — | 0 | 18 |
| 4 | VR Simulation – Semester Unassigned ⚠ | VR Simulation | yes | — | 199 | — |
| 5 | Manikin Simulation ⚠ (name) | Manikin Simulation | yes | 116 | — | — |
| 6 | Standardized Patient Simulation ⚠ | Other Simulation | yes | 2 | — | — |
| 7 | Skills Competency Check | Skills Evaluation | yes | — | — | 467 |
| 8 | Final Performance Evaluation ⚠ | Skills Evaluation | yes | — | — | 138 |
| 9 | Skills Retest ⚠ | Skills Evaluation | yes | — | — | 39 |
| 10 | Orientation ⚠ | Practice & Orientation | yes | — | — | 138 |
| 11 | Open Lab / Practice | Practice & Orientation | yes | — | — | 82 |
| 12 | Virtual Visit Simulation | Other Simulation | yes | — | — | 13 |
| 13 | Reverse Simulation ⚠ | Other Simulation | yes | — | — | 7 |
| 14 | Disaster Simulation ⚠ | Other Simulation | provisional no | — | — | 1 |
| 90 | Administrative Block | Excluded | no | — | — | 4 |
| 91 | Test Booking | Excluded | no | — | — | 1 |
| | **Total** | | | **118** | **4,074** | **1,580** |

VR orientations (Hospital Room, Skills, Medication/Blood Administration, OB Hospital Room) map to the VR semester Services, not to Orientation. That follows the client's own practice: in Bookings, learners pick those orientations as scenarios under `VR: 1st/2nd Semester Scenarios`.

### 5.1 Bookings → Service

Parsing rule (from mapping doc §2.5): split `Service` on ` - `. Strip the last segment **only** when it matches `Customer Name`; that segment is the student's name. The first segment is the event; any middle segment is the sub-activity. Whitespace is collapsed before matching. After stripping names, **28 distinct values** remain:

| Parsed Bookings value | Rows | Hours | Service | Program · Course |
| --- | --- | --- | --- | --- |
| `VR: 1st Semester Scenarios` | 393 | 392.0 | VR Simulation – 1st Semester | Nursing ⚠ · unspecified |
| `VR: 2nd Semester Scenarios` | 279 | 279.0 | VR Simulation – 2nd Semester | Nursing ⚠ · unspecified |
| `Sim Center Scavenger Hunt` | 138 | 69.0 | Orientation ⚠ | Unassigned ⚠ |
| `NURS 313 - Diabetes Competency` | 80 | 40.0 | Skills Competency Check | Nursing · NURS 313 |
| `NURS 313 - Respiratory Competency` | 75 | 37.5 | Skills Competency Check | Nursing · NURS 313 |
| `IV MED ADMIN - 2nd SEMESTER TEST OUTS` | 73 | 36.5 | Skills Competency Check | Nursing ⚠ · unspecified ⚠ |
| `NURS 317 Final Performance Evaluation` | 71 | 53.2 | Final Performance Evaluation | Nursing · NURS 317 |
| `NURS 313 - Med Admin Competency Check` | 70 | 35.0 | Skills Competency Check | Nursing · NURS 313 |
| `NURS 313 - Assessment Competency Checks` | 69 | 36.0 | Skills Competency Check | Nursing · NURS 313 |
| `NURS 357 Final Performance Evaluation` | 67 | 50.2 | Final Performance Evaluation | Nursing · NURS 357 |
| `NURS 357 - Enteral Testout` | 66 | 33.5 | Skills Competency Check | Nursing · NURS 357 |
| `Open Lab w/Grace` | 55 | 55.0 | Open Lab / Practice | Unassigned ⚠ |
| `357 PP/Foley Competency Eval - SIGN UP IN PAIRS!` | 34 | 68.0 | Skills Competency Check | Nursing · NURS 357 |
| `IV ARM PRACTICE SESSION (SIGN UP WITH PARTNER)` | 27 | 26.5 | Open Lab / Practice | Unassigned ⚠ |
| `VR: 3rd Semester Scenarios - Clinical Replacement` | 18 | 18.0 | VR Simulation – 3rd Semester ⚠ | Nursing ⚠ · unspecified |
| `NURS 317 Final Retest - Med Admin ONLY` | 16 | 5.7 | Skills Retest ⚠ | Nursing · NURS 317 |
| `Athletic Training - Virtual Visit Simulation` | 13 | 5.4 | Virtual Visit Simulation | Athletic Training · unspecified |
| `NURS 313 - Diabetes Retest` | 10 | 5.0 | Skills Retest ⚠ | Nursing · NURS 313 |
| `Reverse Simulation Recordings` | 7 | 6.5 | Reverse Simulation ⚠ | Unassigned ⚠ |
| `NURS313 - Med Admin Retest` | 5 | 2.5 | Skills Retest ⚠ | Nursing · NURS 313 (normalized, B-2) |
| `NURS 357 Foley/PP Retest` | 5 | 3.8 | Skills Retest ⚠ | Nursing · NURS 357 |
| `Time off` | 2 | 48.0 | Administrative Block | Unassigned |
| `NURS 317 Final Retest - Assessment ONLY` | 2 | 1.0 | Skills Retest ⚠ | Nursing · NURS 317 |
| `MLK - Center Closed` | 1 | 24.0 | Administrative Block | Unassigned |
| `Spring Btreak` | 1 | 120.0 | Administrative Block | Unassigned |
| `NURS 313 - Respiratory Retest` | 1 | 0.5 | Skills Retest ⚠ | Nursing · NURS 313 |
| `DISASTER SIM` | 1 | 24.0 | Disaster Simulation ⚠ | Unassigned |
| `TEST VR: 1st Semester Scenarios - <name>` | 1 | 1.0 | Test Booking | Unassigned |

"Nursing" in this table means the `Nursing – Undergraduate (PLP)` program, pending P9.

### 5.2 UbiSim → Service

UbiSim records no semester or course. Bookings does: 673 VR bookings carry the learner's chosen scenario in ` Custom Fields`. **Every one of the 17 scenarios chosen there appears under exactly one VR semester**, which gives an evidence-based mapping. Scenario names are matched after collapsing repeated spaces (U-4). The Stacey Jones scenario has three spellings across the two systems; they are joined by explicit alias rows in `ServiceMap`, marked *alias* below.

Program for every UbiSim row: `Nursing – Undergraduate (PLP)`, unspecified course ⚠ (P9).

| UbiSim `Scenario` | Rows | Learner rows | Learner hours | Service | Evidence (Bookings choices) |
| --- | --- | --- | --- | --- | --- |
| Morgan Therin - Alzheimer's Disease: Safe Medication Administration | 416 | 409 | 94.2 | VR – 1st Semester | 43 × 1st |
| Eloise Jennings - Type II Diabetes: Safe Medication Administration | 410 | 406 | 101.9 | VR – 1st Semester | 41 × 1st |
| Meredith Williams - Coronary Artery Disease: Assessment | 332 | 332 | 65.4 | VR – 1st Semester | 38 × 1st |
| Angela Harrison - Depression | 329 | 328 | 56.4 | VR – 2nd Semester | 64 × 2nd |
| Brandon Daniels - Anxiety | 283 | 282 | 43.6 | VR – 2nd Semester | 55 × 2nd |
| Angel Velazquez - Mental Status Exam | 198 | 196 | 31.4 | VR – 2nd Semester | 44 × 2nd |
| Mota Perez-Medina - Room of Errors | 191 | 191 | 55.9 | VR – 1st Semester | 39 × 1st |
| Marie Jackson - Angina | 187 | 185 | 47.2 | VR – 2nd Semester | 30 × 2nd |
| Hospital Room Orientation | 185 | 173 | 56.4 | VR – 1st Semester | 108 × 1st |
| Stacey Jones  - Post-op Pain Management | 183 | 182 | 41.9 | VR – 1st Semester ⚠ *alias* | 33 × 1st as "…Postoperative Pain Management Fundamentals" |
| Stacey Jones  - Postoperative Pain Management | 168 | 167 | 35.4 | VR – 1st Semester ⚠ *alias* | same |
| Skills Orientation | 166 | 163 | 48.6 | VR – 1st Semester | 55 × 1st |
| Hana Kamiya-Johnson - Preterm Labor | 163 | 162 | 44.3 | VR – 2nd Semester | 16 × 2nd |
| Laura Lewis - Management of the First Stage of Labor | 160 | 160 | 30.5 | VR – 2nd Semester | 19 × 2nd |
| Geraldine Larson - Anemia: Blood Transfusion | 157 | 157 | 36.9 | VR – 2nd Semester | 26 × 2nd |
| Medication Administration Orientation | 151 | 150 | 35.5 | VR – 1st Semester | 36 × 1st |
| **MSU Joan Rodgers - Type II Diabetes Management** | **143** | **143** | **32.8** | **VR – Semester Unassigned ⚠** | none: not offered in Bookings |
| Obstetrics Hospital Room Orientation | 100 | 98 | 9.8 | VR – 2nd Semester | 10 × 2nd |
| Blood Administration Orientation | 96 | 96 | 13.1 | VR – 2nd Semester | 15 × 2nd |
| Tutorial - Hospital Room Orientation | 12 | 0 | 0.0 | VR – Semester Unassigned ⚠ | none |
| Joan Rodgers - Type II Diabetes Management | 9 | 1 | 0.3 | VR – Semester Unassigned ⚠ | none |
| Daniel Maxwell- Post Op Hip Arthroplasty: Safe Medication Administration | 7 | 6 | 0.9 | VR – Semester Unassigned ⚠ | none |
| Tutorial - Infant Hospital Room Orientation | 7 | 0 | 0.0 | VR – Semester Unassigned ⚠ | none |
| PPE Anteroom Orientation | 4 | 4 | 0.3 | VR – Semester Unassigned ⚠ | none |
| Xavion Alexander - Sickle Cell Disease: Pain Episode | 3 | 0 | 0.0 | VR – Semester Unassigned | none |
| Blood Administration Tutorial | 2 | 0 | 0.0 | VR – Semester Unassigned | none |
| 12 further scenarios with 1 row each (all non-learner; see note) | 12 | 0 | 0.0 | VR – Semester Unassigned | none |
| **Total (38 distinct)** | **4,074** | **3,991** | **882.8** | | |

The 12 single-row scenarios are: Skylar Holmes - Acute Abdominal Pain; Calvin Bates - Cellulitis & Acute Kidney Injury; Infant Hospital Room Orientation; Elizabeth Longo - End of Life Care; Anthony Hawkins - Acute Abdominal Pain; Emma Albright - Febrile Infant; Sandra Garces - Hyperemesis Gravidarum; Earl Jenkins - Heart Failure Exacerbation; Ana Mendes - Unwitnessed Fall: Observation; Trent Jensen - Cystic Fibrosis; Tanisha Reaves - HIV & Shingles; Santiago Ramos  - Pediatric ADHD. All are Administrator/Trainer rows, mostly from March 2024, and do not count toward metrics whatever their Service.

Two limits on this evidence:

- The semester mapping comes from **2026** Bookings only. Applying it to UbiSim rows from 2024–25 assumes each scenario stayed in the same semester. That holds only if the curriculum did not move it (P3).
- No UbiSim scenario maps to 3rd Semester. The 18 `VR: 3rd Semester Scenarios - Clinical Replacement` bookings carry no scenario choice, so whatever they used cannot be identified.

### 5.3 Qualtrics → Service

Qualtrics has no service field. Every real session is `Simulation Branch = Academic`, and the survey itself is the manikin/sim-room setup log. What varies is Department, Course, Manikin, simulated participant use and room. The rule:

| Condition (118 real sessions) | Rows | Contact hours | Service | Program · Course |
| --- | --- | --- | --- | --- |
| `Department = Nursing - Undergraduate (PLP)`, a manikin recorded | 105 | ≈1,895 | Manikin Simulation ⚠ | Nursing · `Nursing Course Number` (1 row has no course → unspecified) |
| `Department = Nursing - Undergraduate (PLP)`, `Manikin Used = None` | 1 | (in the 1,895.5 nursing total) | Manikin Simulation ⚠ | Nursing · course as recorded |
| `Department = Athletic Training` (`Athletic Training Cases = Emergency`, SimMan manikins) | 8 | 35.0 | Manikin Simulation | Athletic Training · unspecified |
| `Department = Dietetics` (`Manikin Used = None`, simulated participant = Yes) | 2 | 48.0 | Standardized Patient Simulation ⚠ | Dietetics · unspecified |
| `Department` blank (genuine dated sessions) | 2 | 0 (participant count blank, Q-10) | Manikin Simulation | Unassigned |

The Nursing groups together carry 1,895.5 contact hours. `ServiceDetail` holds the `Athletic Training Cases` value where present, otherwise `Manikin Used`. That is why the manikin spelling variants (Q-6) need their lookup before they are shown.

Ten sessions (8 Nursing, 2 Dietetics) record a simulated participant or standardized patient who was not a student. Only the two Dietetics sessions, which had no manikin at all, are mapped away from Manikin Simulation.

---

## 6. Terms and academic year

### 6.1 Summer placement — verified

**MSU (Minnesota State University, Mankato) places Summer at the end of the academic year.** The academic year runs Fall → Spring → Summer, so Summer 2026 belongs to **2025-26**.

Sources, checked 2026-09-25:

- MSU Academic Affairs, [Academic Calendars Overview](https://admin.mnsu.edu/academic-affairs/university-calendars/academic-calendars/academic-calendars-overview/). Under the heading "Academic Year 2025-2026" it lists Fall (Aug 25 – Dec 12, 2025), Spring (Jan 12 – May 8, 2026) and Summer (May 26 – Jul 31, 2026), and the same pattern for 2026-27 through 2028-29.
- MSU Academic Affairs, [Summer Term Calendar](https://admin.mnsu.edu/academic-affairs/university-calendars/academic-calendars/summer-term-calendar/). It lists "Academic Year 2025-2026: May 26 – July 31, 2026".
- MSU, [Academic Calendar for 2024-2025](https://mankato.mnsu.edu/contentassets/02a68186edfb447c8a8f8157219fd87a/academic-year-calendar-2024-25.pdf) (PDF). It covers August 2024 to July 2025: Fall Aug 26 – Dec 13, 2024; Spring Jan 13 – May 2, 2025 (exams May 5–9); Summer May 19 – Jul 25, 2025.

MSU's published calendars use this convention. P1 asks whether the client's own reporting (for example accreditation or institutional research) groups years differently.

### 6.2 `TermCalendar` — easy to change

Terms are **data, not code**. `TermCalendar` is an editable table in the workbook with one row per term. Power Query assigns each date to the latest term whose `TermStartDate` is on or before it, and copies that row's `Semester`, `AcademicYear` and `Term` into `DimDate`.

To move Summer to the following academic year, edit the `AcademicYear` cell on the Summer rows. No query changes are needed.

| Term | Semester | AcademicYear | TermStartDate | TermSortOrder | Source |
| --- | --- | --- | --- | --- | --- |
| Spring 2024 | Spring | 2023-24 | *pending (P2)* | 1 | not yet sourced |
| Summer 2024 | Summer | 2023-24 | *pending (P2)* | 2 | not yet sourced |
| Fall 2024 | Fall | 2024-25 | 2024-08-26 | 3 | 2024-25 calendar PDF |
| Spring 2025 | Spring | 2024-25 | 2025-01-13 | 4 | 2024-25 calendar PDF |
| Summer 2025 | Summer | 2024-25 | 2025-05-19 | 5 | 2024-25 calendar PDF |
| Fall 2025 | Fall | 2025-26 | 2025-08-25 | 6 | Calendars Overview |
| Spring 2026 | Spring | 2025-26 | 2026-01-12 | 7 | Calendars Overview |
| Summer 2026 | Summer | 2025-26 | 2026-05-26 | 8 | Calendars Overview |
| Fall 2026 | Fall | 2026-27 | 2026-08-24 | 9 | Calendars Overview |
| Spring 2027 | Spring | 2026-27 | 2027-01-11 | 10 | Calendars Overview |
| Summer 2027 | Summer | 2026-27 | 2027-05-24 | 11 | Calendars Overview |

**Days between terms** (finals week, winter break, early August) belong to the term that just ended. For example, 2025-12-20 falls in Fall 2025 and 2026-08-10 falls in Summer 2026. This keeps every date in exactly one term with no gaps. It is a modelling choice to confirm (P1).

Only 37 UbiSim rows (March 2024, all Administrator/Trainer) fall before Fall 2024, so the pending 2023-24 dates do not affect any counted metric in the sample.

---

## 7. Learner identity: where the hashing happens

Power Query has no built-in cryptographic hash, so the email must be hashed **before** the file reaches the workbook.

### 7.1 Options

| | A. Upstream Python script (**recommended**) | B. Power Automate flow | C. Restricted email → ID lookup table |
| --- | --- | --- | --- |
| How | A small script run on each new export: normalizes emails, computes HMAC-SHA256 with the secret key, removes all names, and writes a de-identified CSV to the SharePoint folder Power Query reads | A flow triggered when an export lands in SharePoint, doing the same work | A table in a restricted SharePoint location mapping each email to a random ID; Power Query merges against it |
| Real keyed hash | Yes: Python `hmac` + `hashlib`, standard library only | Only with extra components (for example an Azure Function or custom connector called from the flow); not assumed to be available natively | No hash at all; the ID is arbitrary |
| Salt/key location | OS keychain or credential store on the steward's machine; never in the workbook or repo | Azure Key Vault or connector settings | n/a |
| Raw emails in the workbook | Never | Never | **Yes.** The workbook refresh must read the lookup, so anyone who can refresh can read emails |
| New learners | Automatic | Automatic | Manual: someone must add each new email |
| Cost and setup | Free; needs Python on one machine and a person to run it | Possible premium licensing and Azure resources; needs IT involvement | Free; ongoing manual upkeep |
| Main risk | A manual step someone can forget; mitigate later with a scheduled task | Most moving parts; hardest for a student team to hand over | Defeats decision D4, because PII sits next to the model |

**Recommendation: A.** It is the only option that is both a real keyed hash and keeps every name and email out of the workbook, with no licensing or IT dependency. B is the natural upgrade once the process is stable and IT can host it. C is not recommended.

### 7.2 Rules for the upstream step

1. **Normalize before hashing.** Trim, then lowercase. Without this the same person hashes differently in UbiSim and Bookings (132 of the 144 UbiSim learners also appear in counting Bookings rows).
2. **Correct Bookings email-domain typos before hashing** (B-5: `msnu.edu`, `mnus.edu`, `mnsu.com`, `go.minnstate.exu`, …) using a small correction list. A hash cannot be corrected afterwards.
3. **Use HMAC-SHA256 with a secret key**, not a public salt concatenated to the email. The key is the "salt" in decision D4. It lives in the OS credential store and is never written to the workbook, the repo or the output file. If it is lost, every `LearnerKey` changes, so it must be backed up securely.
4. **Remove every other personal field in the same step**, or it will still reach the workbook:
   - UbiSim `User`;
   - Bookings `Customer Name` and `Customer Phone` (B-6);
   - the student name at the end of Bookings `Service`, stripped with the §5.1 rule before writing;
   - partner names in ` Custom Fields`.
5. Optionally, drop rows whose email is on a known-staff list (P12).
6. Output one de-identified file per export. Power Query reads only these files.

This means the SD-18 UbiSim script (§8) must change to read the de-identified file and emit `LearnerKey` instead of `LearnerName` and `LearnerEmail`.

---

## 8. Alignment with the existing Power Query scripts

Both scripts are on local feature branches (`feat/qualtrics-power-query-transform`, `feat/ubisim-power-query`) and are **not yet on `main`**.

| `FactActivity` column | SD-17 Qualtrics output | SD-18 UbiSim output | Change needed |
| --- | --- | --- | --- |
| `DateKey` | `DateKey` (text `yyyyMMdd`) | `DateKey` (text `yyyyMMdd`) | none |
| `SessionDateTime` | — (has `SessionDate`, `SessionStartTime`) | `SessionDateTime` | Qualtrics: null |
| `DurationHours` | `ScheduledHours` | `DurationHours` | Qualtrics: rename |
| `ParticipantCount` | `NumberOfParticipants` | — | Qualtrics: rename; UbiSim: add constant `1` |
| `SourceSystem` | — | `SourceSystem` | Qualtrics: add |
| `SourceRecordId` | `Source Month` (with a space; the mapping doc calls it `SourceMonthSheet`) | — | Both: build as in §2.1 |
| `ServiceKey`, `ServiceDetail` | — (`ManikinUsed` available) | `ScenarioName` | Both: merge `ServiceMap` |
| `ProgramKey` | `Department`, `NursingCourseNumber` | — | Qualtrics: merge program map; UbiSim: constant |
| `LearnerKey` | — | `LearnerName`, `LearnerEmail` | **UbiSim: replace with `LearnerKey` from the de-identified file (§7)** |
| `IsLearner` | — | `IsLearner` | Qualtrics: constant `true` |
| `AttemptNumber` | — | `AttemptNumber` | none |
| *(not in fact)* | `LearnerTypes`, `OperatorSimTech`, `SimulationRoomNumber`, … | `ParticipantRole`, `QuizScorePercent`, `FacilitatorName`, … | Keep in the staging query; not loaded to the fact. `LearnerTypes` is always null (Q6) |

**Blocking issue in SD-17.** Its `SchemaRenameMap` keys do not match the real Qualtrics headers. 9 of 11 are missing: for example, the script expects `Enter the date of the simulation` and `Department (Selected Choice / Other)`, but the export has `Enter the date of the simulation:` and `Department - Selected Choice`. Because the script uses `MissingField.UseNull`, it loads without error but produces null dates, hours, participant counts and departments. This needs fixing on the SD-17 branch before any Qualtrics numbers are trusted. The correct header strings are in mapping doc §1.4.

There is no Bookings transform yet. Its parsing rules are §5.1 of this document and §2.3–2.6 of the mapping doc.

---

## 9. Build order

1. Client confirms §10 items P3–P9 (they change `ServiceMap` rows, not structure).
2. Fix SD-17 headers; build the upstream de-identification step (§7).
3. Create `TermCalendar` and `ServiceMap` as workbook tables.
4. Update SD-17 and SD-18 to emit the `FactActivity` columns (§8); write the Bookings transform.
5. Append the three into `FactActivity`; build dimensions; add measures (§3).
6. Validate against §3.4.

---

## 10. Pending client confirmation

Ordered by rows affected, largest first.

| # | Item | Rows affected | Proposed default until confirmed |
| --- | --- | --- | --- |
| P3 | **UbiSim scenarios mapped to VR semesters using 2026 Bookings choices.** Is each scenario's semester stable across 2024–2026? Is `Stacey Jones - Post-op Pain Management` / `Postoperative Pain Management` / `…Fundamentals` one scenario? | 3,875 (351 via the alias) | Map as in §5.2 |
| P4 | **UbiSim scenarios with no semester evidence.** Largest: `MSU Joan Rodgers - Type II Diabetes Management` (143 learner rows, Oct 2025); also Daniel Maxwell, PPE Anteroom Orientation, tutorials. Which semester, if any? | 199 | VR Simulation – Semester Unassigned |
| P5 | **Retests:** separate `Skills Retest` Service, or merged into their parent Service (Competency Check / Final Performance Evaluation)? And is `Final Performance Evaluation` separate from `Skills Competency Check`? | 177 | Separate Services |
| P6 | **`Sim Center Scavenger Hunt`** as Orientation, and its program (it names none) | 138 | Orientation · Unassigned |
| P7 | **Qualtrics Service name.** Is "Manikin Simulation" the client's term for these sessions? | 116 | Manikin Simulation |
| P8 | **Open Lab w/Grace, IV ARM PRACTICE SESSION, Reverse Simulation Recordings:** Service and program. What is "Reverse Simulation"? | 89 | Open Lab / Practice; Reverse Simulation; program Unassigned |
| P9 | **Program for VR and unlabelled nursing activity.** Assign all UbiSim rows, Bookings `VR:` rows and `IV MED ADMIN - 2nd SEMESTER TEST OUTS` (73) to `Nursing – Undergraduate (PLP)`? Could Cohort `1227` (Q9) identify programs later? | ~4,840 | Nursing – Undergraduate (PLP), unspecified course |
| P10 | **VR 3rd Semester – Clinical Replacement**: its own Service, or a note on VR Simulation? | 18 | Own Service |
| P11 | **Dietetics sessions** with no manikin and a standardized patient: `Standardized Patient Simulation`, or Manikin Simulation? | 2 | Standardized Patient Simulation |
| P13 | **`DISASTER SIM`** (24 h, no customer): a real event that should count, or a calendar block? (Q15) | 1 | Not counted |
| P12 | **Staff as Bookings customers.** Is there a staff email list to exclude, so staff self-bookings don't count as learners? | unknown | Counted |
| P1 | **Summer placement and between-term days.** MSU's calendar places Summer at the end of the academic year (§6.1, verified). Does the client's reporting use the same grouping, and should break days belong to the term just ended? | all | As MSU publishes; break days to the term just ended |
| P2 | **AY 2023-24 term start dates** (Spring and Summer 2024). Not found on MSU's current calendar pages | 37 non-learner rows | Leave pending; no counted rows affected |
| — | Open from the mapping doc and still relevant here: **Q1** (non-overlapping source dates), **Q2** (unduplicated learners), **Q11** is answered by D5, **Q12** (future bookings, implemented as `IsFuture`) | | |
