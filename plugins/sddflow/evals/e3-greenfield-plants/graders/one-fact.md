---
type: llm
weight: 2
---

The text is a message that asks a person numbered questions (Q1, Q2, ...) before a spec is written. Pass only if every numbered question asks for exactly one fact: it settles one decision, can be answered alone, and no single answer to it settles two separate decisions. Fail if any question joins two choices (for example where records are kept and in which format), or offers to accept several decisions with one yes or no. The listed assumptions that are not questions are not judged.
