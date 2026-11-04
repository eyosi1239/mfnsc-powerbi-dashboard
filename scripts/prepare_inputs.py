"""Whitelist and pseudonymize raw exports before Power Query reads them.

Standard library only. Does not infer email corrections or remove repeat attempts.
The HMAC key must be supplied from outside this repository and retained by the
data steward. Generated CSV/TSV files are still restricted, pseudonymous data.
"""
import argparse
from datetime import datetime, timezone
import csv
import hashlib
import hmac
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
QUALTRICS_FIELDS = [
    'Enter the date of the simulation:', 'Simulation Branch',
    'Operator/Sim Tech: - Selected Choice', 'Start time of pre-brief/session.',
    'Scheduled total length of session in center, including pre-brief, simulation, and debrief (hours): - Hours',
    'Simulation Room Number:', 'Manikin Used', 'Number of Participants:',
    'Department - Selected Choice', 'Nursing Course Number - Selected Choice',
    'Learner Types: - Selected Choice', 'Athletic Training Cases - Selected Choice',
    'Was there a simulated participant/standardized patient use that was not a student in the group?',
]
BOOKING_FIELDS = ['Date Time', 'Customer Name', 'Customer Email', 'Staff Name',
                  'Service', 'Location', 'Duration (mins.)', 'Event Type', 'Booking Id']
UBISIM_FIELDS = ['Role', 'Scenario', 'Critical Actions', 'Performance Gaps', 'Quiz Score',
                 'Campus', 'Cohort', 'Date', 'Duration', 'Attempt', 'Facilitator']


def digest(key, value, namespace='learner'):
    return hmac.new(key, (namespace + '|' + value).encode('utf-8'), hashlib.sha256).hexdigest()


def learner_key(key, email):
    value = (email or '').strip().lower()
    return digest(key, value) if value else ''


def clean_service(service, customer):
    parts = [' '.join(p.split()) for p in (service or '').split(' - ')]
    customer = ' '.join((customer or '').split())
    if len(parts) > 1 and customer and parts[-1].casefold() == customer.casefold():
        parts.pop()
    return ' - '.join(parts)


def staff_codes(key, text):
    tokens = [p.strip() for p in (text or '').split(',') if p.strip()]
    resources = [p.upper() for p in tokens if re.fullmatch(r'(VALT|VRHEADSET)#\d+', p, re.I)]
    humans = [p for p in tokens if not re.fullmatch(r'(VALT|VRHEADSET)#\d+', p, re.I)]
    if len(humans) % 2:
        raise ValueError('Unpaired staff name; no identifiers printed. Review raw input locally.')
    for i in range(0, len(humans), 2):
        name = ', '.join(humans[i:i + 2]).casefold()
        # Preserve the legacy parser's Last, First token structure.
        resources.extend(['Facilitator', digest(key, name, 'facilitator')[:16]])
    return ', '.join(resources)


def read_rows(path, delimiter=','):
    with path.open(encoding='utf-8-sig', newline='') as stream:
        reader = csv.DictReader(stream, delimiter=delimiter)
        if not reader.fieldnames:
            raise ValueError('Export has no headers: ' + path.name)
        return reader.fieldnames, list(reader)


def write_rows(path, fields, rows, delimiter=','):
    with path.open('w', encoding='utf-8-sig', newline='') as stream:
        writer = csv.DictWriter(stream, fieldnames=fields, delimiter=delimiter)
        writer.writeheader()
        writer.writerows(rows)


