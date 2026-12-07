## .NET (C#)

| | Tool | Enforced at |
|---|---|---|
| Format + style + analyzers | `dotnet format` (rules in `.editorconfig`) | end of agent turn, commit, PR |
| Tests | `dotnet test` (xUnit / NUnit / MSTest) | PR |
| Dependencies | `dotnet list package --vulnerable --include-transitive` (fails on High/Critical) | PR |

### Naming
- `PascalCase` for types, methods, properties, constants. `camelCase` for locals and parameters.
  `_camelCase` for private fields. Interfaces start with `I`.
- Async methods end in `Async` and accept a `CancellationToken` as their last parameter, which is
  passed all the way down.
- One public type per file. The file is named after the type. Namespaces are file-scoped and match the folder.

### Design and error handling
- Enable nullable reference types (`<Nullable>enable</Nullable>`). Do not silence a warning with `!`
  without a comment saying why the value cannot be null.
- Throw for exceptional states. Return a result type for expected failures, such as validation or not found. Never
  `catch (Exception) { }`. Catch the narrowest type and log it with context, and never log secrets or PII.
- `async` goes all the way through: no `.Result`, `.Wait()` or `async void` (except event handlers).
- Dependencies come through constructor injection. No service locator, and no `new` of a service inside another.
- EF Core: queries are parameterised (LINQ, or `FromSqlInterpolated`), never `FromSqlRaw` with concatenation.
  Use `AsNoTracking()` for read-only queries. Paginate every list endpoint.

### Testing
- Name: `Method_State_ExpectedResult`. Tag what it proves: `[Trait("AC", "PAY-12:AC-2")]`, or put
  `PAY-12:AC-2` in the test name or a comment. `trace-check.sh` looks for that tag.
- Arrange / Act / Assert. One behaviour per test. No sleeps: use fakes for time and I/O.
- Integration tests use a real database (Testcontainers or LocalDB), not the in-memory provider, for
  anything that depends on SQL semantics.

### Framework notes
- **ASP.NET Core**: authorise by default (a fallback policy) and opt out explicitly with `[AllowAnonymous]`.
  Validate input with FluentValidation or data annotations at the boundary. Return `ProblemDetails`
  for errors. Never enable the developer exception page outside Development.
- **EF Core**: one migration per change, reviewed as code. Keep schema changes and data migrations apart.
  Use `IgnoreQueryFilters()` only on paths that are platform-wide by design, with a comment.
- **Blazor / Razor**: no `Html.Raw` or `MarkupString` on user content.

### Review checklist
- [ ] Every new endpoint has an explicit authorisation policy, and tenant or owner scoping is applied.
- [ ] `CancellationToken` is accepted and passed through on every async path.
- [ ] No N+1 queries (check `Include` and projections). Lists are paginated.
- [ ] No secrets in `appsettings*.json`. Use user-secrets locally and Key Vault or environment variables elsewhere.
- [ ] Exceptions are not swallowed. Logs carry correlation ids, not PII.
- [ ] New migrations are reversible, or the PR says why not.
- [ ] Tests are tagged `<ID>:AC-n` and fail without the change.
