# Contributing to EmpireHubGames

The same rules apply with and without AI tools.

## Start

1. Pick an item in [ROADMAP.md](ROADMAP.md) under "Ready to pick up", or propose one.
2. In your first commit, move it to "In progress" with your name.

## Without AI

Branch, change, run the checks, write the changelog entry, move the roadmap item, open a pull request.

## With AI

The steps are the same. The rule your agent must follow is in [AGENTS.md](AGENTS.md); `CLAUDE.md` points to it, so it is not repeated elsewhere. You answer for what your agent writes: read the diff before you open the pull request. Never give an agent secrets, tokens or other people's data.

## Branches and commits

- Branch `type/short-name` from `main`. Never push to `main`, never force-push.
- [Conventional Commits](https://www.conventionalcommits.org/): `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `revert`.
- Never commit secrets, tokens or `.env` files.
- One pull request for one change. A maintainer reviews and merges it.

## Checks

```bash
pnpm install --frozen-lockfile
pnpm typecheck
pnpm test
godot --headless --path godot --import
godot --headless --path godot --script res://tests/run_tests.gd
```

Godot 4.8-stable. It can exit 0 after an error: the output must have no `ERROR:` lines and must end in `OK`. To add a game from outside the team, see the [developer guide](https://github.com/EmpireCommunity/EmpireHubGamesDevelopment).

## Versions

[Semantic Versioning](https://semver.org/). The games' version is `version` in the root `package.json`. It changes only when a release is prepared, which also turns `[Unreleased]` into that version's section. The tag `vX.Y.Z` is created when the version goes live.

## Changelog

[CHANGELOG.md](CHANGELOG.md) follows [Keep a Changelog](https://keepachangelog.com/). Every change to code adds an entry under `[Unreleased]`, in English. Released sections are not rewritten.

CI fails a pull request that changes code and not `CHANGELOG.md`. Documentation, tests and CI files alone do not count as code. A maintainer may add the `no-changelog` label to exempt one.

## Roadmap

[ROADMAP.md](ROADMAP.md) has four states: Ready to pick up, In progress, Pending, Done. Each item has an id, one line and who has it (`free` when nobody). Keep it true in the same pull request as the work.
