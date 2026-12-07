## Dart / Flutter

| | Tool | Enforced at |
|---|---|---|
| Format | `dart format` | end of agent turn, commit, PR |
| Lint | `dart analyze --fatal-infos` (`analysis_options.yaml`; `flutter_lints` for apps) | end of agent turn, commit, PR |
| Tests | `flutter test` / `dart test`, with `integration_test` for device flows | PR |
| Dependencies | no official vulnerability audit; run `osv-scanner` on `pubspec.lock` in CI | PR |

### Naming and style
- `UpperCamelCase` for types, `lowerCamelCase` for members, and `lowercase_with_underscores` for files and packages.
- Sound null safety. Avoid `!` unless the invariant is local and obvious.
- Prefer `final` and `const` constructors. Keep widgets small and composable.

### Error handling and async
- Every `Future` is awaited or explicitly `unawaited(...)`. Catch typed exceptions at the boundary
  where the UI decides what to show.
- Cancel subscriptions and close sinks in `dispose()`.

### Testing
- Put the trace tag in the test name: `test('PAY-12:AC-2 refuses a second refund', ...)`, and the same in
  `testWidgets`.
- Use golden tests for visual regressions and fake HTTP clients. Do not depend on real time.

### Framework notes
- **Flutter**: use one state management approach per app (Riverpod / Bloc / Provider), chosen in an ADR. Keep tokens in
  `flutter_secure_storage`, not `SharedPreferences`. Never override `badCertificateCallback` to return `true`.
  Keep API keys out of the binary (use a backend proxy or runtime config).

### Review checklist
- [ ] No unawaited futures, and every subscription is disposed.
- [ ] Secrets are in secure storage, and TLS validation is untouched.
- [ ] `build()` has no side effects, and no work runs in `build()` that should be cached.
- [ ] Accessibility: semantics labels, tap target sizes, text scaling.
- [ ] Tests are tagged `<ID>:AC-n` and fail without the change.
