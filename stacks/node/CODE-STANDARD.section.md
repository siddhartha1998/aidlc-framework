## JavaScript / TypeScript

| | Tool | Enforced at |
|---|---|---|
| Format | Prettier (`.prettierrc.json`) | end of agent turn, commit, PR |
| Lint | ESLint flat config (`eslint.config.mjs`, extended with the framework preset) | end of agent turn, commit, PR |
| Types | `tsc --noEmit` with `strict: true` (part of the build) | PR |
| Tests | the project's runner (Vitest / Jest / Karma) through `npm test`, and Playwright or Cypress for e2e | PR |
| Dependencies | `npm audit --omit=dev --audit-level=high` (pnpm/yarn equivalents) | PR |

### Naming and style
- `camelCase` for variables and functions, `PascalCase` for classes, components and types, and `UPPER_SNAKE` for
  module constants. File names are kebab-case, unless the framework convention says otherwise (React components: `PascalCase.tsx`).
- TypeScript is `strict`. No `any` without a comment explaining why. Prefer `unknown` plus narrowing.
- Use `===` only. No default exports in shared libraries (named exports refactor safely).

### Error handling and async
- Every promise is awaited or returned. No floating promises, and no `async` callbacks in `forEach`.
- Catch only where you can add context or recover. Never `catch {}`.
- Validate external input (HTTP bodies, query strings, environment) with a schema (zod, class-validator)
  at the boundary.

### Testing
- Put the trace tag in the test name: `it('PAY-12:AC-2 refuses a second refund', ...)`.
- Unit tests sit next to the code (`*.spec.ts`). E2E specs live in `e2e/` and use stable `data-testid` selectors.
- Use fake timers, not sleeps. Mock HTTP at the boundary (msw, HttpTestingController).

### Framework notes
- **Angular**: standalone components, signals for state, and `OnPush` change detection. Never call
  `bypassSecurityTrust*` on user content. Use HTTP interceptors for auth headers, and no tokens in `localStorage`.
- **React / Next.js**: function components and hooks. Keep `dangerouslySetInnerHTML` behind a sanitiser
  (DOMPurify). Server components never leak secrets to the client. Use `NEXT_PUBLIC_` only for public values.
- **Vue**: Composition API. Use `v-html` only with sanitised content.
- **NestJS / Express**: validate DTOs with a global ValidationPipe or zod. Use `helmet`, rate limiting
  on auth routes, and parameterised queries in the ORM (no template-literal SQL).

### Review checklist
- [ ] No floating promises. Errors are handled with context.
- [ ] No `any` or non-null `!` without a reason in a comment.
- [ ] No XSS sinks (`innerHTML`, `dangerouslySetInnerHTML`, `v-html`, sanitiser bypass) on user data.
- [ ] Auth tokens are not stored in web storage. CORS is not `*` with credentials.
- [ ] New dependencies are justified, maintained and licence-compatible.
- [ ] Tests are tagged `<ID>:AC-n` and fail without the change.
