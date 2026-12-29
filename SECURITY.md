# Security policy

## Supported versions

Security reports are reviewed against the latest published Windows public edition. Older releases may not receive fixes; upgrade to the [latest stable release](https://github.com/Sad-dead/Openai-Presence/releases/latest) when possible.

## Report a vulnerability privately

Open the repository's [Security advisories](https://github.com/Sad-dead/Openai-Presence/security/advisories) page and select **Report a vulnerability**. Private vulnerability reporting is enabled.

Please include the affected release, component, impact, and minimal reproduction steps using synthetic data. Do not open a public issue or discussion containing exploit details or sensitive data. Do not share tokens, secrets, Application IDs, chat contents, private paths, complete settings files or full desktop captures.

Maintainers will review reports on a best-effort basis and coordinate disclosure through the private report. Please allow time for investigation and a verified fix; no response deadline or bounty is promised.

## Project boundaries

- Report privacy or security issues affecting OpenAI Presence, including its companion, installer and browser bridge.
- The native messaging bridge accepts validated local metadata from a pinned extension origin. Local software running as the same Windows user is within the trust boundary.
- For vulnerabilities in OpenAI or Discord services themselves, use those providers' official security reporting channels.

See [Support](SUPPORT.md) for ordinary setup and compatibility questions.
