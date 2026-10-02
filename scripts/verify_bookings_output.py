"""Profile Bookings TSVs and optionally compare a saved Excel query output.

No source identifiers are printed or written. XLSX comparison requires openpyxl.
"""

import argparse
from collections import Counter
import csv
from datetime import datetime
from pathlib import Path
import re


ROOT = Path(__file__).resolve().parents[1]
SERVICES = {
    'VR: 1st Semester Scenarios': (1, 'VR Simulation – 1st Semester'),
    'VR: 2nd Semester Scenarios': (2, 'VR Simulation – 2nd Semester'),
    'VR: 3rd Semester Scenarios - Clinical Replacement': (3, 'VR Simulation – 3rd Semester'),
    'Sim Center Scavenger Hunt': (10, 'Orientation'),
    'Open Lab w/Grace': (11, 'Open Lab / Practice'),
    'IV ARM PRACTICE SESSION (SIGN UP WITH PARTNER)': (11, 'Open Lab / Practice'),
    'Athletic Training - Virtual Visit Simulation': (12, 'Virtual Visit Simulation'),
    'Reverse Simulation Recordings': (13, 'Reverse Simulation'),
    'DISASTER SIM': (14, 'Disaster Simulation'),
    'MLK - Center Closed': (90, 'Administrative Block'),
    'Spring Btreak': (90, 'Administrative Block'),
    'Time off': (90, 'Administrative Block'),
}
for label in (
    'NURS 313 - Diabetes Competency', 'NURS 313 - Respiratory Competency',
    'NURS 313 - Med Admin Competency Check', 'NURS 313 - Assessment Competency Checks',
    'NURS 357 - Enteral Testout', '357 PP/Foley Competency Eval - SIGN UP IN PAIRS!',
    'IV MED ADMIN - 2nd SEMESTER TEST OUTS',
):
    SERVICES[label] = (7, 'Skills Competency Check')
for course in (317, 357):
    SERVICES[f'NURS {course} Final Performance Evaluation'] = (8, 'Final Performance Evaluation')
for label in (
    'NURS 317 Final Retest - Med Admin ONLY', 'NURS 317 Final Retest - Assessment ONLY',
    'NURS 313 - Diabetes Retest', 'NURS313 - Med Admin Retest',
    'NURS 357 Foley/PP Retest', 'NURS 313 - Respiratory Retest',
):
    SERVICES[label] = (9, 'Skills Retest')


def normalized(value):
    return value.strip() or None


def reference_rows(folder, refresh):
    result = []
    ordinals = Counter()
    booking_files = {}
    schemas = set()
    file_counts = Counter()
    for path in sorted(folder.rglob('*.tsv')):
        if not path.name.lower().startswith('bookingsreportingdata'):
            continue
        with path.open(encoding='utf-8-sig', newline='') as stream:
            reader = csv.DictReader(stream, delimiter='\t')
            schemas.add(tuple(reader.fieldnames))
            for row_number, raw in enumerate(reader, 1):
                file_counts[path.name] += 1
                booking = raw['Booking Id']
                assert booking, 'Blank Booking Id'
                previous = booking_files.setdefault(booking, path.name)
                assert previous == path.name, 'Overlapping booking IDs between exports'
                ordinals[booking] += 1
                parts = [' '.join(part.split()) for part in raw['Service'].split(' - ')]
                customer = ' '.join(raw['Customer Name'].split())
                has_name = len(parts) > 1 and bool(customer) and parts[-1].casefold() == customer.casefold()
                student = parts.pop() if has_name else None
                label = ' - '.join(parts)
                if label.startswith('TEST '):
                    service_key, activity_type = 91, 'Test Booking'
                else:
                    assert label in SERVICES, 'Unexpected service label; update reference mapping'
                    service_key, activity_type = SERVICES[label]
                course_match = re.match(r'(?:NURS\s*|(?=357 PP/Foley))(\d{3})', parts[0])
                course = 'NURS ' + course_match[1] if course_match else None
                tokens = [token.strip() for token in raw['Staff Name'].split(',') if token.strip()]
                resources = list(dict.fromkeys(token.upper() for token in tokens if re.fullmatch(r'(VALT|VRHEADSET)#\d+', token, re.I)))
                humans = [token for token in tokens if not re.fullmatch(r'(VALT|VRHEADSET)#\d+', token, re.I)]
                assert len(humans) % 2 == 0, 'Unpaired facilitator token'
                facilitators = list(dict.fromkeys(', '.join(humans[i:i+2]) for i in range(0, len(humans), 2)))
                session = datetime.strptime(raw['Date Time'], '%m/%d/%Y %I:%M %p')
                minutes = int(raw['Duration (mins.)'])
                is_vr = 'VR:' in label.upper() or any(token.startswith('VRHEADSET#') for token in resources)
                is_future = session > refresh
                detail = normalized(' - '.join(parts[1:]))
                source_id = f'{booking}|{ordinals[booking]}'
                result.append({
                    'ActivityId': 'Bookings|' + source_id, 'SourceSystem': 'Bookings',
                    'SourceRecordId': source_id, 'DateKey': session.strftime('%Y%m%d'),
                    'SessionDate': session.date(), 'SessionDateTime': session,
                    'ServiceKey': service_key, 'ActivityType': activity_type, 'ServiceDetail': detail,
                    'Program': 'Nursing – Undergraduate (PLP)' if course or service_key in (1, 2, 3) or parts[0] == 'IV MED ADMIN'
                        else 'Athletic Training' if service_key == 12 else 'Unassigned',
                    'CourseNumber': course, 'ParticipantCount': 1, 'DurationHours': minutes / 60,
                    'IsLearner': True, 'IsFuture': is_future,
                    'CountsTowardMetrics': not is_vr and not is_future and service_key not in (14, 90, 91) and minutes >= 0,
                    'IsVR': is_vr, 'IsTestingSession': service_key in (7, 8, 9),
                    'IsAdministrativeBlock': service_key == 90, 'IsTestBooking': service_key == 91,
                    'AttemptNumber': None, 'BookingId': booking,
                    'LearnerName': normalized(raw['Customer Name']), 'LearnerEmail': normalized(raw['Customer Email']),
                    'StudentName': student, 'ActivityName': parts[0], 'ActivitySubType': detail,
                    'FacilitatorNames': normalized('; '.join(facilitators)),
                    'EquipmentResourceNames': normalized('; '.join(resources)),
                    'LocationCode': normalized(raw['Location']), 'BookingEventType': normalized(raw['Event Type']),
                    'SourceFile': path.name, 'SourceRowNumber': row_number, 'AttendeeOrdinal': ordinals[booking],
                })
    assert len(schemas) == 1, 'Exports have different schemas or no exports were found'
    assert len({row['ActivityId'] for row in result}) == len(result), 'Activity IDs are not unique'
    print('Source rows by file:', dict(file_counts))
    return result


