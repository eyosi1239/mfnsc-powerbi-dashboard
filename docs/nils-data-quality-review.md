# Nils Data Quality Review (SD-21 Scope)

---

## Qualtrics

**Total rows:** 61

### Unique learners

Unique learners cannot be determined from Qualtrics alone. Qualtrics can only assess total participant count across all sessions.

### Activity types (list + counts)

Activity types cannot be determined from within Qualtrics.

### Contact hours (total + anomalies)

- **Total contact hours:** 104 hours
- **Anomalies:** No duration anomalies found.

### Null rates by field

| Field | Nulls | Null Rate | Notes |
|---|---|---|---|
| Enter the date of the simulation | 2 | 0% | Fully populated |
| Simulation Branch | 0 | 0% | Fully populated |
| Operator/Sim Tech (Selected Choice) | 0 | 0% | Fully populated |
| Operator/Sim Tech (Other – Text) | 61 | 100% | Expected; "Other" never selected |
| Start time of pre-brief/session | 0 | 0% | Fully populated |
| Scheduled total length (hours) | 0 | 0% | All sessions have valid durations |
| Recording Name / Patient Name | 0 | 0% | Fully populated |
| Simulation Room Number | 0 | 0% | Fully populated |
| Manikin Used | 0 | 0% | Fully populated |
| Number of Participants | 0 | 0% | Fully populated |
| Was there a simulated participant? | 0 | 0% | Fully populated |
| Name(s) of simulated participant | 57 | 93.4% | Expected; only used in Home Health & Dietetics |
| Number of simulated participants | 57 | 93.4% | Expected |
| Department (Selected Choice) | 0 | 0% | Fully populated |
| Nursing Course Number (Selected Choice) | 0 | 0% | Fully populated |
| Athletic Training Cases (Selected Choice) | 53 | 86.9% | Expected; only AT sessions use this |
| Athletic Training Casefs (Other – Text) | 61 | 100% | Expected |
| Speech Cases (Selected Choice) | 61 | 100% | Not used |
| Learner Types (Selected Choice) | 61 | 100% | Not used |
| Workforce Partner (Selected Choice) | 61 | 100% | Not used |
| Funding Source (Selected Choice) | 61 | 100% | Not used |
| Funding Source (all text variants) | 61 | 100% | Not used |

### Notes

- Some fields move columns depending on the Excel sheet, but column and field titles are consistent, so it shouldn't be an issue.

---

## Bookings

**Total rows:** 4,074 (13 columns; no exact duplicate rows)

### Unique learners

- **144 unique learners** (Role = Learner; 3,991 rows).
- **148 unique accounts** in total. The other 4 are non-learner:
  - Megan Dohm (Administrator, 39 rows)
  - Erica Mathis (Administrator, 31 rows)
  - "simulation mnsu" (Administrator, 2 rows)
  - Asutosh Basnet (Trainer, 11 rows)
- Name-to-email is 1:1 (no name with multiple emails or the reverse).
- All emails are @mnsu.edu.
- Learners per month are roughly 50–140.
- Cohort 1227 accounts for 67 of the 144 learners.

### Activity types

38 distinct scenario names as recorded; roughly 33 after merging naming variants (below).

**Top counts (raw):**

| Scenario | Rows |
|---|---:|
| Morgan Therin – Alzheimer's: Safe Medication Administration | 416 |
| Eloise Jennings – Type II Diabetes: Safe Medication Administration | 410 |
| Meredith Williams – Coronary Artery Disease: Assessment | 332 |
| Angela Harrison – Depression | 329 |
| Brandon Daniels – Anxiety | 283 |
| Angel Velazquez – Mental Status Exam | 198 |
| Mota Perez-Medina – Room of Errors | 191 |
| Marie Jackson – Angina | 187 |
| Hospital Room Orientation | 185 |
| Stacey Jones – Post-op Pain Management | 183 |
| Stacey Jones – Postoperative Pain Management | 168 |
| Skills Orientation | 166 |
| Hana Kamiya-Johnson – Preterm Labor | 163 |
| Laura Lewis – Management of the First Stage of Labor | 160 |
| Geraldine Larson – Anemia: Blood Transfusion | 157 |
| Medication Administration Orientation | 151 |
| MSU Joan Rodgers – Type II Diabetes Management | 143 |
| Obstetrics Hospital Room Orientation | 100 |
| Blood Administration Orientation | 96 |

