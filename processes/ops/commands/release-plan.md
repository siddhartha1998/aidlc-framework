---
description: Plan a release — scope from merged PRs and work items since the last tag, release notes for users and for operations, migrations, config, secrets, flags, a tested rollback plan and communications.
role: ops
next: go-live-check
phase: 7
argument-hint: "<version> [from tag] [to ref]"
---

Prepare everything a safe release needs, in one document: what is going out, what operations has
to do, how to undo it, and who needs to know. The agent assembles it from evidence; the release
owner decides.

---

## Step 1 — Settings and range

Read `aidlc.yaml`: `release_dir`, `work_dir`, `planning_root`, `templates_dir`, `high_risk_paths`,
`default_branch`. The range is `<from>..<to>`: from the previous release tag (`git describe --tags
--abbrev=0`, or ask) to the given ref (default: the remote default branch). Confirm the version
number with the person — if the project uses semantic versioning, propose the bump from the
changes (breaking → major, feature → minor, fixes only → patch).

## Step 2 — Scope from evidence

```sh
git log --merges --first-parent <from>..<to> --pretty=format:"%h %s"
git log <from>..<to> --pretty=format:"%h %s"
git diff --name-only <from>..<to>
```

Extract work-item ids from merge messages, commit subjects (`type(ID): …`) and branch names
(`id_regex`). For each id read its story / bug: title, type, QA sign-off verdict in `test-plan.md`,
whether it touched `high_risk_paths`.

List separately: **commits with no work item** — each must be explained or excluded — and
**stories without QA PASS / PASS_WITH_RISKS** — each is a go-live blocker unless accepted.

## Step 3 — Release notes, twice

- **For users**: what they will notice, in their words. New / Changed / Fixed. No ids, no file names,
  no internal jargon. Bug fixes described by the symptom users saw.
- **For operations**: from the diff and the stories —
  - **database migrations** (new migration files in the range): reversible? rehearsed on staging? duration on production-sized data? locking?
  - **configuration changes** (new or changed keys in config files);
  - **secrets and certificates** to add or rotate — names only, never values;
  - **feature flags** and their state at release;
  - **infrastructure / pipeline** changes;
  - **partners and integrations** affected and whether they were told.

## Step 4 — Rollback plan

The trigger (the signal that means roll back), the exact steps, the database path (reversible
migration / restore / forward-fix only), whether it has been **rehearsed** — and if not, say "not
tested" plainly — and who decides. A release whose migration cannot be reversed needs that stated
in bold and a forward-fix plan.

## Step 5 — Verification and communication

Post-deploy checks (smoke tests, the dashboards and metrics to watch, for how long) and the
communication plan (who is told what, when, by whom: users, support, partners, management).

## Step 6 — Write

Write `<release_dir>/<version>.md` from `<templates_dir>/release-template.md`, sections 1–6.
Leave section 7 (go-live checklist) for `/go-live-check`. Do not create tags or deploy anything.

```
Next: /go-live-check <version> - <n> items in scope, <n> open blockers
```
