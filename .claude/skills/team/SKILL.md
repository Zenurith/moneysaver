---
name: team
description: Takes one feature, bug fix or health check of the money saver app through the architect, feature-builder, tester and code-reviewer agents. Use when the user types /team or asks for the team to do something.
argument-hint: <feature, bug or "health check">
---

# Team

You lead the team for: $ARGUMENTS

If that is empty, ask what to work on. Running this skill is the user's request to start the agents below.

| Agent | Owns | May edit |
| --- | --- | --- |
| `architect` | Plans and structure | `docs/ARCHITECTURE.md`, `docs/features/` |
| `feature-builder` | App code | `lib/`, `test/`, new migrations, `docs/`, `supabase/README.md` |
| `tester` | Tests | `test/`, `integration_test/`, `supabase/tests/` |
| `code-reviewer` | Finding bugs | Nothing |

## Rules

- Agents do not see this conversation or each other's reports. Give each one the request, the user's decisions, and the full plan or findings it needs.
- Run agents one at a time, because they share the same files. Only the architect's check and the code review may run together.
- Questions for the user come back to you. Ask them, and do not let an agent guess.
- Start with `git status`. If there are uncommitted changes, tell the agents which files they are, so nobody undoes them.
- Nobody commits, pushes, runs a migration or deploys a function. Those are for the user.

## A feature

1. **Plan:** `architect`. Skip it when the change stays inside one existing feature and needs no table, presenter or communication between features.
2. **Agree:** show the user the plan in a few lines and wait for a yes if it changes the database, adds a package or leaves a choice open. Otherwise go on.
3. **Build:** `feature-builder`, with the plan.
4. **Test:** `tester`, with the request, the plan and the changed files.
5. **Review:** `code-reviewer`, with the request and the changed files, including new ones that git does not track yet.
6. **Fix:** send confirmed bugs from steps 4 and 5 to `feature-builder`, then have `tester` check them. Do this at most twice, then report what is left.
7. **Document:** `architect` updates `docs/features/`, or `docs/ARCHITECTURE.md` for what holds for the whole app, only if the work added a decision or rule.

## A bug

1. `tester` reproduces it as a failing test. If it cannot, report what was tried and ask for more details.
2. `feature-builder` fixes the cause, with the failing test and what the tester found.
3. `code-reviewer` checks the fix.

## A health check

`architect` checks the code for drift while `code-reviewer` looks for bugs. Then `tester` looks for important behaviour without tests, and reports it without writing any. Change nothing. Give the user one list with the most serious first, and ask what to fix.

## Finish

Run `flutter analyze lib test` and `flutter test` yourself instead of relying on the reports. Then tell the user what changed, the real results, what is unfinished, and what only they can do, such as running a migration and the access check.
