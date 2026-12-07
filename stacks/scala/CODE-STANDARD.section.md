## Scala

| | Tool | Enforced at |
|---|---|---|
| Format | scalafmt (`.scalafmt.conf`) | end of agent turn, commit, PR |
| Lint | scalafix and compiler warnings as errors (`-Werror`) in the build | PR |
| Tests | ScalaTest / MUnit through `sbt test` | PR |

### Naming and style
- `PascalCase` for types and objects, `camelCase` for members and values. Constants in companion objects are `PascalCase`.
- Prefer immutable data (case classes, `val`) and total functions. No `null`: use `Option`.
- No `.get` on `Option`/`Try`. No `return`. Avoid implicit conversions.

### Error handling and effects
- Model failure in types (`Either`, `Try`, or the effect system's error channel). Throw only at the edges.
- Use one effect system per service (cats-effect / ZIO / Future), recorded in an ADR. Never block a
  compute pool.

### Testing
- Put the trace tag in the test name: `test("PAY-12:AC-2 refuses a second refund")`.
- Use property-based tests (ScalaCheck) for pure logic.

### Framework notes
- **Play**: CSRF filter on, form validation, and actions composed with auth.
- **Akka / Pekko**: no blocking inside actors, supervision strategies explicit, and messages immutable.
- **Spark**: no driver-side `collect()` on large data. Schema is explicit. No PII in logs or checkpoints.

### Review checklist
- [ ] No `.get`, `null` or blocking calls on async paths.
- [ ] Errors are in the types and handled at the boundary.
- [ ] SQL uses bound parameters (Slick/Doobie interpolators bind safely, so do not build strings by hand).
- [ ] Tests are tagged `<ID>:AC-n` and fail without the change.
