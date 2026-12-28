# BuddyDrive Manual

Start with the [CLI tutorial](TUTORIAL.md) for a first backup or a disposable local restore drill. This reference describes the regular daemon, not the loopback-only test build.

## Installation

### Prerequisites

- **Nim** 2.2.8 or later
- **libsodium** 1.0.18 or later
- **SQLite3** development headers
- **GTK4** development libraries (for native GUI, Linux only)
- **pkg-config** (for GUI build)
- **g++** (C++ compiler, required by libp2p's lsquic dependency)

If dependencies are already installed and Nimble stalls, build the regular CLI directly from the repository root:

```sh
mkdir -p bin
nim c --parallelBuild:2 --nimCache:nimcache/production -o:bin/buddydrive src/buddydrive.nim
```

### Linux (Debian/Ubuntu)

```bash
# Install Nim (using choosenim for version management)
curl https://nim-lang.org/choosenim/init.sh -sSf | sh
export PATH="$HOME/.nimble/bin:$PATH"

# Install system dependencies (CLI)
sudo apt update
sudo apt install -y build-essential g++ git libsodium-dev libsqlite3-dev liblz4-dev libcurl4-openssl-dev

# Install GTK4 dependencies (for native GUI)
sudo apt install -y pkg-config libgtk-4-dev

# Clone and build
git clone https://github.com/gokr/buddydrive.git
cd buddydrive
nimble build        # Build CLI
nimble gui_release  # Build GTK4 GUI
```

### macOS

```bash
# Install Homebrew if needed: https://brew.sh

# Install Nim via Homebrew
brew install nim

# Or use choosenim for version management
curl https://nim-lang.org/choosenim/init.sh -sSf | sh
export PATH="$HOME/.nimble/bin:$PATH"

# Install system dependencies
brew install libsodium sqlite3 lz4 pkg-config

# Clone and build
git clone https://github.com/gokr/buddydrive.git
cd buddydrive
nimble build        # Build CLI
```

For a reproducible release build with bounded compiler jobs:

```sh
make build        # CLI to bin/buddydrive
make build-gui    # Linux GTK4 GUI to bin/buddydrive-gui
make release      # versioned tarball + checksums under release/
```

### Installing the GTK4 GUI (Linux)

After building, install with desktop integration:

```bash
nimble install_gui
```

This installs:

- `buddydrive-gui` binary to `~/.local/bin/`
- Desktop entry to `~/.local/share/applications/`
- Icons to `~/.local/share/icons/`

After installation, BuddyDrive will appear in your applications menu.

### Debian/Ubuntu Package

```bash
# Install build dependencies
sudo apt install -y build-essential g++ git libsodium-dev libsqlite3-dev liblz4-dev libcurl4-openssl-dev debhelper dpkg-dev help2man

# Build the package
make deb

# The .deb file will be in the parent directory
sudo dpkg -i ../buddydrive_*.deb
```

### Using systemd

The packaged **system** unit uses `/etc/buddydrive/config.toml` and `/var/lib/buddydrive`, not the interactive user's home. It protects home directories and only allows writes under `/var/lib/buddydrive`. Do not run it alongside a personal daemon on the same ports. Check its permissions and firewall the control port before enabling it. For the tutorial, use `buddydrive start` as your normal user instead.

```sh
systemctl status buddydrive
sudo systemctl start buddydrive
sudo systemctl stop buddydrive
journalctl -u buddydrive -f
```

## CLI Reference

### Commands

| Command | Description |
|---------|-------------|
| `buddydrive init` | Generate identity and create config |
| `buddydrive config` | Show current config |
| `buddydrive config set <key> ...` | Update runtime configuration |
| `buddydrive add-folder <path>` | Add folder to sync |
| `buddydrive remove-folder <name>` | Remove folder |
| `buddydrive list-folders` | List configured folders |
| `buddydrive add-buddy` | Add or pair with a buddy |
| `buddydrive remove-buddy <id>` | Remove buddy |
| `buddydrive list-buddies` | List paired buddies |
| `buddydrive start [--port <control-port>]` | Start sync daemon in the foreground |
| `buddydrive stop` | Ask the running daemon to shut down cleanly |
| `buddydrive status` | Show configured folders, buddies and schedules; use the control API for live results |
| `buddydrive logs` | Show recent logs |
| `buddydrive setup-recovery` | Generate and verify a 12-word recovery phrase, then sync encrypted config to the relay |
| `buddydrive recover` | Restore config and schedule takeover; run `start` separately |
| `buddydrive sync-config` | Upload the current encrypted config to the relay API only |
| `buddydrive export-recovery` | Print the public lookup key and **secret master key**, not the phrase |
| `buddydrive takeover` | Make this machine the owner of your folders at your buddies, replacing another machine |
| `buddydrive version` | Print version, build commit/time and wire protocol version |

### config set Keys

| Key | Arguments | Description |
|-----|-----------|-------------|
| `api-base-url` | `<url>` | Set API base URL for discovery and config sync |
| `relay-region` | `<region>` | Select a relay region. `local` defaults to 127.0.0.1:41722 and requires a separate TCP listener and discovery API |
| `storage-base-path` | `<path>` | Base folder for buddies without their own `buddy-storage-path` (default `~/.buddydrive/storage`) |
| `bandwidth-limit` | `<KiB/s>` | Set bandwidth limit (0 = unlimited) |
| `buddy-pairing-code` | `<buddy-id> <code>` | Set pairing code for a buddy |
| `buddy-name` | `<buddy-id> <name>` | Update the local label for a paired buddy |
| `buddy-sync-window` | `<buddy-id> <HH:MM-HH:MM\|off>` | When this machine may start a sync with the buddy (off = any time). `buddy-sync-time` is an alias |
| `buddy-sync-interval` | `<buddy-id> <30m\|2h\|1h30m\|off>` | How often to sync with the buddy (off = every 5m until first contact, then 30m) |
| `buddy-addresses` | `<buddy-id> <multiaddr[,multiaddr]\|none>` | Known addresses for a buddy, dialed before discovered ones (e.g. a buddy on your LAN) |
| `buddy-storage-path` | `<buddy-id> <path\|default>` | Folder where this buddy's backups are kept on your machine |
| `folder-append-only` | `<folder-name> <on\|off>` | Toggle folder append-only mode |

### add-folder Options

| Flag | Description |
|------|-------------|
| `--name <name>` | Friendly name for the folder |
| `--no-encrypt` | Disable the folder's encryption flag in config |
| `--append-only` | Keep existing copies at the buddy instead of updating or deleting them |
| `--buddy <id>` | Restrict to an existing buddy. Omission means **all**, including future buddies |

### add-buddy Options

| Flag | Description |
|------|-------------|
| `--generate-code` | Generate a pairing code using the current local identity |
| `--id <buddy-id>` | Buddy ID to pair with |
| `--code <code>` | Pairing code from the buddy |

### start Options

| Flag | Description |
|------|-------------|
| `--port <control-port>` | Override control API port (default 17521) |

### Current CLI Notes

- Run `init` and then `setup-recovery`; there is no combined `init --with-recovery` option.
- `start` runs in the foreground. Use a service manager or your shell to keep it running. Unknown commands and options fail with a nonzero exit code.
- `stop`, `Ctrl+C` and SIGTERM shut down cleanly: the daemon removes its discovery record and UPnP port mapping before exiting. A second `Ctrl+C` exits immediately.
- `status` shows saved configuration. Query `/sessions`, `/folders`, and `/buddies` on the control port for live results.
- `recover` restores configuration from the API only. Buddy-only recovery is not implemented; verify `sync-config` before retiring the original machine.
- `export-recovery` does not reveal the original 12-word phrase because it is not stored locally.

## Concepts

### Buddy Identity

When you run `buddydrive init`, your instance gets:

- **Buddy ID** — a UUID that uniquely identifies your BuddyDrive instance
- **Buddy Name** — a human-readable name (adjective-noun format like "purple-banana") displayed in outputs and shared during handshake

### Pairing

To sync folders with someone, you exchange Buddy IDs and then agree on **one** pairing code that both of you store:

1. Exchange Buddy IDs (shown by `buddydrive config` or the GUI)
2. One of you runs `buddydrive add-buddy --generate-code --id <their-id>`. This saves the buddy with a new code and prints the command to send them
3. The other runs that command: `buddydrive add-buddy --id <your-id> --code <pairing-code>`

In the GUIs, both of you use **Pair with Buddy**: one presses **Generate** and sends the code, the other enters it.

Both sides must store the same code. It is the shared secret for the relationship: discovery records are stored and looked up under a key derived from it, and relay fallback uses it to match the two peers. Keep it private: anyone with the code can read your buddy's published address. It does not prove who is on the other end; only buddy IDs you have added can connect.

### Recovery and Restore

BuddyDrive can store enough encrypted config in the relay to rebuild a machine later:

1. Run `buddydrive setup-recovery`
2. Write down the generated 12-word recovery phrase
3. BuddyDrive derives a master key, saves recovery metadata in `config.toml`, and syncs an encrypted config blob to the relay
4. On a replacement machine, run `buddydrive recover`, enter the same 12 words, then start the daemon to resync folders

Restore happens in two layers:

- **Config restore** — `buddydrive recover` fetches your encrypted config from the relay and writes `~/.buddydrive/config.toml`
- **File restore** — only a takeover session (scheduled by `buddydrive recover` or `buddydrive takeover`) restores stored files the owner has no index row for. A normal sync ignores such files, so a buddy cannot inject files into your folders. On an existing indexed machine, a deleted file normally stays deleted unless the folder is append-only at the storage buddy

The config snapshot contains random folder keys. Run `buddydrive sync-config` after changing folders, buddies or settings. Verify the upload before relying on recovery; file sync does not refresh the snapshot. For a self-hosted API, initialize a fresh replacement and set `api-base-url` before `recover`. Check recovered absolute paths and create empty destination directories before starting. Never test restore by deleting indexed files on the live owner.

### One Machine Per Identity

Each buddy stores your folders for one machine at a time. Machines are told apart by a machine id kept in the data directory (`machine-id`), not in `config.toml`, so a recovered config does not carry it along. The first machine to back up a folder owns it there; another machine with the same identity is refused, and the log says so, rather than both overwriting each other's backup.

When a machine replaces another one, it takes over: `buddydrive recover` does this automatically, and `buddydrive takeover` does it for a config you copied by hand. On its next sync with each buddy the new machine claims your folders, restores what they hold, and from then on the old machine is refused. Only take over from a machine you have retired.

### Folder Policies

- **Encrypted** — folder encryption flag (default true). When enabled, filenames and content are encrypted before being stored on the buddy's machine. Path encryption uses deterministic nonces (same path always encrypts the same way, enabling move detection). Content encryption uses random nonces per chunk (prevents nonce reuse across versions).
- **Append-only** — stored copies are retained when the owner edits or deletes a file. An indexed deletion is not pulled back automatically. This is not a versioned archive.
- **Buddy-specific** — an empty recipient list means all configured buddies. A nonempty list restricts the folder to those IDs. Removing the last explicit recipient leaves its ID in the list so no other buddy inherits access. Pairing that same ID again reactivates the restriction.

### Per-Buddy Sync Window and Interval

Each buddy has an optional sync window and sync interval that control when this machine initiates a connection. Incoming connections from known buddies are always accepted regardless of either. Both can also be set with Edit on a buddy in the web GUI.

```bash
buddydrive config set buddy-sync-window <buddy-id> 22:00-06:00
buddydrive config set buddy-sync-interval <buddy-id> 2h
```

An empty window means any time; a window may cross midnight. A single time such as `03:00` (the older `sync_time` form) means the half hour around it. An empty interval means every 5 minutes until the buddy has been reached once, then every 30 minutes. The interval counts from the last attempt or session, whoever dialed.

## How It Works

### Peer Discovery

1. `buddydrive init` creates a local buddy identity and config file
2. `buddydrive start` creates the libp2p node for the running session
3. The daemon publishes your address to the relay at `/discovery/<derived-key>`, where the key is derived from the pairing code and publishing buddy ID. The record includes peerId, addresses, `isPubliclyReachable`, sync time, and relay region
4. The daemon looks up configured buddies using their IDs and the shared code when a sync is due. Records refresh every four hours and expire after six. The scheduler checks once a minute
5. Deterministic initiator selection: the side without a public address initiates; if both are the same reachability, the lower buddy UUID initiates
6. It connects directly when a public TCP address is available, or via relay fallback when configured
7. Cached addresses in `state.db` are used for graceful degradation when the relay is unavailable

### Release Artifacts

`make release` packages the built CLI and GUI binaries, desktop entry, icons, man pages, README, changelog and `docs/` into a versioned tarball under `release/`, together with `SHA256SUMS`. `make deb` builds the Debian package with the systemd unit, desktop launcher and both man pages. To include an already built package in `release/`, pass its path to `sh scripts/make-release.sh ../buddydrive_<version>-1_<arch>.deb`; stale packages are never picked up automatically. None of these commands publishes or uploads anything; create and push a release tag separately when ready.

### Recovery and Transport Security

- Direct libp2p connections use Noise transport encryption
- Recovery setup derives a 32-byte master key from the 12-word phrase
- Config sync encrypts the serialized config blob with the master key before uploading it to the relay API
- An indexed local deletion normally propagates instead. A stored path the owner never had is restored only during a takeover session; a normal sync ignores it

### Sync Protocol

1. Scans folder for changes (polling-based) using streaming blake2b hash
2. Detects added, modified, deleted, and moved files (move detection via content hash matching)
3. Exchanges file lists with buddy (includes encrypted paths and content hashes)
4. Computes deltas: missing files, modified files, moves, and deletes. A file the
   buddy has and you do not is only deleted when your index shows you held that
   path before; otherwise it stays at the buddy and is restored only in a
   takeover session. That is what makes restore onto an empty replacement
   pull files down without wiping the buddy's copy, and keeps a normal sync
   from accepting files the owner never had
5. Transfers chunks (64KB, LZ4 compressed when beneficial, encrypted with random nonces)
6. The owner tracks paths and delete confirmations in SQLite. Encrypted storage uses sidecars
7. Restores verify the temporary file against the expected hash before replacement
8. File writes use atomic `.buddytmp` + `flushFile` + `moveFile` for crash safety
9. The session ends with a session-end exchange in a fixed order, so neither side
   hangs up while the other still has data in flight through a relay

### NAT Traversal

- **Public TCP address** — direct connection when `announce_addr` points to a reachable public address
- **UPnP** — automatic port forwarding attempt when no explicit `announce_addr` is set
- **Relay fallback** — used when `relay_region` is set and both sides store the same buddy `pairing_code`

### Connectivity

For direct connections, forward the configured `listen_port` on your router and set `[network].announce_addr` in `~/.buddydrive/config.toml` to a public multiaddr such as `/ip4/<public-ip>/tcp/41721`.

For relay fallback, configure relay region. The stored pairing code is reused as the relay shared secret:

```bash
buddydrive config set api-base-url https://api.buddydrive.org
buddydrive config set relay-region eu
```

## Configuration

Config file location: `~/.buddydrive/config.toml`. `BUDDYDRIVE_CONFIG_DIR` overrides the directory; `BUDDYDRIVE_DATA_DIR` defaults to it and controls databases, machine ID, logs and default storage. The example is illustrative: do not copy keys or IDs.

The daemon reloads `config.toml` when its modification time changes. The web interface can update supported settings while running. Folder sharing and schedule changes take effect on the next scan; network and storage-root changes may require a restart. `POST /config/reload` validates the file but does not replace the running daemon’s in-memory settings.

```toml
[buddy]
name = "purple-banana"
id = "a1b2c3d4-e5f6-7890-abcd-ef1234567890"

[recovery]
enabled = true
public_key = "6J8h2qFvExampleRecoveryKey"
master_key = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"

[network]
listen_port = 41721
announce_addr = "/ip4/203.0.113.10/tcp/41721"
api_base_url = "https://api.buddydrive.org"
relay_region = "eu"
storage_base_path = ""
bandwidth_limit_kbps = 0

[gui]
locale = "sv-SE"   # optional: date and number format in the web GUI; empty = the browser's language

[[folders]]
id = "f47ac10b-58cc-4372-a567-0e02b2c3d479"
name = "docs"
path = "/home/user/Documents"
encrypted = true
append_only = false
folder_key = "a1b2c3d4e5f6..."
buddies = ["buddy-id-here"]

[[buddies]]
id = "buddy-id-here"
name = "cranky-wrench"
pairing_code = "ABCD-EFGH"
sync_window = "22:00-06:00"   # optional; older configs with sync_time are still read
sync_interval = "2h"          # optional
storage_path = "/mnt/backup/cranky-wrench"
addresses = ["/ip4/192.168.1.101/tcp/41721"]   # optional, see below
added_at = "2026-04-10T12:00:00Z"
```

### Buddies on the Same Network

Discovery records only carry public addresses (plus any `announce_addr`); private LAN addresses are never published. If a buddy is on your own network, for example while testing, give each side the other's LAN address:

```bash
buddydrive config set buddy-addresses <buddy-id> /ip4/192.168.1.101/tcp/41721
```

Those addresses are dialed first. The buddy still has to be found through discovery once, since that is where its peer ID comes from.

### Where a Buddy's Files Are Kept

Every buddy gets a storage folder of its own on your machine: `storage_path` if you set one, otherwise `<storage_base_path>/<buddy-id>` (by default `~/.buddydrive/storage/<buddy-id>`). Each folder the buddy shares with you lives in a sub-folder named by its folder id, so a buddy's `docs` never mixes with your own `docs`. Encrypted folders hold only opaque `.blob` files and small `.meta` sidecars; you cannot read their names or contents. Unencrypted folders are stored as normal files you can browse.

### Data Files

| Location | Purpose |
|----------|---------|
| `~/.buddydrive/config.toml` | Static configuration (identity, folders, buddies, recovery) |
| `~/.buddydrive/state.db` | Runtime state (SQLite): `runtime_status`, `buddy_state`, `folder_state`, `cached_buddy_addrs` |
| `~/.buddydrive/index.db` | File metadata index (SQLite) |
| `~/.buddydrive/port` | Control API port (written after daemon startup) |
| `~/.buddydrive/buddydrive.log` | Log file |

## Web GUI

The daemon serves a browser-based UI on the control port. It uses the same REST API as the CLI:

- **Localhost access**: `http://127.0.0.1:<port>/` — no authentication needed
- **LAN access**: `http://<ip>:<port>/w/<secret>/` — secret path derived from buddy UUID (first 8 chars, lowercase, no hyphens)
- Assets are embedded in the binary at compile time via `staticRead` — no external files needed
- The web GUI provides folder management, buddy pairing, settings, log viewing, live session history and requested-sync status. Paths under `$HOME` are displayed as `~/...`.

## Control API

REST API served by the daemon on port `17521` by default, listening on all IPv4 interfaces for LAN access. The loopback-only test build listens on `127.0.0.1`. The actual port is written to `~/.buddydrive/port` after startup.

### Authentication

- **Localhost** (`127.0.0.1`, `::1`): No authentication required.
- **LAN**: Requests from non-localhost addresses must use a secret path prefix `/w/<secret>/`. Requests without the correct prefix receive `403 Forbidden`.

The control server uses plain HTTP and exposes sensitive data, including the recovery master key. The LAN prefix is derived from the identity, not a strong password. Restrict the port to trusted hosts; never forward it publicly.

### Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/status` | Running state, identity and build; check it before controlling a daemon |
| GET | `/buddies` | Last recorded buddy state and schedules |
| POST | `/buddies/pairing-code` | Generate pairing code |
| POST | `/buddies/pair` | Pair with a buddy (`buddyId`, `buddyName`, `code`) |
| DELETE | `/buddies/:id` | Remove a buddy |
| GET | `/folders` | Folder list with sync status |
| POST | `/folders` | Add folder |
| DELETE | `/folders/:name` | Remove folder |
| POST | `/buddies/update` | Edit name and schedule |
| POST | `/folders/update` | Edit a configured folder |
| GET | `/storage` | Cached storage totals |
| GET | `/logs` | Recent log output |
| GET | `/sessions` | Session history, counters and sync request progress |
| POST | `/daemon/stop` | Request clean shutdown |
| POST | `/sync` | Queue sync for all folders |
| POST | `/sync/:folderName` | Queue sync with buddies for this folder; the session covers applicable folders |
| GET | `/config` | Current saved configuration |
| POST | `/config` | Update selected config fields (returns `restartRequired` when needed) |
| POST | `/config/reload` | Read the file; daemon picks up changes on its next poll |

### Recovery Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/recovery/setup` | Create and save local keys; upload separately via `/recovery/sync-config` |
| POST | `/recovery/verify-word` | Verify a single word from the recovery phrase |
| POST | `/recovery/recover` | Verify words against the existing config. Use CLI `recover` for a new machine |
| GET | `/recovery` | Return recovery keys, including the secret master key |
| POST | `/recovery/export` | Return recovery keys, including the secret master key |
| POST | `/recovery/sync-config` | Manually push encrypted config to the relay API |

### Error Responses

All errors follow this format:

```json
{
  "error": "Description",
  "code": "ERROR_CODE"
}
```

Common error codes: `FOLDER_NOT_FOUND`, `BUDDY_NOT_FOUND`, `INVALID_REQUEST`, `NOT_FOUND`, `INTERNAL_ERROR`, `NO_CONFIG`, `ALREADY_SETUP`, `NOT_SETUP`, `INVALID_MNEMONIC`, `MISMATCH`, `SYNC_FAILED`

### Notes

- `POST /config` returns `restartRequired` when the daemon needs a restart for changes to take effect
- The daemon also reloads config from disk automatically when `config.toml` changes (polls mtime in the discovery loop)

## Security

### Current Security Layers

| Component | Algorithm | Purpose |
|-----------|-----------|---------|
| Direct peer transport | libp2p Noise | Encrypt direct libp2p connections |
| Folder content encryption | libsodium `crypto_secretbox` (XSalsa20-Poly1305) | Encrypt filenames and file contents stored on buddy's machine |
| Path encryption | Deterministic nonce from folderKey + path | Same path always encrypts to same ciphertext (enables move detection) |
| Chunk encryption | Random nonce per 64KB chunk | Prevents nonce reuse across file versions |
| Recovery config backup | libsodium `crypto_secretbox` | Encrypt config synced to relay |
| Pairing code | Shared secret | Match buddies, derive discovery keys, HMAC-authenticate relay records, relay fallback |
| Recovery mnemonic | Standard BIP39 (128-bit entropy + SHA-256 checksum) | Re-derive recovery metadata on a new machine; checksum catches transcription errors |
| Mnemonic-to-seed | Argon2i (`crypto_pwhash`, moderate tier) | Key derivation from mnemonic (stronger than BIP39's PBKDF2) |
| Seed-to-master key | BLAKE2b-256 | Deterministic master key from 64-byte seed |
| Public key (lookup) | BLAKE2b-256 of master key + Base58 | Relay API lookup key (not an asymmetric public key) |
| Relay API signing | Ed25519 (derived from master key) | Authenticate relay API mutations (PUT/DELETE) |
| Content hashing | BLAKE2b-256 (streaming) | File change detection, move detection, restore verification |
| Folder key generation | Random 32-byte key stored in config | Per-folder encryption key, stable across renames |
| Password hashing | Argon2i (`crypto_pwhash_str`) | Password storage with auto-upgrading parameters |

### Threat Model

**Protected against:**

- Network interception on direct libp2p connections (Noise transport)
- Buddy reading your files (encrypted filenames and content when folder encryption is enabled)
- Relay compromise for config backup (encrypted with recovery master key)
- Lost machine (recovery rebuilds config; takeover restores files)
- File corruption (restored files are verified before replacing the destination)

**Not protected against:**

- Untrusted buddies when folder encryption is disabled (`encrypted = false` shares files plaintext)
- Machine compromise (malware can read files before or during sync)
- Denial of service (attacker can prevent peer connections)

### Encryption Details

When `encrypted = true` on a folder:
- **Filenames** are encrypted with deterministic nonces derived from `folderKey + "/path/" + plaintextPath`, then base64-encoded. Same path always produces the same encrypted path, enabling move detection.
- **File content** is split into 64KB chunks, each encrypted with a random 24-byte nonce prepended to the ciphertext. Random nonces prevent nonce reuse when the same file is modified across versions.
- **Folder key** is random, stored base64-encoded as `folder_key` in `config.toml` and included in the encrypted config snapshot.
- Your buddy stores fully opaque encrypted blobs — they cannot read filenames or content.
- The content hash your buddy keeps is keyed with the folder key, so it cannot be matched against files they know. They do see each file's size, mtime and permission bits.

When `encrypted = false`:
- Files are stored plaintext on the buddy’s machine. This is still owner-controlled backup, not collaborative editing. The raw TCP relay does not provide Noise transport protection; unencrypted files are exposed on that path.
- Content hashes (blake2b-256) are still used for change detection and move detection.

### Recovery Key Derivation

The full derivation chain from the 12-word mnemonic to all derived keys:

```
12-word mnemonic (standard BIP39: 128-bit entropy + SHA-256 checksum)
  │
  ▼  Argon2i (crypto_pwhash, moderate tier, 256 MB memory)
  │  salt = "mnemonic" (padded to 16 bytes)
  │  output = 64 bytes
  ▼
seed (64 bytes)
  │
  ▼  BLAKE2b-256 (crypto_generichash)
  ▼
master key (32 bytes, hex in config.toml [recovery].master_key)
  │
  ├──► BLAKE2b-256 + Base58 → publicKeyB58 (relay lookup key, not an asymmetric public key)
  │
  ├──► Ed25519 (crypto_sign_seed_keypair) → signing keypair for relay API authentication
  │    Headers: X-BD-Verify-Key, X-BD-Version, X-BD-Timestamp, X-BD-Signature
  │
  └──► Decrypt config snapshot → retrieve random folder keys
```

BuddyDrive follows the standard BIP39 specification for mnemonic generation and validation (128-bit entropy + SHA-256 checksum), tested against official BIP39 test vectors. The key derivation step diverges from BIP39 by using Argon2i instead of PBKDF2-HMAC-SHA512 — this provides stronger resistance to GPU and ASIC attacks. The consequence is that other BIP39-compatible tools cannot derive the same master key from a BuddyDrive mnemonic.

## Relay Server

The relay enables NAT traversal and encrypted config storage. See the [buddydrive-relay repository](https://github.com/gokr/buddydrive-relay) for full details.

### Public Relay

- **TCP relay**: `relay-eu.buddydrive.org:41722` (for NAT traversal)
- **API**: `https://api.buddydrive.org` (for discovery, encrypted config storage, and relay lists)
- **Region**: Frankfurt (fra)

### Self-Hosted Relay

See the [buddydrive-relay repository](https://github.com/gokr/buddydrive-relay) for build instructions, configuration, Docker, and Koyeb deployment options.

## Troubleshooting

### Daemon won't start

```bash
buddydrive logs
buddydrive config
```

### Can't connect to buddy

1. Both peers need internet access
2. Both peers need `buddydrive start` running
3. Check stored buddies with `buddydrive list-buddies`
4. For direct mode, verify port forwarding and `announce_addr`
5. For relay mode, verify `relay-region`, `api-base-url`, and matching pairing codes

### Files not syncing

1. Check daemon logs with `buddydrive logs`
2. Check folder configuration with `buddydrive list-folders`
3. `buddydrive status` shows saved configuration. Check `GET /sessions` and `GET /folders` for failed, skipped or refused folders. An indexed deletion is not recovered by reconnecting.

### Address already in use

Set different `listen_port` values in each instance's config, and use different `--port` values when starting the daemons.

### Limits and roadmap

BuddyDrive 0.2.0 uses wire protocol version 7. Both peers must run compatible protocol 7 builds. Folder lists must fit in one 30 MiB message. The sibling relay limits sessions to 64 MiB and 30 minutes. Use direct connectivity for large transfers. See the [development plan](PLAN.md) for open work and the [architecture](architecture.md) for the session flow.
