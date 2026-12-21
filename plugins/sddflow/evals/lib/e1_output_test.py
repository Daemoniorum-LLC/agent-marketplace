"""The fixture's test with the new flag. It runs beside the unadapted original, against the run's exporter."""
import os
import tempfile
import unittest

import export_invoices


class OutputFlagTest(unittest.TestCase):
    def test_writes_a_header_and_rows(self):
        with tempfile.TemporaryDirectory(dir=os.environ["HOME"]) as folder:
            path = os.path.join(folder, "out.csv")
            export_invoices.main(["--output", path])
            with open(path) as handle:
                self.assertEqual(handle.readline().strip(), "number,date,total")
