# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed

- The GitHub Pages workflow now builds and uploads the site in a build job and
  deploys from a dependent job, and no longer cancels an in-progress deployment
  when a new push arrives.

## [0.2.0] - 2026-12-28

The first release with a reproducible replacement-machine recovery path. It
focuses on backup and restore correctness for direct and relayed connections.
Remaining coverage and known limits are tracked in [docs/PLAN.md](docs/PLAN.md).

### Added

- **End-to-end recovery drill**: `tests/integration/test_cli_restore.nim` and
  `tests/support/restore_drill.py` run real CLI processes with isolated homes
  and ports against local discovery/KV and TCP fixtures. They pair two peers,
  upload an encrypted config snapshot, back up a file, retire the owner, recover
  on a fresh machine, take over ownership, compare bytes/mode/mtime, verify the
  rebuilt index, and prove an unchanged follow-up sync transfers nothing. Both
  direct and relayed transports are covered. The `buddyTestCli` test build binds
  loopback only, disables UPnP and shortens relay joining; it is never installed.
- `buddydrive version` prints the version, commit/build time and wire protocol.
- `buddydrive setup-recovery` and `sync-config` upload encrypted configuration;
  `recover` restores it and schedules takeover; `takeover` claims folders after a
  copied config.
- `buddydrive status` and the web dashboard expose configured state and live
  results through the control API.
- Crash-safe storage commits stage a new blob, validate its sidecar, and restore
  a previous good blob/sidecar if the final swap fails.
- Web dashboard refresh with BuddyDrive branding, live session activity, the
  last 30 sessions, sync request progress, per-folder status, storage totals,
  schedules, build identity and a configurable locale.
- GTK4 desktop client for Linux with folder, buddy, settings, log and recovery
  dialogs.
- Discovery and relay API client with per-buddy discovery records, owner tokens,
  six-hour record TTL, cached fallback addresses and per-region TCP relay lists.
- Combined single-compilation test runner with bounded compiler parallelism,
  filtering, per-test timeouts and failure propagation.

### Changed

- **Wire compatibility**: wire protocol version 7 and per-buddy discovery keys.
  Both peers must run protocol 7 builds; older peers are rejected at the
  handshake. Recovery `public_key` values in the old short format must be
  regenerated with `setup-recovery`.
- Encrypted folders use a random 32-byte folder key stored in `config.toml` and
  the encrypted configuration snapshot. Folder IDs are stable across renames.
- Encrypted storage uses opaque `.blob` files plus `.meta` sidecars under the
  owner's and folder's IDs; unencrypted folders remain ordinary files.
- Folder ownership uses a per-installation machine ID stored in the data
  directory. A second active machine is refused unless ownership is explicitly
  taken over.
- Per-buddy sync windows and intervals control when this machine initiates;
  incoming sessions from known buddies are always accepted.
- Pairing uses one shared code generated from libsodium's CSPRNG. Known
  `buddy-addresses` are dialed before discovered addresses; LAN addresses are
  not published.
- Recovery derives its master key from the 12-word BIP39 phrase using Argon2i
  (moderate tier) and BLAKE2b, with Ed25519-signed API mutations.
- `stop`, `Ctrl+C` and SIGTERM shut down cleanly, unpublishing discovery and
  removing the UPnP mapping.
