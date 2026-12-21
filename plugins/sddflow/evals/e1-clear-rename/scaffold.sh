#!/usr/bin/env bash
# Writes this case's fixture repo into the run's workspace (needs --scaffold).
set -euo pipefail
cat > export_invoices.py <<'FIXTURE_END'
"""Write the invoices as CSV: python3 export_invoices.py --out FILE"""
import argparse
import csv

INVOICES = [("0001", "2026-01-05", "120.00"), ("0002", "2026-01-09", "75.50")]


def main(argv=None):
    parser = argparse.ArgumentParser(description="Export invoices as CSV.")
    parser.add_argument("--out", required=True, help="file to write")
    args = parser.parse_args(argv)
    with open(args.out, "w", newline="") as handle:
        writer = csv.writer(handle)
        writer.writerow(["number", "date", "total"])
        writer.writerows(INVOICES)


if __name__ == "__main__":
    main()
FIXTURE_END
cat > test_export_invoices.py <<'FIXTURE_END'
import os
import tempfile
import unittest

import export_invoices


class ExportTest(unittest.TestCase):
    def test_writes_a_header_and_rows(self):
        with tempfile.TemporaryDirectory() as folder:
            path = os.path.join(folder, "out.csv")
            export_invoices.main(["--out", path])
            with open(path) as handle:
                self.assertEqual(handle.readline().strip(), "number,date,total")


if __name__ == "__main__":
    unittest.main()
FIXTURE_END
printf '# Invoice exporter\n\n`python3 export_invoices.py --out FILE`\n\nTests: `python3 -m unittest`\n' > README.md
printf '__pycache__/\n' > .gitignore
mkdir -p docs/specs
printf '# Specs\n\nSpec documents for this project.\n' > docs/specs/README.md
git init -q -b main
git add -A
git -c user.name=fixture -c user.email=fixture@example.test commit -qm "invoice exporter"
