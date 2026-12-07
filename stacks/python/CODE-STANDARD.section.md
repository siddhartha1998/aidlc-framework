## Python

| | Tool | Enforced at |
|---|---|---|
| Format | `ruff format` | end of agent turn, commit, PR |
| Lint | `ruff check` (pyflakes, bugbear, bandit `S`, isort, naming, complexity) | end of agent turn, commit, PR |
| Types | mypy or pyright on typed packages (recommended in CI) | PR |
| Tests | `pytest` | PR |
| Dependencies | `pip-audit` | PR |

### Naming and style
- `snake_case` for functions, variables and modules, `PascalCase` for classes, and `UPPER_SNAKE` for constants.
- Type-hint every public function. Use `from __future__ import annotations` where it helps.
- Pin dependencies in a lock file (uv / poetry / pip-tools). No unpinned `requirements.txt` in services.

### Error handling
- Catch specific exceptions. Never use a bare `except:` or `except Exception: pass`. Re-raise with
  `raise ... from err` to keep the cause.
- Do not use `assert` for runtime checks: it is stripped under `-O`.
- Use context managers (`with`) for files, connections and locks.

### Testing
- Put the trace tag in the name or a marker: `def test_pay_12_ac_2_refuses_second_refund():` with a
  `# PAY-12:AC-2` comment, or `@pytest.mark.trace("PAY-12:AC-2")`.
- Use fixtures for setup and `freezegun`/`time-machine` for time. No network in unit tests.

### Framework notes
- **Django**: use the ORM, or `raw()` with params. Never format SQL. `DEBUG = False` and `ALLOWED_HOSTS`
  must be set in production. Keep CSRF middleware on. Templates autoescape, so avoid `|safe` on user data.
- **FastAPI**: Pydantic models for every request and response. Auth through dependencies, not inside handlers.
  Use async DB drivers in async routes.
- **Flask**: use the app factory pattern, take secrets from the environment, and use CSRF (Flask-WTF) for forms.

### Review checklist
- [ ] No `eval`/`exec`, `pickle` or `yaml.load` on untrusted data. Use `yaml.safe_load`.
- [ ] No `shell=True`. Pass subprocess arguments as a list.
- [ ] SQL uses parameters, and authorisation is checked on every view or endpoint.
- [ ] `requests` calls set a timeout and never `verify=False`.
- [ ] Secrets come from the environment or a vault. Nothing is committed in `.env`.
- [ ] Tests are tagged `<ID>:AC-n` and fail without the change.
