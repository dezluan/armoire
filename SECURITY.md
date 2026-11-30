# Security policy

## Supported versions

Only the [latest release](https://github.com/dezluan/armoire/releases/latest) receives fixes.

## Reporting a vulnerability

Don't open a public issue. Report it privately through
[GitHub's private vulnerability reporting](https://github.com/dezluan/armoire/security/advisories/new).
Include the steps to reproduce it and the macOS version you use.

## What Armoire does

- It reads the app bundles in `~/Applications/Claude Apps` and `/Applications/Claude Apps`.
- It stores your groups in `~/Library/Application Support/Armoire/groups.json`.
- It opens and quits artifact apps when you ask it to.
- It never modifies artifact apps, collects no data, and makes no network connections.

## Verifying a download

Each release lists the SHA-256 checksum of `Armoire.zip`. To compare it, run:

```bash
shasum -a 256 Armoire.zip
```
