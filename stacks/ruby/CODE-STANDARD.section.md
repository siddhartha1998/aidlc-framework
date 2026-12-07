## Ruby

| | Tool | Enforced at |
|---|---|---|
| Format + lint | RuboCop (`.rubocop.yml`), plus rubocop-rails or rubocop-rspec where relevant | end of agent turn, commit, PR |
| Security scan | Brakeman for Rails apps (recommended in CI) | PR |
| Tests | RSpec or Minitest | PR |
| Dependencies | `bundle-audit check --update` | PR |

### Naming and style
- `snake_case` for methods and variables, `CamelCase` for classes and modules, and `SCREAMING_SNAKE` for constants.
- `# frozen_string_literal: true` at the top of every file. Predicates end in `?` and dangerous methods in `!`.
- Keep methods short. Extract service objects rather than growing models or controllers.

### Error handling
- Rescue specific errors. Never `rescue Exception` or `rescue => e` without re-raising or reporting.
- Avoid `send`/`public_send` with user input, and never use `eval` on it.

### Testing
- Put the trace tag in the example description: `it "PAY-12:AC-2 refuses a second refund"`.
- Use factories (FactoryBot) over fixtures for complex data. Use WebMock/VCR for external HTTP.

### Framework notes
- **Rails**: use strong parameters on every controller and Pundit/CanCanCan for authorisation (`verify_authorized`).
  Use `where(id: params[:id])` and never string interpolation in queries. Keep CSRF protection on, and use
  `html_safe`/`raw` only on trusted content. Keep credentials in `credentials.yml.enc` or the environment.
- **Sinatra**: add Rack::Protection, validate params explicitly, and take secrets from the environment.

### Review checklist
- [ ] No string-interpolated SQL. Strong params and authorisation are on every action.
- [ ] No `html_safe`/`raw` on user content.
- [ ] No `Marshal.load` or `YAML.load` on untrusted data. Use `YAML.safe_load`.
- [ ] Background jobs are idempotent and receive ids, not objects.
- [ ] Tests are tagged `<ID>:AC-n` and fail without the change.