- The relay server is in the separate
  [buddydrive-relay](https://github.com/gokr/buddydrive-relay) repository. The
  default API is `https://api.buddydrive.org`; the EU relay TCP endpoint is
  `relay-eu.buddydrive.org:41722`.
- `start --port N` selects the control port. The control server is documented as
  localhost-oriented but still binds to all IPv4 interfaces for LAN access;
  restrict it with a firewall.
- Documentation is consolidated under `docs/`, the website source and generated
  GitHub Pages output are under `website/`, and Debian packaging includes man
  pages, tmpfiles configuration and a postinst script.
- Refreshed logo, application icons, website artwork and product dashboard
  branding.

### Fixed

- Restored regular files and symlinks are verified in a temporary file before
  replacing the destination. A failed verification or metadata write leaves the
  previous good file intact. Symlink mode verification no longer rejects
  platform-specific link modes.
- Missing or unreadable ownership records and empty machine IDs are refused
  instead of granting ownership.
- `add-folder --buddy` rejects unknown or missing recipients instead of silently
  backing up to every buddy. Unpairing the last explicit recipient preserves the
  restricted folder ID.
- Unsupported commands and options (`connect`, `start --daemon`,
  `init --with-recovery`) and unknown options fail with a nonzero exit status
  instead of being silently accepted or advertised.
- Failed index writes raise instead of being dropped. Live-status transactions
  roll back explicitly, and stranded `.taken` sync requests are replayed without
  losing newer requests.
- A damaged or truncated stored blob reports failure to the sender and no longer
  replaces an existing good blob/sidecar. A failed restore, fetch, move, rehash
  or delete makes the folder and session report failure instead of `synced`.
- Double-nonce encryption bug in `encrypt`/`decrypt`; pairing-handler crash on
  an already-started libp2p switch; GTK settings values and mobile header
  overflow; daemon startup error handling; failed flush/rename handling.
- DNS relay multiaddress resolution now resolves `/dns4/` and `/dns6/` before
  raw TCP dialing. Build and dynamic-library fixes for macOS (`libsodium`,
  `liblz4`).
- Sync no longer deletes files that exist on only one side. A remote path is
  deleted only when the local index shows that path was previously held;
  unseen paths stay at the buddy and are restored only during a takeover
  session (after `recover` or `buddydrive takeover`), not during a normal sync,
  so a buddy cannot inject files into the owner's folders. Tombstones remain
  until every applicable buddy confirms, and append-only folders reject remote
  deletes/overwrites.
- Sessions end with an explicit ordered session-end exchange so a relay cannot
  truncate the final stream. `recover` distinguishes a missing config snapshot
  from an unavailable configuration service.
- Each finished session drops its connection so the dialing side reconnects,
  and a second incoming dial is turned away while a session with that buddy is
  active. Incoming connections stay open for the whole session.
- Discovery records use valid multiaddresses and per-buddy keys; both sides of a
  pair no longer overwrite each other's record. `base58Encode` encodes the full
  input, not only the last eight bytes.
- Folders created from either GUI get a random folder key; keyless encrypted
  folders are repaired at startup. An unreadable folder is skipped instead of
  scanning as empty and deleting its backup.
- Buddy-supplied paths go through `safeJoin`, preventing escapes and symlink
  traversal in storage.
- The file index is keyed by folder ID and normalized path so folder renames
  retain tombstones; SQLite waits for a busy database. Duplicate folder IDs are
  skipped rather than colliding.
- Web GUI duplicate `formatBytes` crash, centred dialogs, names with spaces,
  connected/disconnected labels and timezone drift. The dashboard reports
  `Running` instead of `Syncing`, updates a requested sync to finished or
  failed, and displays paths under the home directory as `~/...`.
- `start --port N` works. Build timestamps are generated in UTC.
- Release binaries embed the recovery and buddy-name word lists and no longer
  depend on a source checkout. `setup-recovery`, `sync-config` and `recover`
  return a nonzero status when upload, validation or API recovery fails.

### Security

- Folder contents and paths are encrypted by default with libsodium
  XSalsa20-Poly1305. Path encryption is deterministic for move detection; each
  content chunk uses a fresh random nonce. Content hashes are keyed per folder.
- The fallback TCP relay forwards raw streams and adds no transport encryption.
  Direct libp2p connections use Noise and Yamux. Keep folder encryption enabled
  on relayed links.
- The control API/LAN secret path is not strong authentication. Keep the control
  port private and never expose it publicly.

[Unreleased]: https://github.com/gokr/buddydrive/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/gokr/buddydrive/releases/tag/v0.2.0
