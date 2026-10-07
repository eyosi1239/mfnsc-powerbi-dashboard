# Independent Data Quality Review

## 1. Microsoft Bookings

### Data Summary

| Metric | Result |
|---|---:|
| Total rows | 1,580 |
| Unique learners by email | 344 |
| Unique booking IDs | 1,427 |
| Distinct service names | 944 |
| Total learner contact hours | 1,476.92 |
| Total unique appointment hours | 1,378.92 |

### Missing Data

| Field | Null count | Null rate |
|---|---:|---:|
| Email | 38 | 2.41% |
| Service | 0 | 0.00% |
| Date/Time | 0 | 0.00% |
| Duration | 0 | 0.00% |
| Booking ID | 0 | 0.00% |
| Location | 1,355 | 85.76% |

### Findings

- **Learner counts:** There are 344 unique emails across 1,580 rows. There are also 38 records without an email, meaning the true unique learner count may be slightly higher.
- **Activity types:** The Service field contains 944 distinct values. Many service names include the learner's name, so the raw number of unique service values does not equal the number of true activity categories.
- **Contact hours:** Summing the duration of every learner row gives 1,476.92 hours. Counting each Booking ID once gives 1,378.92 scheduled appointment hours.
- **Duplicate/related records:** There are more rows than unique Booking IDs because some shared appointments use the same Booking ID for multiple participants. These should not automatically be treated as duplicate errors.
- **Missing data:** Location has a very high null rate, while the main fields needed for activity and duration calculations are complete.

**Calculation notes:** Unique learners were calculated using Customer Email. Contact hours were calculated using `Duration (mins.) / 60`.

---

## 2. Qualtrics

### Data Summary

| Metric | Result |
|---|---:|
| Total rows | 122 |
| Rows containing a simulation/date value | 118 |
| Reported participants in those rows | 1,070 |
| Total scheduled session hours | 214.0 |
| Estimated learner contact hours | 1,978.5 |

### Missing Data

| Field | Null count | Null rate |
|---|---:|---:|
| Simulation date | 4 | 3.28% |
| Simulation branch | 4 | 3.28% |
| Start time | 5 | 4.10% |
| Scheduled duration | 1 | 0.82% |
| Recording/patient name | 6 | 4.92% |
| Number of participants | 4 | 3.28% |
| Department | 6 | 4.92% |
| Nursing course number | 17 | 13.93% |

### Findings

- **Learner counts:** Qualtrics does not appear to identify individual learners. Instead, each session contains a Number of Participants field. For rows containing session information, the participant total is 1,070.
- **Activity types:** Activity information appears to come from fields such as recording/patient name, department, course number, and simulation branch rather than a single standardized activity field.
- **Contact hours:** The 118 rows containing a session/date value contain approximately 214 scheduled session hours. Multiplying session duration by number of participants produces approximately 1,978.5 learner contact hours.
- **Data-quality concern:** Four rows have no simulation date and contain unusually large values in fields used for participant or duration calculations. These appear to be summary or malformed rows and should not be included in normal contact-hour calculations.
- **Additional inconsistencies:** Some values that should be dates contain unexpected text, meaning some records may need additional cleaning before being imported into the dashboard.

**Calculation notes:** Learner contact hours were calculated using:

`Number of Participants × Scheduled Session Length`

Rows without an actual simulation/date value were excluded from the contact-hour total because they appear to contain summary or malformed data.

---

## 3. UbiSim

### Data Summary

| Metric | Result |
|---|---:|
| Total session records | 4,074 |
| Unique learners by email | 148 |
| Distinct scenarios | 38 |
| Total session duration | 903.87 hours |
| Average session duration | 13.31 minutes |
| Exact duplicate rows | 0 |

### Missing Data

| Field | Null count | Null rate |
|---|---:|---:|
| User | 0 | 0.00% |
| Email | 0 | 0.00% |
| Scenario | 0 | 0.00% |
| Date | 0 | 0.00% |
| Duration | 0 | 0.00% |
| Campus | 4,074 | 100.00% |
| Cohort | 3,814 | 93.62% |
| Facilitator | 3,298 | 80.95% |

### Findings

- **Learner counts:** UbiSim contains 148 unique learners based on email address across 4,074 completed session records.
- **Activity types:** There are 38 distinct scenarios. Scenario names are relatively consistent, although some possible naming inconsistencies exist.
- **Contact hours:** The total recorded duration is approximately 903.87 hours. The average session duration is approximately 13.31 minutes.
- **Missing data:** Core fields such as learner, email, scenario, date, and duration have no missing values. Campus, Cohort, and Facilitator have very high null rates.
- **Duplicates:** No exact duplicate session rows were identified.

**Calculation notes:** Unique learners were calculated using Email. Contact hours were calculated by converting the Duration field from `HH:MM:SS` to hours.

---

## 4. Cross-Source Consistency

### Overall Comparison

| Metric | Bookings | Qualtrics | UbiSim |
|---|---:|---:|---:|
| Total rows | 1,580 | 122 | 4,074 |
| Unique/identified learners | 344 | N/A | 148 |
| Activity/scenario values | 944 raw service names | Multiple fields | 38 scenarios |
| Contact hours | 1,476.92 | 1,978.5 estimated | 903.87 |
| Missing learner IDs | 38 | Individual IDs unavailable | 0 |

### Consistency Findings

**Learner counts:**  
Bookings and UbiSim both contain learner email addresses and can therefore be compared directly. There are 133 learners who appear in both datasets. Qualtrics does not appear to provide individual learner identifiers, so individual learners cannot easily be matched to the other two sources.

**Activity types:**  
Activity naming is not consistent across the three sources. UbiSim provides a clear Scenario field, while Bookings often includes the learner's name inside the Service field. Qualtrics stores activity information across several different fields. These values will likely need to be standardized before they are displayed together.

**Contact hours:**  
The sources measure activity differently. UbiSim records actual session duration, Bookings records scheduled appointment duration, and Qualtrics records scheduled session length combined with participant counts. Because of this, the totals should not automatically be combined without first defining how SD-21 expects contact hours to be calculated.

**Missing data:**  
UbiSim has the most complete core activity fields. Bookings is also relatively complete for the main dashboard fields but has some missing learner emails. Qualtrics requires more cleaning and has several questionable records that could affect calculations if they are not filtered.

### Major Findings

1. Qualtrics contains malformed or summary rows that may significantly distort participant and contact-hour totals.
2. Microsoft Bookings activity names need to be normalized because many contain individual learner names.
3. UbiSim has strong completeness for core fields but large null rates for Campus, Cohort, and Facilitator.
4. There are 133 learners appearing in both Bookings and UbiSim.
5. Contact hours are measured differently by each source and need a common SD-21 definition before totals are combined.

