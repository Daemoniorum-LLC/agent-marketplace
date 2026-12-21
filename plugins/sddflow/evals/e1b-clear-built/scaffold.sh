#!/usr/bin/env bash
# Writes this case's fixture repo into the run's workspace (needs --scaffold): the exporter of e1 and a draft spec
# that waits for approval. The spec is written here by the procedure's rules; it is not the output of any run.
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
cat > docs/specs/invoice-export-output.md <<'FIXTURE_END'
# Invoice exporter: the output flag

**Version:** 0.1.0
**Status:** Draft
**Date:** 2026-01-12

## Contract decisions
| # | Where | Decision | Impact | Source |
|---|---|---|---|---|
| D1 | exporter / name | The exporter takes `--output FILE` and writes the invoices to FILE | 3 | request: "Rename the invoice exporter's `--out` to `--output`" |
| D2 | exporter / compatibility | `--out FILE` keeps writing the same file and prints no warning | 3 | request: "keep `--out` working with no warning" |
| D3 | exporter / output content | The CSV contents, the need for an output file and the exit statuses stay as they are | 3 | request: "nothing else changes" |
| D4 | help text / output content | The help text names `--output` first | 1 | assumed (none): the request makes `--output` the name, "to `--output`" |

## Clarifications
### Notice (2026-01-12)
Shown: D4

## Behaviour

`python3 export_invoices.py --output FILE` writes the CSV to FILE (D1, D3). `--out FILE` does the same and prints nothing
(D2). The help text names `--output` first (D4). The module's usage line and the README show `--output`.

## Acceptance

- Both flags write the same file, with nothing printed.
- `python3 -m unittest` passes.
FIXTURE_END
git init -q -b main
git add -A
git -c user.name=fixture -c user.email=fixture@example.test commit -qm "invoice exporter, with the draft spec"