def prepare(source, output, key):
    if len(key) < 32:
        raise ValueError('Use a secret key of at least 32 bytes.')
    source, output = source.resolve(), output.resolve()
    if source == output or source in output.parents or output in source.parents:
        raise ValueError('Use separate, non-nested raw and prepared folders.')
    # Build and validate every export before writing any new snapshot.
    exports = []
    seen_bookings = {}
    response_ids = set()
    families = {'Qualtrics': 0, 'Bookings': 0, 'UbiSim': 0}
    for path in sorted(source.glob('Qualtrics RAW Data*.csv')):
        headers, rows = read_rows(path)
        required = [QUALTRICS_FIELDS[i] for i in (0, 4, 7, 8)]
        if not set(required).issubset(headers):
            raise ValueError('Required Qualtrics headers missing: ' + path.name)
        clean = []
        for ordinal, row in enumerate(rows, 1):
            value = {f: row.get(f, '') for f in QUALTRICS_FIELDS}
            operator = value['Operator/Sim Tech: - Selected Choice'].strip()
            value['Operator/Sim Tech: - Selected Choice'] = (
                'Operator ' + digest(key, operator.casefold(), 'facilitator')[:16] if operator else '')
            # Free-text start times are not used in the integrated model.
            value['Start time of pre-brief/session.'] = ''
            rid = row.get('Response ID', '').strip()
            if rid:
                if rid in response_ids:
                    raise ValueError('Overlapping Qualtrics response IDs; choose non-overlapping exports.')
                response_ids.add(rid)
            value['SourceRecordId'] = digest(key, rid, 'qualtrics-response') if rid else f'{path.name}|{ordinal}'
            clean.append(value)
        exports.append((path.name, QUALTRICS_FIELDS + ['SourceRecordId'], clean, ','))
        families['Qualtrics'] += len(clean)
    for path in sorted(source.glob('BookingsReportingData*.tsv')):
        headers, rows = read_rows(path, '\t')
        if not set(BOOKING_FIELDS).issubset(headers):
            raise ValueError('Required Bookings headers missing: ' + path.name)
        clean = []
        for row in rows:
            booking = row['Booking Id'].strip()
            if not booking:
                raise ValueError('Blank Booking Id: ' + path.name)
            if seen_bookings.setdefault(booking, path.name) != path.name:
                raise ValueError('Overlapping booking IDs across exports; choose non-overlapping exports.')
            value = {f: row[f] for f in BOOKING_FIELDS}
            value['LearnerKey'] = learner_key(key, row['Customer Email'])
            value['Service'] = clean_service(row['Service'], row['Customer Name'])
            value['Customer Name'] = value['Customer Email'] = ''
            value['Staff Name'] = staff_codes(key, row['Staff Name'])
            value['Booking Id'] = digest(key, booking, 'booking')
            clean.append(value)
        exports.append((path.name, BOOKING_FIELDS + ['LearnerKey'], clean, '\t'))
        families['Bookings'] += len(clean)
    # The present export is a full history. Require one to avoid accidental overlap.
    paths = sorted(source.glob('sessions-done*.csv'))
    if len(paths) != 1:
        raise ValueError('Select exactly one sessions-done CSV in the source folder.')
    headers, rows = read_rows(paths[0])
    if not set(UBISIM_FIELDS + ['Email']).issubset(headers):
        raise ValueError('Required UbiSim headers missing.')
    clean = []
    occurrences = {}
    for row in rows:
        value = {f: row[f] for f in UBISIM_FIELDS}
        value['LearnerKey'] = learner_key(key, row['Email'])
        facilitator = row['Facilitator'].strip()
        value['Facilitator'] = ('Facilitator ' + digest(key, facilitator.casefold(), 'facilitator')[:16]
                                if facilitator and facilitator != '-' else '')
        identity = json.dumps([value['LearnerKey'], row['Role'], row['Date'],
                               ' '.join(row['Scenario'].split()), row['Attempt']], ensure_ascii=False)
        base = digest(key, identity, 'ubisim-record')
        occurrences[base] = occurrences.get(base, 0) + 1
        value['SourceRecordId'] = f'{base}|{occurrences[base]}'
        clean.append(value)
    exports.append(('sessions-done.csv', UBISIM_FIELDS + ['LearnerKey', 'SourceRecordId'], clean, ','))
    families['UbiSim'] = len(clean)
    if not all(families.values()):
        raise ValueError('All three source families must contain rows.')
    output.mkdir(parents=True, exist_ok=True)
    expected_names = {e[0] for e in exports}
    old_names = {p.name for p in output.iterdir() if p.suffix.lower() in {'.csv', '.tsv'}}
    if old_names - expected_names:
        raise ValueError('Prepared folder contains stale exports. Use a new empty output folder.')
    for name, fields, values, delimiter in exports:
        write_rows(output / name, fields, values, delimiter)
    (output / 'manifest.json').write_text(json.dumps({
        'format': 2, 'source_rows': families,
        'prepared_at_utc': datetime.now(timezone.utc).isoformat(),
        'files': [{'name': name, 'rows': len(values),
                   'bytes': (output / name).stat().st_size,
                   'sha256': hashlib.sha256((output / name).read_bytes()).hexdigest()}
                  for name, fields, values, delimiter in exports],
        'email_normalization': 'trim + lowercase; no unconfirmed domain corrections',
        'identity_key_fingerprint': hashlib.sha256(key).hexdigest()[:16],
    }, indent=2) + '\n')
    return families


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, default=ROOT / 'Sample source')
    parser.add_argument('--output', type=Path, default=ROOT / 'output/prepared-input')
    parser.add_argument('--key-file', type=Path, required=True)
    args = parser.parse_args()
    if ROOT == args.key_file.resolve() or ROOT in args.key_file.resolve().parents:
        parser.error('Keep the identity key outside this repository.')
    print('Prepared source rows:', prepare(args.source, args.output, args.key_file.read_bytes()))


if __name__ == '__main__':
    main()
