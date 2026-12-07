## Elixir

| | Tool | Enforced at |
|---|---|---|
| Format | `mix format` (`.formatter.exs`) | end of agent turn, commit, PR |
| Lint | Credo `--strict`, plus Dialyzer and Sobelow for Phoenix (recommended in CI) | end of agent turn, commit, PR |
| Tests | ExUnit through `mix test` | PR |
| Dependencies | `mix deps.audit` (mix_audit), `mix hex.audit` | PR |

### Naming and style
- `snake_case` for functions, variables and files, `PascalCase` for modules. Predicates end in `?` and raising variants in `!`.
- Pattern-match in function heads. Use pipelines for transformations, and `with` for happy-path chains.
- Add `@spec` to every public function, and `@moduledoc`/`@doc` for public modules.

### Error handling
- Return `{:ok, value}` / `{:error, reason}`. "Let it crash" applies to supervised processes only,
  never as a substitute for validating user input.
- Never use `String.to_atom` on external input. Use `String.to_existing_atom` or an explicit mapping.

### Testing
- Put the trace tag in the test name: `test "PAY-12:AC-2 refuses a second refund" do`, or use `@tag trace: "PAY-12:AC-2"`.
- Use `async: true` where there is no shared state, the Ecto SQL sandbox, and Mox for behaviours.

### Framework notes
- **Phoenix**: use Ecto changesets for every write and `Ecto.Query` with `^` pins (never interpolate into
  `fragment`). Put plugs for auth on pipelines. Keep CSRF protection on, and use `raw/1` only on trusted HTML.
- **LiveView**: authorise in `mount` and in every `handle_event`, because events can be sent directly.

### Review checklist
- [ ] No atoms created from user input, and no `Code.eval_*`.
- [ ] Every LiveView event re-checks authorisation.
- [ ] Changesets validate and cast only the permitted fields.
- [ ] Tests are tagged `<ID>:AC-n` and fail without the change.
