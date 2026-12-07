## Scripts, containers and infrastructure

| | Tool | Enforced at |
|---|---|---|
| Shell lint | ShellCheck (`-S warning`) | end of agent turn, commit, PR |
| Containers | hadolint and an image scanner (Trivy / Grype) in CI (recommended) | PR |
| Infrastructure | `terraform fmt -check`, `tflint`, `checkov` (recommended) | PR |

### Shell
- Start with `#!/bin/sh` (POSIX) or `#!/usr/bin/env bash`, plus `set -eu` (`set -euo pipefail` in bash).
- Quote every expansion: `"$var"`. Use `mktemp` for temp files and `trap` for cleanup.
- Never `curl | sh` and never `eval` external input.

### Containers
- Pin base images by digest or exact tag, use multi-stage builds, and run as a non-root `USER`.
- No secrets in the image or build args. Mount them at runtime.

### Infrastructure as code
- No `0.0.0.0/0` ingress except public load balancers. Encrypt at rest and in transit by default.
- State is remote, encrypted and locked. Plans are reviewed in the PR before apply.

### Review checklist
- [ ] Scripts are ShellCheck-clean, quoted and fail-fast.
- [ ] Images are pinned and run as non-root.
- [ ] Network exposure and IAM permissions are least privilege, with the reason recorded.
