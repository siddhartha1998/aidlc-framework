## Swift

| | Tool | Enforced at |
|---|---|---|
| Format | SwiftFormat (`.swiftformat`) | end of agent turn, commit, PR |
| Lint | SwiftLint (`.swiftlint.yml`, `--strict`) | end of agent turn, commit, PR |
| Tests | XCTest / Swift Testing through `swift test` or `xcodebuild test` | PR |

### Naming and style
- Follow the Swift API Design Guidelines: `UpperCamelCase` for types and protocols, `lowerCamelCase` for everything else.
  Make names read as English at the call site.
- Prefer `let`, value types (`struct`/`enum`), and `final class` when inheritance is not intended.
- No force unwraps (`!`), force casts (`as!`) or `try!` outside tests.

### Error handling and concurrency
- Use `throws` with typed domain errors, and handle them where the user experience is decided.
- Swift Concurrency: `async`/`await`, actors for shared mutable state, and `@MainActor` for UI. No
  `DispatchQueue.main.sync`.
- Capture `[weak self]` in long-lived closures to avoid retain cycles.

### Testing
- Put the trace tag in the name: `func test_PAY_12_AC_2_refusesSecondRefund()`, or use `@Test("PAY-12:AC-2 ...")`
  with Swift Testing.
- Inject clocks, URLSession (protocol) and storage so tests never hit the network.

### Framework notes
- **iOS / SwiftUI**: keep tokens in the Keychain with the right accessibility class (never
  `kSecAttrAccessibleAlways`). App Transport Security exceptions must be scoped to named domains.
  Do not log PII with `print`/`os_log` public formatting.
- **Vapor**: validate `Content` with `Validatable`. Put auth middleware on route groups and use Fluent query parameters.

### Review checklist
- [ ] No `!`, `as!` or `try!` in production code.
- [ ] Secrets are in the Keychain, not in `UserDefaults` or the bundle.
- [ ] Server trust is validated, and there is no blanket ATS exception.
- [ ] UI updates happen on the main actor. There are no retain cycles in stored closures.
- [ ] Tests are tagged `<ID>:AC-n` and fail without the change.
