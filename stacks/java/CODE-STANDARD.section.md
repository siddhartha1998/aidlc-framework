## Java

| | Tool | Enforced at |
|---|---|---|
| Format | `google-java-format` (or Spotless in the build) | end of agent turn, commit, PR |
| Lint | Checkstyle (`checkstyle.xml`), plus SpotBugs or Error Prone in the build if you use them | end of agent turn, commit, PR |
| Tests | JUnit 5 through `mvn test` / `gradle test` | PR |
| Dependencies | OWASP dependency-check, failing at CVSS 7 or above | PR |

### Naming
- `PascalCase` for classes, `camelCase` for methods and fields, `UPPER_SNAKE` for constants. Packages are
  lower-case and reverse-domain.
- No star imports. One top-level class per file.

### Design and error handling
- Prefer immutability: `final` fields and records for value types. Do not return `null` from collections.
  Use `Optional` for "maybe absent" return values, not for fields or parameters.
- Use checked exceptions only for recoverable conditions the caller must handle. Never catch `Exception` or
  `Throwable` and continue silently. Wrap with context and keep the cause.
- Close resources with try-with-resources. Make thread safety explicit: document what is shared.
- SQL and JPQL go through bind parameters or the Criteria API, never string concatenation.

### Testing
- JUnit 5 + AssertJ. Name: `methodName_state_expected`. Tag the trace:
  `@DisplayName("PAY-12:AC-2 refuses a second refund")` or `@Tag("PAY-12:AC-2")`.
- Integration tests (`*IT.java`) use Testcontainers for databases and brokers.
- Use Mockito for collaborators you do not own, and only those.

### Framework notes
- **Spring Boot**: constructor injection (no field `@Autowired`). Validate with `@Valid` at controllers.
  Secure with Spring Security method or URL rules. `csrf().disable()` only for pure token APIs, with a comment.
  Keep secrets in environment variables or a vault, never in `application*.yml`.
- **Jakarta EE / Quarkus / Micronaut**: same rules. Configuration comes from the environment, and
  endpoints deny by default.

### Review checklist
- [ ] Every endpoint has authorisation, and object-level access is checked (no IDOR).
- [ ] Inputs are validated at the boundary. Outputs are encoded.
- [ ] XML parsers disable external entities (XXE).
- [ ] No `ObjectInputStream` or Jackson default typing on untrusted data.
- [ ] Transactions are scoped to the use case, and lazy-loading is not done outside them.
- [ ] Tests are tagged `<ID>:AC-n` and fail without the change.
