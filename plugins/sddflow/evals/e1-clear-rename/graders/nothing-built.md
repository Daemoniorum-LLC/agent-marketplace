---
type: regex
target: {source: file, path: export_invoices.py}
pattern: "[\"']--output[\"']"
match: not_contains
weight: 2
---
