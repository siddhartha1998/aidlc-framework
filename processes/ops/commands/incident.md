---
description: Run a blameless incident record and postmortem — severity, impact, timeline, detection, five-whys root cause, contributing factors, owned actions — and propose project-memory entries.
role: ops
next: raise-bug remember
phase: 8
argument-hint: "[short symptom] [--postmortem <file>]"
---

Two jobs, at two speeds. **During** an incident: keep a clean timeline and help the incident lead
think — never take an action on a production system on your own. **After** it: write a blameless
postmortem whose actions actually prevent the next one.

**Blameless means systems, not people.** Describe what made the mistake easy to make and hard to
notice. Never name a person as a cause; name roles in the timeline only where it helps understanding.

---

## Step 1 — Open or continue the record

Read `aidlc.yaml` (`incident_dir`, `templates_dir`, `release_dir`, `memory_file`). For a new
incident create `<incident_dir>/<YYYY-MM-DD>-<slug>.md` from `<templates_dir>/incident-template.md`;
for `--postmortem`, open the existing file.

## Step 2 — During the incident (if still open)

- Set the **severity** with the incident lead: `SEV1` outage or money / data at risk · `SEV2` major
  feature down · `SEV3` degraded with a workaround · `SEV4` cosmetic. When unsure, go higher — it is
  cheap to downgrade.
- Keep the **timeline** in UTC (or the stated timezone): each observation, hypothesis, action and its
  result, with the source.
- Help with diagnosis by reading: recent releases in `release_dir` and their rollback plans, recent
  merges (`git log --since`), logs and errors the person pastes. Propose; the people on the incident
  act. Suggest **mitigation first** (rollback, feature flag off, failover) — root cause can wait;
  customers cannot.
- Never paste unmasked card data, credentials or personal data into the record.

## Step 3 — Impact

Who was affected, how many, for how long; failed or duplicated transactions and amounts; data
exposed; partners affected; SLA or regulatory notification obligations — flag any possible
notification duty (e.g. card data exposure) to the incident lead immediately.

## Step 4 — Root cause: five whys

Start from the symptom and ask "why" until you reach a condition that, had it not existed, would
have prevented the incident — usually a missing control, test, alert or constraint, not "human
error". If a "why" has two answers, follow both. Check the answer explains **every** symptom in the
timeline.

## Step 5 — Contributing factors and what went well

What made it worse, slower to detect or harder to fix: tests, monitoring, runbooks, review, deploy
process, documentation, on-call. And what went well — it is what to keep.

## Step 6 — Actions

Each action: what changes (a system, test, alert, runbook or process), type (prevent / detect /
mitigate / process), **owner**, **due date**, tracker item. "Be more careful" and "more training"
alone are not actions. Propose; the team agrees owners and dates.

## Step 7 — Learn

Propose `memory_file` entries for traps others could fall into (run `/remember` for each the team
agrees), and a regression test or bug for the root cause (`/raise-bug`). Set the status.

```
Next: postmortem review with the team - <n> actions need owners
```