Plus 19 low-volume scenarios (1–12 rows each), mostly Tutorial/orientation items and one-off cases from March 2024 that were run by admin accounts.

**Naming variants that should be merged before reporting:**

- "Stacey Jones - Post-op Pain Management" and "Stacey Jones - Postoperative Pain Management" (351 combined; the second has a double space)
- "MSU Joan Rodgers - Type II Diabetes Management" and "Joan Rodgers - Type II Diabetes Management" (152 combined)
- "Hospital Room Orientation" and "Tutorial - Hospital Room Orientation"; the same pattern for "Infant Hospital Room Orientation" and "Blood Administration Orientation"/"Tutorial"

### Contact hours

**Total:** 903.9 hours across all rows

| Group | Hours |
|---|---:|
| Learners | 882.8 |
| Administrators | 18.7 |
| Trainer | 2.4 |

> **Caution:** Many rows are the same session logged once per participant. 3,220 rows share an identical scenario + timestamp + duration with another user. Among learner rows, that's 2,388 distinct session instances, or about 524.3 clock hours. So 882.8 is learner-hours (seat time), not room time. Decide which one the report needs.

- Duration format is clean (all H:MM:SS, none zero or blank).
- Median is 12.6 min and mean is 13.3 min.

**Anomalies:**

- **Very short:** 105 rows under 60 seconds (101 learners) and 383 rows under 5 minutes (356 learners). These are likely abandoned or accidental launches.
- **Very long:** 4 rows over 1 hour. Three are admin rows (2:35:05, 1:46:06, 1:28:40) and one is a learner (1:01:07). Only 7 learner rows exceed 45 minutes.

### Null rates

| Field | Nulls | Null Rate | Notes |
|---|---:|---:|---|
| User, Role, Email, Scenario | 0 | 0% | Fully populated |
| Critical Actions, Performance Gaps | 0 | 0% | Fully populated; 286 rows have both = 0 |
| Quiz Score | 0 | 0% | Populated, but 2,648 rows (65%) read "0%", which is probably "no quiz" rather than a real score |
| Date, Duration | 0 | 0% | All dates parse; all durations valid |
| Attempt | 0 | 0% | Populated, but unreliable (see Notes) |
| Campus | 4,074 | 100% | Column is entirely empty |
| Cohort | 3,814 | 93.6% | Only 260 rows have a value, all "1227" |
| Facilitator | 3,298 | 81.0% | Not blank: "-" is used as the placeholder |

### Notes

- **Date range:** 3/11/2024 to 9/11/2026.
  - The 37 rows from March 2024 and 2 from July 2025 are all admin test/tutorial activity and predate the real usage, which starts around September 2025. Suggest excluding them from reporting.
  - No activity in December 2025 or May–July 2026, which likely matches the academic calendar, but worth confirming.
- **Attempt numbers can't be trusted.**
  - 344 user + scenario + attempt combinations repeat (617 duplicate rows by that key).
  - In 355 of 1,916 user/scenario pairs, the row count doesn't match the highest attempt number.
  - 15 rows repeat the same user + scenario + minute, e.g. Anna Haberman on 2/18/2026 with 0:00:15 and 0:15:07.
- **Facilitator** equals the learner in 435 rows, which looks like group sessions where a peer's name is logged. Combined with the 81% "-", facilitator isn't reliable for staffing analysis.
- **Campus** is empty and **Cohort** is nearly empty, so campus- or cohort-level reporting isn't possible from this file.
- **Possible identity mismatch:** "Jacob Hoffer" is tied to greg.hoffer@mnsu.edu. Email capitalization also varies (e.g. Samuel.Huber@mnsu.edu), but there are no case-only duplicates.
- **Test/admin accounts:** "simulation mnsu" and the two admin accounts should be filtered from learner metrics.