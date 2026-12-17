---
description: Threat-model a feature or change with STRIDE and the OWASP Top 10 — assets, trust boundaries, findings with severity and owners — mandatory before building in high_risk_paths.
role: arch
next: review-artifact review-design
phase: 2
argument-hint: "<story id | feature | path>"
---

Think like an attacker before the code exists, when a design change still costs a conversation.
Mandatory when the scope touches `high_risk_paths` from `aidlc.yaml`, or handles payments,
card data, credentials, cryptographic keys, personal data, authentication, authorisation or
tenant isolation. iMark builds payment systems: assume someone motivated is reading the design.

---

## Step 1 — Scope

Read `aidlc.yaml` (`planning_dir`, `templates_dir`, `high_risk_paths`, `adr_dir`). Establish the
scope: a story (read it), a feature (read its PRD requirements and feature doc), or a set of paths.
Read the relevant ADRs and the existing code at the boundaries. Output file:
`<planning_dir>/threat-model.md` for the system, or `<planning_root>/<work_dir>/<ID>/threat-model.md`
for one story.

## Step 2 — Assets

What is worth stealing, changing or breaking: card data (PAN, track data, PIN blocks), keys and
certificates, credentials and tokens, personal data, money movements and balances, audit logs,
tenant boundaries, availability of payment processing. Classify each.

## Step 3 — Sketch the system and its trust boundaries

Components, data flows, and every point where data crosses a trust boundary: internet → API,
API → database, service → service, service → partner / processor, device → host, tenant →
tenant, admin → system. A text diagram is enough. If you cannot draw the boundaries, the design is
not understood yet — say so.

## Step 4 — STRIDE per boundary

For each boundary and component, ask each question and write a row only where it applies:

- **Spoofing** — can someone pretend to be another user, service, device or tenant?
- **Tampering** — can data be changed in transit, at rest, or by replay?
- **Repudiation** — can someone deny an action because it was not logged or not attributable?
- **Information disclosure** — can data leak through responses, errors, logs, caches, timing?
- **Denial of service** — can someone exhaust a resource or lock out legitimate users?
- **Elevation of privilege** — can a user act beyond their role, scope or tenant?

For each: the existing control (with file / config evidence) and whether there is a gap.

## Step 5 — OWASP Top 10 sweep

Walk A01–A10 from the template. For each: applies or not, with evidence or the reason it does not.
"Not applicable" needs a reason.

## Step 6 — Findings

Each gap becomes a finding: id `TM-n`, category, description, severity (critical / high / medium /
low — judged by impact × likelihood, with card data, money movement and cross-tenant access at the
top), a concrete remediation, a proposed owner, and the story that will carry the fix. Critical and
high findings in scope block the story until resolved or explicitly accepted by a named person.

Do not soften severity to make the design look better. Do not invent controls the code does not
have — "assumed" is not "present".

## Step 7 — Write and hand over

Write from `<templates_dir>/threat-model-template.md`. List what the model did **not** cover.
Propose `/remember` entries for any security invariant agents must know.

```
Next: /review-artifact <threat model path> - <n> critical/high findings need owners
```