def compare_workbook(path, expected):
    import openpyxl
    workbook = openpyxl.load_workbook(path, read_only=True, data_only=True)
    try:
        matches = []
        for sheet in workbook:
            iterator = iter(sheet.values)
            headers = next(iterator, ())
            if 'IsVR' in headers and 'SourceRecordId' in headers:
                matches.append((headers, list(iterator)))
        assert len(matches) == 1, 'Expected exactly one Bookings output sheet'
        headers, values = matches[0]
        assert list(headers) == list(expected[0]), 'Column names/order differ from expected output'
        actual = [dict(zip(headers, row)) for row in values if any(value is not None for value in row)]
        for row in actual:
            if isinstance(row['SessionDate'], datetime):
                row['SessionDate'] = row['SessionDate'].date()
        def signature(row):
            return tuple(round(row[column], 10) if column == 'DurationHours' and row[column] is not None
                         else row[column] for column in headers)
        exp, act = Counter(map(signature, expected)), Counter(map(signature, actual))
        missing, changed = sum((exp-act).values()), sum((act-exp).values())
        print(f'Workbook rows: {len(actual)}; missing rows: {missing}; unexpected/changed rows: {changed}')
        assert exp == act, 'Workbook differs from expected source transformations'
        print('Every output row and column matches the source reference (duration rounded to 10 decimal places).')
        verify_helpers(workbook, expected)
    finally:
        workbook.close()


def verify_helpers(workbook, expected):
    failures = []
    for list_column, item_column, bridge_name, dimension_name in (
        ('FacilitatorNames', 'FacilitatorName', 'BookingsActivityFacilitators', 'DimFacilitator'),
        ('EquipmentResourceNames', 'EquipmentResourceName', 'BookingsActivityResources', 'DimEquipmentResource'),
    ):
        pairs = {(row['ActivityId'], item) for row in expected
                 for item in (row[list_column] or '').split('; ') if item}
        checks = ((bridge_name, ('ActivityId', item_column), pairs),
                  (dimension_name, (item_column,), {(item,) for _, item in pairs}))
        for name, headers, reference in checks:
            if name not in workbook.sheetnames:
                print(f'{name}: not loaded (optional helper query)')
                continue
            iterator = iter(workbook[name].values)
            assert tuple(next(iterator)) == headers, f'{name}: unexpected columns'
            # Blank bridge or dimension entries must be detected, not skipped.
            rows = list(iterator)
            expected_rows, actual_rows = Counter(reference), Counter(rows)
            missing = sum((expected_rows - actual_rows).values())
            extra = sum((actual_rows - expected_rows).values())
            print(f'{name}: {len(rows)} rows; expected {len(reference)}; missing {missing}; extra/changed {extra}')
            if expected_rows != actual_rows:
                failures.append(name)
    assert not failures, 'Helper output differs from source reference: ' + ', '.join(failures)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-folder', type=Path, default=ROOT / 'Sample source')
    parser.add_argument('--refresh', type=datetime.fromisoformat, default=datetime.now(), help='Local refresh time, e.g. 2026-10-01T12:00:00')
    parser.add_argument('--workbook', type=Path)
    args = parser.parse_args()
    expected = reference_rows(args.source_folder, args.refresh)
    counting = [row for row in expected if row['CountsTowardMetrics']]
    print('Total rows:', len(expected), '| columns:', len(expected[0]))
    print('Service counts:', dict(sorted(Counter(row['ServiceKey'] for row in expected).items())))
    print('VR rows:', sum(row['IsVR'] for row in expected))
    print('Headset-only VR rows:', sum(row['IsVR'] and 'VR:' not in row['ActivityName'].upper() for row in expected))
    print('Counting rows:', len(counting), '| contact hours:', round(sum(row['DurationHours'] for row in counting), 6))
    print('Metric totals by source file:', {name: sum(row['CountsTowardMetrics'] for row in expected if row['SourceFile'] == name) for name in sorted({row['SourceFile'] for row in expected})})
    print('Distinct facilitators:', len({person for row in expected for person in (row['FacilitatorNames'] or '').split('; ') if person}))
    print('Distinct resources:', len({item for row in expected for item in (row['EquipmentResourceNames'] or '').split('; ') if item}))
    if args.workbook:
        compare_workbook(args.workbook, expected)


if __name__ == '__main__':
    main()
