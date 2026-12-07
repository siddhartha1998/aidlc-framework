## PHP

| | Tool | Enforced at |
|---|---|---|
| Format | PHP-CS-Fixer, PSR-12 (`.php-cs-fixer.dist.php`) | end of agent turn, commit, PR |
| Static analysis | PHPStan (`phpstan.neon`; raise the level over time) | end of agent turn, commit, PR |
| Tests | PHPUnit / Pest | PR |
| Dependencies | `composer audit` | PR |

### Naming and style
- PSR-12 and PSR-4 autoloading. `declare(strict_types=1);` in every file.
- `PascalCase` for classes, `camelCase` for methods and properties, and `UPPER_SNAKE` for constants.
- Type every parameter, return and property. Use `readonly` properties for value objects.

### Error handling
- Throw domain exceptions and handle them at the HTTP boundary. Never use `@` to suppress errors.
- Log with context through PSR-3. Never log passwords, tokens or card data.

### Testing
- Put the trace tag in the test name: `public function test_PAY_12_AC_2_refuses_second_refund(): void`,
  or use `#[Group('PAY-12:AC-2')]`.
- Use database transactions or refreshes per test. Fake external HTTP.

### Framework notes
- **Laravel**: use Eloquent or the query builder with bindings, with `DB::raw` only on constants. Use Form Requests for
  validation and Policies/Gates for authorisation. Use `{{ }}` (escaped) in Blade, and `{!! !!}` only on trusted
  HTML. Prevent mass assignment with `$fillable`.
- **Symfony**: use Voters for authorisation, Validator constraints on DTOs, and Doctrine parameters. Secrets go in the
  vault or the environment.
- **WordPress**: use `$wpdb->prepare`, nonces on every form or action, `current_user_can` checks, and `esc_*` on output.

### Review checklist
- [ ] No request data reaches SQL, `unserialize`, `eval`, `include` or a shell.
- [ ] Every action checks authorisation (policy, voter or capability), not only authentication.
- [ ] Output is escaped. CSRF protection is on for state-changing requests.
- [ ] Passwords use `password_hash`/`password_verify`.
- [ ] Tests are tagged `<ID>:AC-n` and fail without the change.
