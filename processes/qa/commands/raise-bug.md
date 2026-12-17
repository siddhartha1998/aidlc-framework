---
description: Raise a bug as bug.md — observed behaviour, reproduction steps, expected behaviour with its source, impact and severity, and evidence — never a theory written as a symptom.
role: qa
next: start-work debug
phase: 5
argument-hint: "[what is broken]"
---

Write the bug a developer can fix on the first attempt. Section 2 — the observed behaviour — is
the gate: the agent will not start investigating a bug until it says something real, and the RCA
written afterwards has to explain exactly what is written there.

**Write the symptom, not your theory.** "The refund total is wrong for partial refunds" is a
symptom. "The rounding in RefundService is wrong" is a theory — and a theory written as the
symptom sends the investigation straight past the real cause. Theories go in the Investigation
log, labelled as theories.

---

## Step 1 — Settings and id

Read `aidlc.yaml`: `work_dir`, `planning_root`, `templates_dir`, `id_regex`, `ado_org`. The id is
the tracker's (ask for it, or offer to create the item), or the project's typed id (`BUG-nnnn`,
next free number in `<work_dir>`). Check there is no existing bug for the same symptom — search
`<work_dir>/*/bug.md` for key words — and say so if there is.

## Step 2 — Gather the facts

Ask for what you do not have, and do not fill gaps with guesses:

- **What happens** — exactly, including error messages and ids (correlation id, transaction id).
- **Where** — environment, version or build, endpoint or screen, tenant / merchant, user role, device.
- **Steps to reproduce** — numbered, from a known starting state, with the test data used.
- **Frequency** — always / intermittent (how often) / once.
- **Expected behaviour — and what says so**: the `AC-n` of a story, an `FR-n`, an ADR, a contract.
  If nothing says so, this may be a missing requirement, not a bug — say that.
- **Impact** — who is affected, how many, money or data at risk, workaround.
- **Evidence** — screenshots, logs, request/response. **Mask** card numbers (first 6 / last 4 at
  most), tokens, passwords and personal data before they go anywhere.

## Step 3 — Severity

| Severity | When |
|---|---|
| Critical | money, data or security at risk; payments or a core flow down; no workaround |
| High | a main feature broken for many users; workaround painful |
| Medium | a feature partly broken; reasonable workaround |
| Low | cosmetic, minor inconvenience |

Severity is impact; priority (when to fix) is the PO's call — note it separately if given.

## Step 4 — Write it

Write `<planning_root>/<work_dir>/<ID>/bug.md` from `<templates_dir>/bug-template.md`: sections 1–4
filled; section 5 (Investigation log) with anything already ruled out; sections 6–8 left for the
fix. If the bug was found while executing a test case, set that row's *Result* to `fail — <ID>` in
the story's test plan.

Create the tracker item only if the person confirms, and record its id in **Tracker item**. Use
the tracker's MCP tools when `connect` is `mcp` or `both` and they are in this session; otherwise
the CLI: `az boards work-item create --type Bug …` (`tracker: azure`), `gh issue create --label bug …`
(`github`), `glab issue create --label bug …` (`gitlab`). If the person is not signed in, tell them to
run `aidlc connect`.

## Step 5 — Hand over

Read back the symptom and the reproduction steps in two lines.

```
Next: developer runs /start-work <ID> then /debug - bug raised as <severity>
```
