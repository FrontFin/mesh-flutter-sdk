# Release Flutter SDK

## ✨ With Claude Code (recommended)

1. Run `/bump-version` — bumps version according to [Semantic Versioning](https://semver.org/) and writes short, human-readable release notes in `CHANGELOG.md` (renaming `## Unreleased` if there is one).
2. Merge into `main`.
3. The release workflow starts automatically on merge to `main`. Optionally run [Release](https://github.com/FrontFin/mesh-flutter-sdk/actions/workflows/release.yaml) workflow manually.
4. Approve the `pub.dev` deployment in the [Publish](https://github.com/FrontFin/mesh-flutter-sdk/actions/workflows/publish.yaml) run. A member of `oss-team` who did not start the run must do it.
5. Ensure the new version appears on [pub.dev](https://pub.dev/packages/mesh_sdk_flutter).

## ✍🏼️ Manually

1. Update `version` in [pubspec.yaml](./pubspec.yaml) according to [Semantic Versioning](https://semver.org/).
2. Add a new entry to `CHANGELOG.md`.
3. Merge into `main`.
4. The release workflow starts automatically on merge to `main`. Optionally run [Release](https://github.com/FrontFin/mesh-flutter-sdk/actions/workflows/release.yaml) workflow manually.
5. Approve the `pub.dev` deployment in the [Publish](https://github.com/FrontFin/mesh-flutter-sdk/actions/workflows/publish.yaml) run. A member of `oss-team` who did not start the run must do it.
6. Ensure the new version appears on [pub.dev](https://pub.dev/packages/mesh_sdk_flutter).

> [!NOTE]
> Publication on pub.dev is usually available within a minute after the workflow finishes.

## 🔒 Release controls

`publish.yaml` runs on a push of **any** `v*.*.*` tag, not only tags from the release workflow. It runs the workflow file from the tagged commit, so checks inside the file cannot stop a bad tag. These settings do, and all of them are required:

| Control | Where | Setting |
|---------|-------|---------|
| Tag ruleset | GitHub → Settings → Rules | Only deploy keys can create, update or delete `v*` tags. No bypass for admins, teams or roles. |
| `release` environment | GitHub → Settings → Environments | Runs from `main` only. Holds `RELEASE_DEPLOY_KEY`, the private half of the only deploy key with write access. |
| `pub.dev` environment | GitHub → Settings → Environments | `oss-team` approval required, no self-review, no admin bypass. |
| Automated publishing | pub.dev → package admin page | Requires the `pub.dev` GitHub Actions environment. |

Do not add other deploy keys with write access: the tag ruleset would let them push release tags too.
