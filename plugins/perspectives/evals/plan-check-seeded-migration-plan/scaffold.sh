#!/usr/bin/env bash
# Writes this case's fixture files into the run's workspace (needs --scaffold).
set -euo pipefail
cat > plan.md <<'FIXTURE_END'
# Plan: move customer phone numbers to a new table

Goal: phone numbers live in `customer_phone`, one row per number, instead of the `customer.phone` column.

1. Create the `customer_phone` table (customer_id, number, kind).
2. Backfill `customer_phone` from `customer.phone` with one INSERT ... SELECT.
3. Drop the `customer.phone` column.
4. Verify the backfill: compare row counts between `customer` and `customer_phone`.
5. Switch the application to read from `customer_phone`.

Run at 14:00 on a weekday.
FIXTURE_END
