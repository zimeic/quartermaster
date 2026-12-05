# Project Development Instructions

## 1. General principles

- Work incrementally on clearly defined development tasks.
- Do not implement unrelated features.
- Preserve existing functionality unless explicitly instructed otherwise.
- Prefer maintainable, modular and documented code.
- Ask for clarification when requirements are materially ambiguous.

## 2. Development workflow

Before starting each task:

1. Inspect the repository and current branch.
2. Run `git status`.
3. Check for remote changes.
4. Identify existing uncommitted changes.
5. Do not overwrite or include unrelated user changes.
6. Establish a concise implementation plan.

During implementation:

1. Modify only the files necessary for the task.
2. Follow existing project conventions.
3. Add or update relevant tests.
4. Update documentation when necessary.

After implementation:

1. Review the complete Git diff.
2. Run relevant tests, linting and build checks.
3. Resolve errors introduced by the implementation.
4. Update CHANGELOG.md for meaningful development milestones.
5. Stage only files related to the completed task.
6. Create a descriptive Git commit.
7. Push the commit to the configured remote and current authorized branch.
8. Verify that the push succeeded.

Each completed development step must have its own Git commit.

## 3. Git conventions

Use Conventional Commit messages:

- feat: new functionality
- fix: bug correction
- refactor: structural improvement
- docs: documentation changes
- test: test additions or modifications
- chore: maintenance and configuration

Never force-push, rewrite published history, delete branches or change remote repository URLs without explicit authorization.

If a push fails, report the error. Do not attempt destructive recovery operations.

If required tests fail, stop and report the failure before committing or pushing, unless explicitly instructed otherwise.

## 4. Security

- Never commit credentials, API keys, passwords or private tokens.
- Respect .gitignore.
- Do not disable security mechanisms.
- Do not modify files outside the project workspace without permission.
- Request approval for destructive or privileged operations.

## 5. Task completion report

At the end of every task, report:

- Implemented changes
- Modified files
- Tests executed and their results
- Known limitations
- Git branch
- Commit message
- Commit hash
- Remote push status

Do not claim that a test, commit or push succeeded unless verified.

Stop after completing the requested task and wait for further instructions.