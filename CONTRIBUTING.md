# Contributing

Thanks for helping improve OpenAI Presence. This project is independent and open source; contributions to documentation, privacy-preserving detection, and Windows reliability are welcome.

## Start here

- Read the [setup guide](docs/SETUP.md) and [roadmap](ROADMAP.md).
- Search [issues](https://github.com/Sad-dead/Openai-Presence/issues) and [discussions](https://github.com/Sad-dead/Openai-Presence/discussions). For larger changes, discuss the approach before implementing it.
- Follow the [code of conduct](CODE_OF_CONDUCT.md). Report security issues [privately](SECURITY.md), not in a public issue.

## Development and review

1. Fork the repository and create a focused branch from main.
2. Build on Windows x64 with the toolchain in the [README](README.md#build-from-source).
3. For application changes, run `build-rust.ps1` and the appropriate tests. Exercise setup changes in a clean public profile. For documentation changes, verify links and rendered content.
4. Open a pull request against main with the template. Include the motivation, test results and any remaining manual verification.
5. Wait for the required Windows CI check and maintainer review. The protected main branch uses pull requests.

Keep new detection fields limited to explicitly public metadata. Use synthetic fixtures in tests and crop screenshots to the activity card. Never commit settings, full logs, prompts, identifiers, tokens or private paths. Preserve session continuity, privacy and low-resource operation when modifying the application.

Dependency changes and new releases follow the [maintenance guide](docs/MAINTENANCE.md). A documentation-only contribution does not require a new binary release.
