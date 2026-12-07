## Rust

| | Tool | Enforced at |
|---|---|---|
| Format | `rustfmt` (`rustfmt.toml`) | end of agent turn, commit, PR |
| Lint | `cargo clippy --all-targets -- -D warnings` | end of agent turn, commit, PR |
| Tests | `cargo test --locked` | PR |
| Dependencies | `cargo audit` (and `cargo deny` for licences, recommended) | PR |

### Naming and style
- `snake_case` for functions, variables and modules, `PascalCase` for types and traits, and `SCREAMING_SNAKE` for constants.
- Prefer borrowing over cloning. A `.clone()` that exists to satisfy the borrow checker deserves a second look.
- Keep `Cargo.lock` committed for binaries and services.

### Error handling
- Libraries define error enums (`thiserror`). Applications use `anyhow` with `.context(...)`.
- `unwrap()` and `expect()` are not used in production paths. `expect("why this cannot fail")` is
  acceptable only for true invariants.
- `unsafe` needs a `// SAFETY:` comment proving the invariants, plus a reviewer who reads it.

### Testing
- Unit tests live in `#[cfg(test)] mod tests` and integration tests in `tests/`. Name tests after the trace tag:
  `fn pay_12_ac_2_refuses_second_refund()` with `// PAY-12:AC-2`.
- Use property tests (`proptest`) for parsers and anything with invariants.

### Framework notes
- **tokio**: no blocking calls in async code (use `spawn_blocking`). Put timeouts on network I/O.
- **axum / actix-web**: extractors validate input. Auth is a layer or middleware, not per-handler copy-paste.
- **sqlx / diesel**: use bind parameters and compile-time checked queries where available.

### Review checklist
- [ ] No `unwrap()` on input-dependent paths. Errors carry context.
- [ ] Every `unsafe` block has a `SAFETY:` justification.
- [ ] No blocking in async code. Network calls have timeouts.
- [ ] TLS validation is not disabled (`danger_accept_invalid_*`).
- [ ] Tests are tagged `<ID>:AC-n` and fail without the change.
