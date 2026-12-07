## Go

| | Tool | Enforced at |
|---|---|---|
| Format | `gofmt` | end of agent turn, commit, PR |
| Lint | `golangci-lint` (`.golangci.yml`, including `gosec`), else `go vet` | end of agent turn, commit, PR |
| Tests | `go test ./...` (add `-race` in CI) | PR |
| Dependencies | `govulncheck ./...` | PR |

### Naming and style
- Package names are short, lower-case, and have no underscores. Exported names are `PascalCase`, unexported `camelCase`.
- Initialisms stay upper-case: `userID`, `HTTPClient`. Receivers are short and consistent.
- Accept interfaces and return structs. Define an interface where it is consumed, not where it is implemented.

### Error handling and concurrency
- Every error is checked. Wrap with context: `fmt.Errorf("load order %s: %w", id, err)`.
- Use `panic` only for programmer errors at start-up, never for request handling.
- `context.Context` is the first parameter on anything that does I/O, and it is honoured.
- Every goroutine has an owner and an exit path. Close channels from the sender side only.

### Testing
- Write table-driven tests. Put the trace tag in the case name: `{name: "PAY-12:AC-2 refuses second refund", ...}`
  or in a comment on the test function.
- Use `t.Parallel()` where it is safe and `httptest` for handlers. Run the race detector in CI.

### Framework notes
- **gin / echo / fiber**: auth middleware on route groups. Bind and validate request structs. Never
  return raw errors to clients.
- **gRPC**: deadlines on every call, interceptors for auth, and validate messages (protovalidate).
- **database/sql**: use placeholders (`$1`, `?`), never `fmt.Sprintf`. Always `defer rows.Close()`.

### Review checklist
- [ ] No ignored errors (`_ =` on an error needs a comment).
- [ ] Every I/O path takes a context and respects cancellation and timeouts.
- [ ] No goroutine leaks. Shared state is guarded or confined.
- [ ] `crypto/rand` is used for secrets. TLS verification is never skipped.
- [ ] Tests are tagged `<ID>:AC-n` and fail without the change.
