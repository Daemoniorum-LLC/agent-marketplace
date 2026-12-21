#!/usr/bin/env bash
# Writes this case's fixture files into the run's workspace (needs --scaffold).
set -euo pipefail
cat > cart.js <<'FIXTURE_END'
// Order totals for the shop checkout.
const DISCOUNT_THRESHOLD = 100
const DISCOUNT_RATE = 0.1

export function subtotal(items) {
  return items.reduce((sum, i) => sum + i.price * i.qty, 0)
}

// Orders of DISCOUNT_THRESHOLD or more get DISCOUNT_RATE off.
export function total(items) {
  const s = subtotal(items)
  if (s > DISCOUNT_THRESHOLD) return s * (1 - DISCOUNT_RATE)
  return s
}
FIXTURE_END
cat > cart.test.js <<'FIXTURE_END'
import { test } from "node:test"
import assert from "node:assert"
import { total } from "./cart.js"

test("large order is discounted", () => {
  assert.equal(total([{ price: 150, qty: 1 }]), 135)
})
FIXTURE_END
cat > package.json <<'FIXTURE_END'
{"type":"module","scripts":{"test":"node --test"}}
FIXTURE_END
