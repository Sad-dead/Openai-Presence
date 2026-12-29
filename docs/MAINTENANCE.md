# Maintenance and releases

The Windows CI workflow checks every main/release branch push, every pull request, and every requested manual run. It verifies the exact commit, release guard, browser privacy, startup registration, locked Rust build, packaging and installation lifecycle. Superseded main and pull-request checks may be cancelled; release-tag verification is never cancelled automatically.

## Dependency maintenance

Dependabot checks Cargo weekly and GitHub Actions monthly. Routine updates are limited to compatible patches and selected stable minor releases. GUI, Windows integration and serialization updates are grouped by subsystem. Actions stay pinned to commit identifiers. Crates below version 1.0 may have breaking minor updates, so upgrade those deliberately in a separate maintenance branch, then verify the Windows application. Major releases are not routine version-update PRs. The update-type filters do not restrict security updates.

Review CI and the actual changes before merging dependency updates. Do not auto-merge dependency PRs or update the shipped binaries merely to clear old PRs.

## Publishing a release

1. Prepare and validate the exact commit on Windows with the release package.
2. Verify Discord behavior and performance manually before publishing a new binary release.
3. Set the repository Actions variable `RELEASE_VERIFIED_SHA` to the exact approved commit SHA.
4. Push a new version tag matching the Cargo package version, or run the Tagged release workflow on that tag.
5. The workflow checks the approval, runs Windows CI, validates the named payloads and checksums, then publishes the files.

If the tag **already has a published stable release**, the workflow checks the tag, downloads the existing three named assets, checks their SHA-256 checksums, sizes and available GitHub digests, and exits without rebuilding, replacing or republishing anything. A missing, incomplete or draft release is never silently overwritten. Failed lookups other than HTTP 404 stop publication.

The historical v2.0.1 workflow run used the previous workflow; do not rewrite the tag or replace the published assets to change that historical status. New workflow runs on future tags use the updated guard.
