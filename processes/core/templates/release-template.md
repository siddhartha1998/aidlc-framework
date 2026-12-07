# Release <version> — <target date>

| | |
|---|---|
| **Release owner** | `<name>` |
| **From → to** | `<previous tag>` → `<this tag / commit>` |
| **Environments** | `<staging date>` → `<production date / window>` |
| **Go-live verdict** | `pending` — set by `/go-live-check`, signed by a person |

## 1. Scope

| ID | Type | Title | PR | QA sign-off | High-risk? |
|---|---|---|---|---|---|
| | story / bug / improvement | | | PASS / PASS_WITH_RISKS / — | yes / no |

**Merged but not in any work item** (must be explained or excluded): 

## 2. Release notes — for users

*What they will notice, in their language. No ids, no file names.*

### New
- 
### Changed
- 
### Fixed
- 

## 3. Release notes — for operations

| Item | Detail | Action required | Who |
|---|---|---|---|
| Database migrations | | rehearsed on staging? | |
| Configuration changes | | | |
| Secrets / certificates | | rotated / added where? | |
| Feature flags | | default state at release | |
| Infrastructure | | | |
| Third-party / partner impact | | notified? | |

## 4. Rollback plan

- **Trigger**: <the signal that means roll back — error rate, failed smoke test, partner report>
- **Steps**: <exact steps, including database: reversible migration, restore, or forward-fix only>
- **Tested**: <when and where the rollback was rehearsed, or "not tested" — say it plainly>
- **Decision owner**: <name>

## 5. Verification after deploy

| Check | How | Expected | Done by |
|---|---|---|---|
| Smoke test | | | |
| Key metric / dashboard | | | |

## 6. Communication

| Audience | Message | Channel | When | Owner |
|---|---|---|---|---|
| | | | | |

## 7. Go-live checklist

*Filled in by `/go-live-check`.*
