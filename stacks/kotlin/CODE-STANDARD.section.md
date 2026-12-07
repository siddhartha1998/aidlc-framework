## Kotlin

| | Tool | Enforced at |
|---|---|---|
| Format + lint | `ktlint` (style `ktlint_official`, configured in `.editorconfig`) | end of agent turn, commit, PR |
| Static analysis | detekt in the Gradle build (recommended) | PR |
| Tests | JUnit 5 / kotest through `./gradlew test` | PR |
| Dependencies | OWASP dependency-check (Gradle plugin) | PR |

### Naming and style
- `PascalCase` for types, `camelCase` for functions and properties, `UPPER_SNAKE` for `const val`.
- Prefer `val` over `var` and data classes for values. Expression bodies only when they stay readable.
- `!!` is not allowed outside tests. Model absence with nullable types and handle it.

### Error handling and concurrency
- Use exceptions for the exceptional. Use `Result` or sealed classes for expected outcomes the caller must handle.
- Coroutines: structured concurrency only. No `GlobalScope`. Pass the `CoroutineContext`, and do not swallow
  `CancellationException`.
- Never block a coroutine with `runBlocking` in production code.

### Testing
- Name tests with backticks: `` `PAY-12:AC-2 refuses a second refund`() ``. That name is the trace tag.
- Use MockK for collaborators you do not own. Use Turbine or kotlinx-coroutines-test for flows.

### Framework notes
- **Android**: no secrets in the APK. Keep `android:exported` explicit. Enable WebView JavaScript only for
  trusted content. Use EncryptedSharedPreferences or the Keystore for tokens. Never use world-readable modes.
- **Jetpack Compose**: state is hoisted, and composables are side-effect free (use `LaunchedEffect` etc.).
- **Ktor / Spring**: same server rules as Java. Authentication is on routes by default, and input is validated at the boundary.

### Review checklist
- [ ] No `!!`, no `GlobalScope`, no swallowed `CancellationException`.
- [ ] Authorisation and tenant or owner scoping on every new route or screen action.
- [ ] Secrets come from secure storage or the environment, never from source or resources.
- [ ] TLS validation is untouched (no custom `HostnameVerifier` or `TrustManager`).
- [ ] Tests are tagged `<ID>:AC-n` and fail without the change.
