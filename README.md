# Samba 4.24.4 Android arm64 build

This repository contains an extracted Samba 4.24.4 source tree plus Android `arm64-v8a` / API 23 static-pie artifacts for `smbclient` and `smbd`.

The source tarball `samba-4.24.4.tar.gz` is intentionally not tracked because the extracted `samba-4.24.4/` directory is the source of record in this repository.

## Repository layout

- `samba-4.24.4/` - Samba 4.24.4 source tree with Android passwd NULL-field fixes.
- `android-artifacts/` - final Android static binaries, wrapper script, sample config, and verification notes.

Local build trees, strip candidates, debug originals, agent state, and input archives are excluded from version control. See `android-artifacts/README.md` for binary hashes and Android runtime notes.
