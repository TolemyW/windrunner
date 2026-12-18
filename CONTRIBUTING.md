# Contributing

Thank you for helping to improve WindRunner.

## Getting started

You need macOS 14 or later and Xcode 16 or later.

```sh
make test     # run the unit tests
make app      # build build/WindRunner.app
make help     # list all targets
```

Quit other window managers, and any installed copy of WindRunner, before testing a build. They would react to the same shortcuts.

## Reporting a bug

Please include your macOS version, the control mode, the app whose window misbehaves, your display arrangement and the output of `WindRunner --status`.

## Pull requests

1. For a larger change, open an issue first so that we can agree on the approach.
2. Keep each pull request to one topic.
3. Put logic that does not need macOS services in `WindRunnerCore`, with tests.
4. Try window changes in both control modes, and say in the pull request what you tested.
5. Add user-visible changes to `CHANGELOG.md` under *Unreleased*, and update the README where needed.

Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/), for example `fix: keep the layout when moving between displays`.

Every pull request is built and tested on two macOS versions. The **WindRunner** artifact on the workflow run contains the app, so reviewers can try a change without building it.

## Releasing

For maintainers:

1. Set the version in `Resources/Info.plist`, and increase `CFBundleVersion`.
2. In `CHANGELOG.md`, rename *Unreleased* to the version and date, for example `## [0.1.0] - 2026-12-31`.
3. Merge to `main`, then push a matching tag: `git tag v0.1.0 && git push origin v0.1.0`.

The release workflow builds a universal app and publishes it with the changelog section as its notes. The release is marked as the latest, not as a pre-release. It stops if the tag, `Info.plist` and changelog do not match. To check the files first, run `./scripts/make-release.sh 0.1.0`.

## Principles

- **Ask for as little as possible.** A feature that needs a new permission must be optional, and explained in [docs/permissions.md](docs/permissions.md).
- **No data collection** and no background network access.
- **No third-party dependencies** without a strong reason.

Contributions are licensed under the [Apache License 2.0](LICENSE).
