## C / C++

| | Tool | Enforced at |
|---|---|---|
| Format | `clang-format` (`.clang-format`) | end of agent turn, commit, PR |
| Lint | `clang-tidy` (bugprone, cert, cppcoreguidelines, modernize) | end of agent turn, commit, PR |
| Sanitizers | ASan/UBSan builds in CI (recommended) | PR |
| Tests | GoogleTest / Catch2 through `ctest` | PR |

### Naming and style
- Pick one convention per codebase, record it in an ADR, and let clang-tidy `readability-identifier-naming`
  enforce it. Default: `PascalCase` types, `camelCase` functions, `snake_case_` members, `kConstant`.
- C++17 or later. RAII for every resource. No owning raw pointers: use `std::unique_ptr` and
  `std::shared_ptr` only when ownership is genuinely shared.

### Error handling and safety
- Decide exceptions vs error codes per component (ADR) and do not mix them across a boundary.
- No `gets`, `strcpy`, `strcat` or `sprintf`. Use bounded or `std::string` alternatives. Check every size
  computation for overflow.
- Never `system()` with external input. Initialise every variable. No undefined behaviour "because it works".

### Testing
- Put the trace tag in the test name: `TEST(Refund, PAY_12_AC_2_RefusesSecondRefund)` with a `// PAY-12:AC-2`
  comment.
- Run unit tests under AddressSanitizer and UndefinedBehaviorSanitizer in CI. Fuzz parsers (libFuzzer).

### Framework notes
- **Embedded / POS terminals**: no dynamic allocation after init where the platform requires it. Key material
  only goes through the secure element or HSM API, never into logs or plain buffers left uncleared.
- **CMake**: target-based (`target_link_libraries`, `target_compile_options`), warnings as errors in CI.

### Review checklist
- [ ] No unbounded string or memory functions, and every buffer length is checked.
- [ ] Every allocation has an owner (RAII). There is no use-after-move or use-after-free.
- [ ] Integer overflow and sign conversions are considered on sizes and indexes.
- [ ] Secrets are zeroed after use (`explicit_bzero` / `SecureZeroMemory`).
- [ ] Tests are tagged `<ID>:AC-n` and fail without the change.
