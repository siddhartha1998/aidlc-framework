# Stack registry

One `<name>.conf` per language ecosystem. `aidlc init` detects the stacks in a repository and
vendors the chosen confs into `.aidlc/stacks/`; `code-standard.sh`, `security-check.sh`, the
pre-commit hook, the quality gate, CI and `trace-check.sh` read them. Adding a language means
adding one conf (and optional files under `files/<name>/`) — no script changes.

## Format

Flat `key: value`, one per line, readable by POSIX `sh`. Full-line `#` comments only — a `#`
inside a value is part of the value (regexes and shell snippets need it).

| Key | Required | Meaning |
|---|---|---|
| `name` | yes | stack id, same as the file name |
| `detect` | yes* | space-separated file names or globs; any tracked file matching one means the stack is present. `*`generic has none |
| `frameworks` | no | `id=file` (a file with that name exists) or `id=@token` (token appears in a detect file, e.g. `angular=@@angular/core`) |
| `extensions` | yes | source extensions, no dots |
| `test_globs` | no | path globs (repo-relative, `*` crosses `/`) that identify test code — used by `trace-check.sh` |
| `build_cmd` / `test_cmd` | no | the project's build and test (CI placeholder `{{BUILD_CMD}}` / `{{TEST_CMD}}`) |
| `coverage_cmd` | no | the tests with a coverage report (Cobertura, LCOV, JaCoCo or a Go profile) for the coverage gate; CI runs it instead of `test_cmd` when `coverage_mode` is not `off` |
| `format_check` | no | exits non-zero when files are not formatted; `{files}` = the changed files |
| `format_fix` | no | rewrites the files |
| `lint_cmd` | no | exits non-zero on lint errors; `{files}` optional (without it the command runs once for the stack root) |
| `tool_probe` | no | commands that must be installed or the stack's checks are skipped with a note |
| `dep_scan` | no | dependency vulnerability scan, non-zero on high/critical |
| `security_rules` | no | repeatable. `SEV@@GLOBS@@FLAGS@@REGEX@@MESSAGE`, same as `security-check.sh` |
| `standard_files` | no | config files `aidlc init` copies if absent: `files/<name>/<f>`, else `files/common/<f>` |
| `format_extensions` / `lint_extensions` | no | narrow a command to some extensions (default: `extensions`) |
| `violation_exit` | no | exit codes that mean "violation"; any other non-zero is reported as "could not run" and does not block. Default: any non-zero |

Commands run through `sh -c` from the **stack root**: the nearest directory above the file that
contains a `detect` marker (so a monorepo's `frontend/` and `backend/` each run their own
tools). A command whose first word is not installed (`./node_modules/.bin/x` must be executable;
otherwise `command -v`) is skipped with a note — hooks never install anything from the network.

`files/<name>/CODE-STANDARD.section.md` is the human half of the stack: `aidlc init` assembles
the sections of the chosen stacks into `docs/standards/CODE-STANDARD.md`.
