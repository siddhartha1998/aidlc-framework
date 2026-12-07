# Threat model — <scope>

| | |
|---|---|
| **Scope** | the feature, service or change modelled (story ids, `high_risk_paths` touched) |
| **Author** | `<name>` |
| **Reviewed by** | `<security / tech lead name>` |
| **Date** | `<YYYY-MM-DD>` |
| **Status** | `draft` · `reviewed` · `findings accepted` |

## 1. What we are protecting

| Asset | Why it matters | Classification (public / internal / confidential / PCI / PII) |
|---|---|---|
| | | |

## 2. System sketch and trust boundaries

*Components, data flows, and every place data crosses a trust boundary (internet → API, API →
database, service → third party, tenant → tenant). A text diagram is enough.*

```
[client] --HTTPS--> [API] --SQL--> [DB]
                      \--HTTPS--> [payment processor]
```

## 3. STRIDE

| # | Threat type | Where (boundary / component) | Threat | Existing control | Gap? |
|---|---|---|---|---|---|
| S-1 | Spoofing | | | | |
| T-1 | Tampering | | | | |
| R-1 | Repudiation | | | | |
| I-1 | Information disclosure | | | | |
| D-1 | Denial of service | | | | |
| E-1 | Elevation of privilege | | | | |

## 4. OWASP Top 10 check

| Category | Applies? | Evidence (file / config / test) or why not |
|---|---|---|
| A01 Broken access control | | |
| A02 Cryptographic failures | | |
| A03 Injection | | |
| A04 Insecure design | | |
| A05 Security misconfiguration | | |
| A06 Vulnerable and outdated components | | |
| A07 Identification and authentication failures | | |
| A08 Software and data integrity failures | | |
| A09 Security logging and monitoring failures | | |
| A10 Server-side request forgery | | |

## 5. Findings

| ID | Category | Description | Severity (critical / high / medium / low) | Remediation | Owner | Story / status |
|---|---|---|---|---|---|---|
| TM-1 | | | | | | |

## 6. Accepted risks

| ID | Risk | Why accepted | Accepted by | Review date |
|---|---|---|---|---|
| | | | | |

## 7. What this model did not cover

*Components, threat actors or environments left out, and why.*
