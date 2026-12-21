---
name: triage-seeded-threshold-bug
tags: [devflow]
runs: 1
max_turns: 15
allowed_tools: [Read, Glob, Grep, Skill]
---

/devflow:triage Customer report: "My order came to exactly $100.00 and I did not get the 10% discount the site promises for orders of $100 or more. An order of $150 did get it." The shop code is in this directory (cart.js).
