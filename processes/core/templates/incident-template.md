# Incident <YYYY-MM-DD> — <one line: the user-visible symptom>

| | |
|---|---|
| **Severity** | `SEV1` outage / money or data at risk · `SEV2` major feature down · `SEV3` degraded, workaround exists · `SEV4` cosmetic |
| **Status** | `investigating` · `mitigated` · `resolved` · `postmortem complete` |
| **Incident lead** | `<name>` |
| **Started / detected / mitigated / resolved** | `<times with timezone>` |
| **Related** | release `<version>`, bug `<BUG-id>`, change `<PR>` |

> **Blameless.** This document describes systems and decisions, not people's failings. The
> question is never "who" — it is "what made this easy to get wrong, and hard to notice".

## 1. Impact

*Who was affected, how many, for how long, and what it cost: failed transactions, data
exposed, partners affected, SLA breached.*

## 2. Timeline

| Time | Event | Source (alert, report, log) |
|---|---|---|
| | first bad change / trigger | |
| | detected | |
| | mitigated | |
| | resolved | |

**Time to detect**: <n> · **Time to mitigate**: <n>

## 3. Detection

*How we found out. If a customer or partner told us before our monitoring did, that is a
finding in its own right.*

## 4. Root cause — five whys

1. Why did <symptom> happen? Because …
2. Why …? Because …
3. Why …? Because …
4. Why …? Because …
5. Why …? Because …

**Root cause**: <the condition that, if it had not existed, would have prevented this>

## 5. Contributing factors

*What made it worse, slower to detect, or harder to fix — tests, monitoring, runbooks, review,
deploy process, documentation.*

## 6. What went well

## 7. Actions

| # | Action | Type (prevent / detect / mitigate / process) | Owner | Due | Tracker item |
|---|---|---|---|---|---|
| A-1 | | | | | |

> "Be more careful" is not an action. Every action changes a system, a test, an alert or a
> process, and has a named owner and a date.

## 8. Lessons for project memory

*Proposed entries for the project memory file — run `/remember` to add the ones the team agrees.*

- 
