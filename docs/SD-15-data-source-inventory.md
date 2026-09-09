# SD-15: Data Source Inventory & Field Mapping

**Status:** In progress — Qualtrics and Bookings-export (Usage By Month) sources reviewed. Bookings API/live export and UbiSim are still blocked/pending.

**Related tickets:** SD-15 (this doc), SD-4 (Qualtrics access spike), SD-5 (Bookings access spike), SD-6 (UbiSim access spike), SD-16 (target schema design)

## 1. Qualtrics — "Sim Setup Info" survey (Qualtrics_RAW_Data.xlsx)

**File structure:** One sheet per month (Feb 25, Mar 25, April 25, May 25, June 25). May 25 and June 25 are currently empty — not yet logged by staff.

**Row counts:** Feb 25 = 21 responses, Mar 25 = 47, April 25 = 54.

### 1.1 Data quality finding — column offset between months

Feb 25 and Mar 25 both have 40 columns and match each other exactly.

April 25 has 57 columns because it includes 17 standard Qualtrics export metadata columns at the start (Start Date, End Date, Response Type, IP Address, Progress, Duration (in seconds), Finished, Recorded Date, Response ID, Recipient Last/First Name, Recipient Email, External Data Reference, Location Latitude/Longitude, Distribution Channel, User Language) that Feb/Mar do not have.

After that 17-column offset, the actual survey question columns are identical across all three months.

**Implication for Power Query (SD-17):** the transform must detect and strip Qualtrics metadata columns by header name when present, rather than assuming a fixed column index — column position is not stable month to month.

### 1.2 Core survey fields (canonical, post-metadata-offset)

| Field (survey question) | Notes |
| --- | --- |
| Enter the date of the simulation | Session date |
| Simulation Branch | e.g. "Academic" |
| Operator/Sim Tech (Selected Choice / Other) | Staff running the session |
| Start time of pre-brief/session | Time of day |
| Scheduled total length of session in center, incl. pre-brief/sim/debrief (Hours) | Candidate source for contact-hours metric — confirm with Megan whether this is per-learner or per-session |
| Recording Name/Patient Name | References sim center calendar section |
| Simulation Room Number | |
| Debrief location (Selected Choice / Other) | |
| Other locations used (Selected Choice / Other) | |
| Manikin Used | |
| Number of Participants | Candidate source for learner-count metric |
| Was there a simulated participant/standardized patient not in the group? | |
| Name(s) of simulated participant | Inconsistently filled |
| Number of simulated participants used (Selected Choice / Other) | |
| Department (Selected Choice / Other) | Candidate for program/activity breakdown |
| Nursing Course Number (Selected Choice / OTHER) | Candidate for program/activity breakdown |
| Athletic Training Cases (Selected Choice / Other) | |
| Speech Cases (Selected Choice / Other) | |
| Learner Types (Selected Choice / Other) | |
| Workforce Partner (Selected Choice / Other) | |
| Mayo Clinic Health System Projects | |
| South Central (Selected Choice / Other) | |
| Funding Source (Selected Choice + 6 text sub-fields per source type) | |

### 1.3 Open questions for Megan / team

- Is "contact hours" for accreditation = session length as-is, or session length × Number of Participants?
- There's no explicit "activity type" field (VR vs. manikin vs. standardized patient) — does this need to be derived from Manikin Used / simulated-participant fields, or does Megan have a preferred taxonomy?
- Confirm whether Feb 25/Mar 25 had metadata columns manually stripped before export, or came from a different export method than April 25 — matters for whether future months will need the same offset-detection logic.

## 2. "Usage By Month" exports (Bookings-sourced scheduling reports)

**Files:** `2023__Usage_By_Month.xlsx` and `2023__Usage_By_Month_1.xlsx` — confirmed byte-identical duplicates (same file uploaded twice).

**Structure:** 8 sheets — one per quarter/year (Q1-2023, Q1-2022, Q2-2023, Q4-2023, Q4-2022, Q3-2023, Q2-2022), plus one rollup sheet (Tables and Graphs).

### 2.1 Data quality finding — report export, not tabular data

Each quarter sheet is a raw report export: title block, filter metadata (date range, report-run timestamp), then a small table starting several rows down. This confirms the earlier note that these are formatted report outputs, not clean tabular data — any ingestion needs to skip the header/metadata rows and locate the actual data table by content, not fixed row number.

### 2.2 Fields available

| Field | Notes |
| --- | --- |
| Month/Year (e.g. "January 2023") | |
| Hours Scheduled | Aggregate, monthly |
| Prior-year hours (comparison column) | e.g. 2022 value shown alongside 2023 |
| % Change | Year-over-year |

The **Tables and Graphs** sheet is the cleanest version of this — already a year-over-year rollup by month (2022 total hours, 2023 total hours, % change) — closest to tabular and likely the best starting point if this source is used at all.

### 2.3 Gap

No learner counts, no activity type, and no program/course breakdown — only aggregate hours scheduled per month. This source alone cannot support the dashboard's core metrics (learner counts + contact hours by term/program/activity type); it would need to be joined with Qualtrics or Bookings session-level detail to be useful, or used only for a high-level hours trend line.

## 3. Bookings calendar (VR / student drop-in sessions)

**Status:** Not yet available. No export or API access confirmed — blocked on SD-5 (Bookings spike: unclear whether MFNSC calendars are shared vs. personal, and whether MSU's education tenant covers the Bookings API). Manual CSV export is the documented fallback if API access doesn't pan out.

**Expected/placeholder fields** (to confirm once access exists): session date/time, session type (VR vs. testing/competency demo), attendee count, duration.

## 4. UbiSim (VR software)

**Status:** Not yet available. No export sample obtained yet — blocked on SD-6 (UbiSim spike: what can we export?).

**Expected/placeholder fields** (to confirm once access exists): session date, VR scenario/module used, learner identifier or count, session duration, completion/performance data if available.

## 5. Summary — readiness by source

| Source | Sample obtained? | Learner count? | Contact hours? | Activity/program type? |
| --- | --- | --- | --- | --- |
| Qualtrics (Sim Setup Info) | Yes | Yes (Number of Participants) | Yes, candidate field — needs definition confirmed | Partial (Department, Course Number) |
| Usage By Month (Bookings-sourced) | Yes | No | Yes (aggregate, monthly only) | No |
| Bookings (live/API) | No | Unknown | Unknown | Unknown |
| UbiSim | No | Unknown | Unknown | Unknown |
