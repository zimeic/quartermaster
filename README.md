# quartermaster

Quartermaster is a guild companion for World of Warcraft: Forever. The first
milestone is the in-game [loot and DKP addon](docs/addon.md).

## Project structure

Use `src/` for application code, `tests/` for tests, `docs/` for project
documentation, and `assets/` for project assets. Git tracks files, so these
directories appear in fresh clones once they contain tracked files.

## Development workflow

1. Read [AGENTS.md](AGENTS.md), confirm the current branch and its upstream,
   run `git status --short --branch`, and check the remote for new commits.
   Identify any existing local changes so they stay out of your commit.
2. Plan one clearly scoped development step. Follow project conventions,
   preserve existing behavior, and update relevant tests and documentation.
3. Review the full diff and run the relevant tests, lint, and build checks.
   If a required check fails, resolve the issue or report it before committing.
   Record meaningful milestones in [CHANGELOG.md](CHANGELOG.md).
4. Stage only the files for the step and review `git diff --cached`. Make one
   Conventional Commit per completed step, using a prefix such as `feat:`,
   `fix:`, `refactor:`, `docs:`, `test:`, or `chore:`.
5. Push to the configured remote and authorized branch. Verify that the remote
   branch points to the new commit and report the checks, commit hash, and push
   status. If the push fails, report the error and preserve existing history.

Keep credentials and private keys out of Git. Follow the exclusions in
[.gitignore](.gitignore) and use only placeholder values in `.env.example`.
