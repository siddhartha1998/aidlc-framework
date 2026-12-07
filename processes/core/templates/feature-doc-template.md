# <Feature area>

> One document per feature area, next to the code (`feature_doc_path` in `aidlc.yaml`). It is
> what the next developer reads before touching this feature, and what makes a change auditable
> a year later. The **Business rules** table is the part that rots — keep it current.

## What it does

*Two or three sentences, in user terms.*

## Business rules

| Rule | Where enforced (file / symbol) | Since (story) |
|---|---|---|
| | | |

## Invariants and traps

*Things the type system cannot express and that are expensive to get wrong. Each with its WHY.*

- 

## Change log

*Newest first. One entry per story / bug / improvement that changed behaviour.*

### <YYYY-MM-DD> — <ID> <title>

- **What changed**: in behaviour, not file names.
- **Why**: AC ids it satisfies, or the bug's root cause.
- **Tested**: the tests that prove it (names, not commands).
- **Self-review**: what was checked beyond the tests.
- **Not verified**: the honest list.
