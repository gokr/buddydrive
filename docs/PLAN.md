# BuddyDrive Development Plan

Project plan, architecture decisions, implementation history, and remaining work. For user-facing documentation see [MANUAL.md](MANUAL.md) and [TUTORIAL.md](TUTORIAL.md).

## Project Goal

Build BuddyDrive — a P2P encrypted folder sync tool in Nim that syncs folders with 1-2 buddies across the internet, bypassing NATs and firewalls. Also build BuddyDrive Relay — a TCP relay server and API for when direct P2P connections fail.

## Current priority: prove backup and recovery before adding features

**Release criterion:** a replacement machine can recover the last confirmed backup, byte for byte, without the original disk. A failed operation must be visible, retryable and must not destroy the last good copy. The historical phase labels below describe implementation, not release readiness. This checklist takes precedence.

For every unchecked item, first reproduce the gap with a failing test, then fix it and keep the regression. Require a positive case, a refusal or failure case, and recovery after retry or restart wherever state changes. Verify files and persistent state, not just logs or HTTP 200. Defer tray support, new packaging targets, selective sync, version history and partial-file deltas until these checks pass.

### 1. Make verification cheap and trustworthy

- [x] Replace seven unit and four integration builds with **one combined test binary** for `nimble test`. Build the real CLI separately only when needed. Limit native compiler concurrency to two by default; `--jobs:1` is the low-impact option. Keep filtering, file-by-file diagnosis, timeouts and nonzero failures.
- [ ] Track cold and repeat build time separately from test time in CI. Check the combined run against isolated runs for missing cases, leaked environment, stale indexes and port collisions. Record line/branch coverage by module; test counts are not percentages.
- [x] [Single-machine CLI drill](TUTORIAL.md#one-computer-recovery-drill): real CLI processes, separate temporary homes, ports and indexes, local KV/discovery and TCP stand-ins. The `buddyTestCli` build binds loopback, disables UPnP and shortens the relay delay to one second. Manual sync runs outside the schedule; production NAT, scheduling and TiDB are separate checks.

### 2. Protect existing backups and state

- [x] Verify files and links before replacement, reject missing machine IDs and broken owner records, report failed index inserts and recover stranded sync requests. Reject unknown CLI recipients and preserve a restricted folder’s last recipient ID on unpairing.

- [ ] Exercise empty, multi-chunk, compressible and incompressible files, permission-only changes, symlinks, path containment, rename, delete, recreate, append-only and mixed plaintext/encrypted folders. Check opaque storage, no re-upload on a rename, no transfer on a second unchanged sync and correct bandwidth limits in both directions. Existing cases cover empty files, mixed encrypted/unencrypted folders, rename without re-upload, append-only, symlinks, path containment, damaged blobs and a successful retry after a failed storage commit; permission-only changes and bandwidth limits still need dedicated coverage.
- [ ] Inject unplugged disks, disk full, rename failures, missing sidecars, dropped connections and process death mid-transfer. Preserve the previous good file, clean temporary files, fail promptly (negative ack if the stream is writable) and verify a successful retry. Existing cases cover unreadable sources, flush failures, damaged blobs and failed storage commits; final rename failures, disk-full and dropped-transport coverage remain.
- [ ] Test two storage buddies with one offline across deletes, folder renames, restarts and legacy index migration. Retain tombstones until every applicable buddy confirms. Do not silently lose `addFile` writes or adopt ambiguous legacy rows. Reject missing or conflicting machine IDs; prove explicit takeover refuses the retired machine.
- [ ] Serialize concurrent config read-modify-write and test busy write failures during live status updates. The SQLite transaction is now explicitly rolled back on failure, and stranded sync requests are replayed without losing newer requests.

### 2a. Complete restore failure handling (Phase F)

- [x] Automate `init` → pair → add folders → `setup-recovery` → `sync-config` → backup → retire original → `recover` with only the words in a fresh data directory → takeover → restore into empty folders → compare bytes, names, metadata and rebuilt index → unchanged resync. Repeat over direct and relayed transports. **Do not simulate disk loss by deleting indexed files on a running owner**: that requests deletion.
- [ ] Cover stale/corrupt config, changed folder keys and interrupted restore. Never replace a working config on failure. Implement encrypted config upload to buddies and fetch on relay failure; test successful fallback, offline buddy, invalid response and CLI persistence of the recovered config. Existing cases cover invalid words, upload without recovery enabled and the successful API round trip.

### 4. Make connectivity predictable (Phase E)

- [ ] Inject clocks, discovery and UPnP responses. Exercise public/public, CGNAT/public in both directions, neither reachable, configured LAN addresses, empty/invalid external IP and mapping cleanup. Assert who dials and which transport actually carries data. Test expired records, changed peer ID, stale cache, relay rendezvous, wrong codes and unavailable services. Move blocking discovery HTTP off the event loop; status, transfers and shutdown must stay responsive.
- [ ] Verify first-contact and repeat intervals, midnight windows, incoming sessions outside the window, manual sync, concurrent dials and redial after disconnect. Only then add transport reuse, relay-to-direct upgrade and CGNAT keepalive with bounded reconnects. Never interrupt an active transfer or run two sessions for one buddy.
- [ ] Test truncated, zero-length, oversized and stalled frames at the stream boundary, incompatible wire versions, file lists around 30 MiB and real relay limits (64 MiB/30 minutes). Report limits clearly without partial success; plan pagination/resume separately.

### 5. Verify user-facing behavior and the real relay

- [x] Remove unsupported commands/options from CLI help and stop labeling every buddy offline. Document configuration-only status, live control endpoints and recovery limitations.

- [ ] Test web and GTK pairing, editing, sync progress, refusal reporting and restart. `status` intentionally shows saved configuration; live state is in `/status`, `/sessions`, `/folders` and `/buddies`. CLI help, exit codes, version/build timestamps, manual, website, icons and dashboard captures were checked for 0.2.0.
- [ ] Run the sibling relay with proof of work and a disposable TiDB database in a required integration job. Check signed config changes, discovery ownership/expiry, rate limits, GeoIP, half-close and database outage/recovery. Require strict failures and zero skipped required cases. Keep public service checks opt-in and separate from CI.

## Release 0.2.0 checklist

- [x] Automated replacement-machine restore over direct and relayed transports.
- [x] Version 0.2.0 in `buddydrive.nimble`, Debian changelog, website and docs.
- [x] Unified `CHANGELOG.md` with added, changed, fixed and security sections.
- [x] Refreshed logo, application icons, website illustrations and real dashboard screenshot.
- [x] Release tarball and SHA256 manifest built under `release/`; Debian package built locally.
- [ ] Push commits/tags and publish the release assets on GitHub (intentionally not done without approval).

## Design Decisions

- **CLI-first, GUI later** — direct GTK4 (not Owlkettle) for the desktop GUI
- **libp2p** for P2P networking (direct transport, NAT traversal)
- **libsodium** for encryption (XSalsa20-Poly1305)
- **Relay API discovery** — replaced DHT-based discovery (DHT was unreliable)
- **Pairing code reused as relay token** — auto-generated XXXX-XXXX format
- **BIP39 wordlist 12-word mnemonic** — standard BIP39 generation (128-bit entropy + SHA-256 checksum) with Argon2i key derivation instead of PBKDF2
- **Symmetric recovery master key** from mnemonic — stored in plaintext in config.toml
- **Config encrypted** with the recovery master key before syncing to the relay; buddy copies are not implemented
- **Relay API** uses public key (Base58) as config lookup key
- **Recovery with 12 words** — no need to remember a buddy ID + pairing code
- **Direct connectivity preferred** — relay fallback is secondary
- **Automatic UPnP** — users should not have to manually configure routers
- **LZ4 compression** — for file chunks when it reduces size
- **Region-based relay selection** — user chooses region, both buddies hash token to pick same relay
- **Encrypted backup model** — files stored fully opaque on buddy's machine (filenames + content). Buddy is storage, not co-author.
- **Deterministic path encryption, random content nonces** — paths need determinism for move detection; content must not reuse nonces across versions
- **Random folder key and stable folder ID** — not folder name, so renaming a folder doesn't orphan remote data
- **Owner-authoritative move detection** — A tells B "rename X to Y"; B does not infer moves from ciphertext identity

## Key Discoveries

- **CGNAT is common** — ISP-level NAT prevents UPnP from getting public IPs (100.64.0.0/10 range)
- **Koyeb TCP Proxy** — not suitable for multi-instance relay due to lack of session affinity
- **`fmReadWrite` truncates** — use `fmReadWriteExisting` for subsequent chunks
- **`reversed()` returns `seq[char]`** — base58 encoding needed manual reversal
- **`crypto_generichash` returns `seq[byte]`** — not `string`, requires explicit `byte()` casts
- **Chronos async enforces GC-safety** — `parsetoml.parseFile` must be wrapped with `{.cast(gcsafe).}:`
- **Chronos async enforces exception tracking** — calls that can raise `SodiumError` must be wrapped in `try/except`
- **`curly` requires `--mm:arc/orc` and `--threads:on`** — timeout is per-request, not on client
- **Nim's `std/hashes.hash` is 64-bit non-cryptographic** — not suitable for cross-machine comparison; replaced with crypto_generichash streaming
- **Deterministic content nonces are unsafe** — reusing a nonce with different plaintext under the same key breaks XSalsa20-Poly1305. Content nonces must be random. Only path encryption can use deterministic nonces (same path always encrypts the same way, and path content doesn't change between versions).

## Implementation History

### Phase 1: Core Infrastructure — COMPLETE

- Project structure, nimble package, config.nims
- CLI framework with subcommands
- TOML config read/write with atomic writes
- Name generation, UUID generation, pairing code generation

### Phase 2: libp2p Networking — COMPLETE

- libp2p node creation with TCP transport, Noise security, Yamux multiplexer
- Relay API discovery with HMAC authentication (replaced DHT)
- Direct peer connection tested

### Phase 3: Buddy Pairing — COMPLETE

- Pairing handshake implemented
- Buddy verification against config
- BuddyConnection tracking in daemon

### Phase 4: File Sync (v1 — to be replaced) — COMPLETE

- File scanner with change detection (polling-based)
- SQLite file index
- Chunk-based file transfer (64KB)
- Session-based sync coordination
- LZ4 compression

### Phase 5: Encryption — COMPLETE

- libsodium secretbox for content
- Password-based key derivation
- Encrypted filename support (exists in crypto.nim but not wired)

### Phase 6: Debian Packaging — COMPLETE

### Phase 7: Relay Server — COMPLETE

### Phase 8: Relay-backed config recovery — IMPLEMENTED (see Phase F)

### Phase 9: Crash Safety — PARTIALLY COMPLETE

- [DONE] Atomic writes: temp file (`.buddytmp`) + flushFile + closeFile + moveFile
- [DONE] Startup cleanup of leftover `.buddytmp` files
- [DONE] flushAndClose with test-only failure mode

### Phase 10: Discovery Migration — COMPLETE

---

## Current Sync Model

The new sync model (described below) is now **largely implemented**. The original v1 sync had fundamental issues that have been fixed:

1. ~~**No encryption at rest**~~ — **FIXED**: `FolderConfig.encrypted` is wired into the transfer path. Filenames are encrypted with deterministic nonces, content chunks with random nonces. `encryptedPath` is computed from the plaintext path via `encryptPath()`.

2. ~~**Broken hash function**~~ — **FIXED**: `scanner.nim` uses `hashFileStream()` — a streaming blake2b hash via `crypto_generichash_init/update/final` reading 64KB chunks. Never loads full file into memory.

3. ~~**No move detection**~~ — **FIXED**: `scanChanges` detects moved files (same content hash at a new path when the old path disappears). `msgMoveFile` is sent/received in the sync session.

4. **Delete propagation** — owners retain pending deletes until every storage buddy confirms.

5. **Comparison** — storage compares content hashes and metadata against the owner listing.

6. **Scheduling** — per-buddy windows and intervals replace the global window.

7. ~~**Initiation problem**~~ — **FIXED**: `shouldInitiate()` implements deterministic initiator selection: the side without a public address initiates; if both same reachability, lower buddy UUID initiates.

8. ~~**Incoming rejected during closed window**~~ — **FIXED**: `handleIncomingConnection` accepts all incoming connections from known buddies regardless of sync time. Sync time controls initiation only.

### Remaining Limitations

- **Buddy-backed config fetch** — `syncConfigToBuddy()` and `fetchConfigFromBuddy()` are not implemented yet. Recovery currently only works via the relay path.
- **Long-lived CGNAT connections** — The CGNAT side does not yet maintain persistent/keepalive connections. It reconnects on each sync cycle.
- **Connection upgrade** — When a direct connection arrives and a relay connection already exists for that buddy, the relay connection is not yet automatically replaced.
- **Large folder listings** — File list exchange uses a single framed message (30MB max). Pagination or streaming is deferred.

---

## New Sync Model — Design (Implemented)

### Core Principle

BuddyDrive is primarily a **backup tool**: my files are stored encrypted on my buddy's machine. My buddy is lending me disk space, not co-authoring files. The buddy cannot read my filenames or content. A secondary sharing mode stores files plaintext at the buddy; it is still owner-controlled backup.

### Folder Key — Stable Identity

`newSyncFolder` assigns a UUID and a separate random 32-byte key, independent of recovery. Renaming a folder keeps both. The encrypted config snapshot contains the keys; the words cannot regenerate them on their own.

```toml
[[folders]]
id = "f47ac10b-58cc-4372-a567-0e02b2c3d479"   # stable, never changes
name = "docs"                                   # display name, can change
path = "/home/user/Documents"
folder_key = "a1b2c3..."                        # base64-encoded random key
encrypted = true
append_only = false
buddies = ["buddy-id-here"]
```

### Path Encryption — Deterministic

Every relative path (e.g., `photos/2024/vacation.jpg`) is encrypted to an opaque string before being sent to the buddy. The buddy uses a hash of the encrypted path as the blob name. The owner can reverse this because they have the folder key.

Deterministic nonce derivation ensures the same path always encrypts to the same ciphertext. This is safe because the plaintext (the path string) does not change between versions of the file at that path:

```
nonce = crypto_generichash(folderKey + "/path/" + plaintextPath, NonceSize)
encryptedPath = base64(crypto_secretbox_easy(folderKey, plaintextPath, nonce))
```

This makes path comparison possible: same plaintext path → same encrypted path. Moved file → new encrypted path. Move detection works because the owner can tell B "the content at encrypted_path_X is now at encrypted_path_Y."

### Content Hash — Streaming

Replace `hashFile` with a streaming blake2b hash that never loads the full file into memory:

```nim
proc hashFileStream(path: string): array[32, byte] =
  let state = crypto_generichash_init(key = "", hashlen = 32)
  let f = open(path, fmRead)
  var buf = newSeq[byte](64 * 1024)
  while true:
    let n = f.readBytes(buf, 0, buf.len)
    if n == 0: break
    crypto_generichash_update(state, buf[0 ..< n])
  f.close()
  crypto_generichash_final(state, 32)
```

This hashes files of any size (movies, databases) in 64KB chunks. The hash is of **plaintext content** and is used for:
- Local change detection (same path, different hash → modified)
- Move detection (same hash at new path → renamed)
- Sync identity sent to B (so B can recognize "same content, different encrypted_path" for moves)

### Chunk Encryption — Random Nonces

Each chunk is encrypted with the folder key using a **random nonce**. The nonce is prepended to the encrypted chunk before transmission:

```
nonce = randombytes(NonceSize)                # 24 bytes, random per chunk
encryptedChunk = nonce || crypto_secretbox_easy(folderKey, chunkData, nonce)
```

Random nonces are required because the same (file, offset) pair may contain different plaintext across versions. If a file at `/photos/vacation.jpg` is edited, the chunk at offset 0 now has different content. A deterministic nonce would reuse the same nonce with different plaintext under the same key — a catastrophic break for XSalsa20-Poly1305.

The overhead is 24 bytes (nonce) per 64KB chunk — negligible. B stores `nonce || ciphertext` as the on-disk blob. B does not need to understand the nonce; it's just opaque bytes.

For unencrypted (sharing) folders, no chunk encryption is applied.

### Owner Index (A) — Local SQLite Cache

The owner rebuilds the index after a full restore. During normal operation it is also the record of previously held paths and pending deletes. Losing it can cause deleted files to reappear.

See `sync/index.nim` for the current schema. `(folder, path)` is unique, where `folder` includes the stable folder ID and normalized source location. The local index stores plaintext content hashes. `delete_confirmations` tracks which buddies have acknowledged deletes.

### Storage Layout (B) — Self-Describing, No Index Needed

Each buddy gets its own storage root on B's machine, chosen by B:

- `[[buddies]] storage_path`, if set
- otherwise `<storage_base_path>/<buddy-uuid>`, or `~/.buddydrive/storage/<buddy-uuid>` when `storage_base_path` is empty

Each folder that buddy shares lives under `<root>/<folder-id>/`. Folders are keyed by the owner's folder id, never by name, so the owner's `docs` cannot collide with B's own `docs`, and a rename does not orphan anything.

**Encrypted folders** are stored as opaque blobs:

```
<root>/<folder-id>/<hh>/<h>.blob   -- the owner's chunks, still sealed
<root>/<folder-id>/<hh>/<h>.meta   -- JSON: encryptedPath, keyed content hash, size, mtime, mode, sealed symlink target
```

`<h>` is the first 32 hex characters of blake2b(encrypted path), so file names reveal nothing and stay short (an encrypted path can exceed the 255-byte file name limit). A blob is the sequence of `[u8 compression][u32 plaintext length][u32 payload length][nonce || ciphertext]` frames exactly as the owner sent them; restore streams them back unchanged. A move renames the blob and rewrites the small sidecar. Symlinks have a sidecar only.

**Unencrypted (sharing) folders** are stored as ordinary files at their plaintext paths, so B can browse them.

Every path that arrives from a buddy goes through `safeJoin`, which refuses absolute paths, `.`/`..` components and parents that are symlinks.

The storage side keeps no index: the sidecars are the record, so B's filesystem plus A's folder key is everything a restore needs. (The old `storage_files` table is dropped from `index.db` by schema v5.)

B does not compute its own hash of the encrypted blob. Instead, B stores the `content_hash` as reported by A. This is the simplest model: A is the authority on content identity. B trusts A for the hash value. This avoids the problem of ciphertext being non-deterministic (random nonces), which would make any ciphertext-based hash useless for content comparison.

The storage side does not independently hash ciphertext. Bit-rot verification is not implemented.

### Change Detection — Owner Scan

On each scan, the owner:

1. Walks the folder directory
2. For each file, computes `content_hash` (streaming blake2b) and `encrypted_path` (deterministic encryption)
3. Compares against index:
   - New path not in index → **added**
   - Same path, different `content_hash` → **modified**
   - Path in index but not on disk → **deleted**
   - Same `content_hash` at new path, old path gone → **moved** (just a rename, no re-transfer)

### Sync Protocol — Session Flow

**Initiator** (deterministically chosen, see below) connects to the other buddy. Both directions of sync happen over the single connection.

#### Step 1: Exchange File Lists

Both sides send their file lists for shared folders. Each list carries the folder id, display name and the encrypted/append-only flags. For encrypted folders the plaintext path is left empty and symlink targets are sealed:

**Owner → Storage**: list of `(encrypted_path, content_hash, size)` per folder
**Storage → Owner**: list of `(encrypted_path, content_hash, size)` per folder

The owner sends encrypted paths and content hashes; for encrypted folders the hash is keyed with the folder key (`keyedContentHash`), so B cannot match it against files it already knows. Backups made before that hold the plain hash: the owner sends `msgRehash` with the keyed one for every file it still has, so nothing is uploaded again. B returns the stored hash from the sidecar; A decides which files moved.

For unencrypted (sharing) folders, `encrypted_path == path` and no encryption is applied.

#### Step 2: Compute Deltas

Each side compares its list against the other's:

**Owner side** (what A needs to tell B):
- B missing an `encrypted_path` that A has → upload to B
- Same `encrypted_path`, different `content_hash` → re-upload (modified file)
- A has `content_hash` at a new `encrypted_path`, B has same `content_hash` at the old `encrypted_path` → send MoveFile instruction to B (B renames on disk, no data transfer)
- B has a path A previously held and deleted → propagate the deletion unless append-only

**Storage side**: compares its stored paths with the owner's list. Paths that the owner has never indexed are requested for restore.
In a takeover session the owner requests previously unseen stored paths; a normal sync ignores them. Move detection is **owner-authoritative**: the owner tells the storage side to rename. Storage does not infer moves on its own. This is the simplest and most secure model — A is the authority on what its files are named and where they live.

For the primary backup use case, the flow is typically one-directional: A pushes to B. But the protocol is symmetric — restore is just A requesting files from B.

#### Step 2½: Who Goes When

After the lists are exchanged, the folders of the buddy with the lower UUID are synced first, then the other buddy's. Per folder, the owner goes first (list paths, moves, deletes, restores, `SyncDone`), then the storage side fetches what it is missing and ends with `SyncDone`. The conversation is strictly alternating, which an unbuffered transport needs.

A stored path the owner does not have is deleted only when the owner's index shows it once held it; otherwise it stays at the buddy and is restored only in a takeover session. A normal sync ignores it, so a buddy cannot inject files. Append-only folders keep their index rows for deleted files, so the archive copy stays at the buddy without coming back.

#### Step 3: Transfer

- **Uploads**: owner encrypts each chunk on-the-fly with a random nonce before sending. B stores `nonce || ciphertext` directly to disk.
- **Downloads** (restore): B sends `nonce || ciphertext` chunks. A extracts the nonce, decrypts, writes plaintext.
- **Moves**: B renames the blob and rewrites its sidecar without retransferring the contents.
- **Deletes**: B removes the stored file and its metadata when instructed by A.

#### Step 4: Update Indexes

The owner updates SQLite; encrypted storage uses blobs and sidecars. Keep deletion records until every applicable buddy has confirmed.

### Deterministic Initiator Selection

Both sides must agree on who initiates the connection. The rule:

`shouldInitiate` compares reachability first: a non-public peer initiates against a public peer. Otherwise lower buddy UUID initiates. A falling-back relay join is the subsequent option when a direct address is unavailable.

The key insight for CGNAT: the side behind CGNAT *must* be the one to dial out, because the public side cannot reach it. This is the opposite of what you'd expect — the reachable side accepts, the unreachable side initiates.

Both sides can compute this from the discovery records. Each side knows its own reachability and can see the other's advertised addresses in the discovery record.

**Reachability signal in discovery**: each side publishes whether it considers itself publicly reachable. This is a hint, not a guarantee — stale UPnP or misconfigured `announce_addr` can make it wrong. When direct dial fails, the initiator falls back to relay and logs a diagnostic so the user can fix their configuration.

```json
{
  "peerId": "...",
  "addresses": ["..."],
  "relayRegion": "eu",
  "isPubliclyReachable": true,
  "syncTime": "03:00"
}
```

### Per-buddy scheduling

`sync_window = "22:00-06:00"` limits initiation only; empty means any time. Legacy `sync_time` means ±15 minutes. `sync_interval` defaults to 5 minutes until first contact, then 30 minutes. The scheduler checks once a minute. A waiting buddy checks at least every ten minutes within its window for relay rendezvous. Manual sync bypasses the window and initiator rule. A second session during an active sync is turned away.

### Long-Lived Connections for CGNAT

The less-reachable side (CGNAT) should maintain a persistent or keepalive connection to the public side rather than reconnecting at each `sync_time`. This avoids repeated relay fallback when the CGNAT side can't be dialed. The connection stays open and sync happens over it whenever the sync_time triggers. If the connection drops, the CGNAT side redials promptly.

### CGNAT Connection Flow

Buddy A (CGNAT, no public address) and Buddy B (public):

1. Discovery: A omits private listen addresses and publishes `isPubliclyReachable: false`. B publishes public address + `isPubliclyReachable: true`.
2. Both sides compute initiator: A does not have a public address, so A initiates (it dials B directly).
3. A connects to B. B accepts the incoming connection.
4. Both directions of sync happen over the single connection.

If A's direct dial to B fails (misconfigured address on B's side), A falls back to relay and logs a diagnostic suggesting B verify its `announce_addr`.

### Restore Flow

On a replacement machine with only the 12-word phrase:

1. `buddydrive recover` → derive master key → fetch encrypted config from relay → write config.toml
2. Config gives: random folder keys from the snapshot, buddy IDs, pairing codes
3. A connects to B (initiator rule applies)
4. A sends `list_paths` request for each folder
5. B responds with list of `(encrypted_path, content_hash, size)` for A's files
6. A decrypts each `encrypted_path` → plaintext path
7. On a replacement with an empty folder and fresh index, A requests stored paths it has never seen. Existing local edits are not a request for older content.

8. A decrypts received chunks on-the-fly, writes to plaintext path
9. Regular files are verified in a temporary file before replacing the destination. The index records restored files.

No index blob needed. B's filesystem + A's folder key = complete restore.

### Unencrypted Sharing Mode

When `FolderConfig.encrypted = false`:
- `encrypted_path == path` (no encryption)
- Content is transferred plaintext
- B can browse and read the files
- Same sync protocol, just skip the encrypt/decrypt steps
- `content_hash` is still blake2b-256 of plaintext (same as encrypted mode)

This is intended for sharing with a trusted storage buddy. The primary use case is encrypted backup.

### Known Limitations (v1)

- **Large folder listings**: the file list uses one framed message (30 MiB max). The number of entries depends on encoded path and metadata sizes. Pagination or streaming of file lists is deferred to a future iteration.
- **Reachability signal**: `isPubliclyReachable` is a best-effort hint. Stale UPnP or bad `announce_addr` can make it wrong. The initiator falls back to relay on direct-dial failure and logs diagnostics.

---

## Cryptography Details

This section documents every cryptographic algorithm, its parameters, and the reasoning behind each choice.

### Algorithm Inventory

| Component | Algorithm | Library Call | Parameters |
|-----------|-----------|-------------|------------|
| Symmetric encryption | XSalsa20-Poly1305 | `crypto_secretbox_easy` / `crypto_secretbox_open_easy` | Key: 32 bytes, Nonce: 24 bytes, MAC: 16 bytes |
| Content hashing | BLAKE2b-256 | `crypto_generichash` | Output: 32 bytes, streaming via init/update/final |
| Key derivation (recovery) | Argon2i | `crypto_pwhash` | Salt: 16 bytes, Output: 64 bytes, `opslimit_moderate`, `memlimit_moderate` |
| Key derivation (password) | Argon2i | `crypto_pwhash` | Salt: 16 bytes, Output: 32 bytes |
| Password hashing | Argon2i | `crypto_pwhash_str` / `crypto_pwhash_str_verify` | libsodium defaults (auto-upgrade) |
| Master key derivation | BLAKE2b-256 | `crypto_generichash` | Input: 64-byte seed, Output: 32 bytes |
| Folder key derivation helper (not used by `add-folder`) | BLAKE2b-256 | `crypto_generichash` | Input: `masterKey + "/folder/" + folderId`, Output: 32 bytes |
| Path nonce derivation | BLAKE2b | `crypto_generichash` | Input: `folderKey + "/path/" + plaintextPath`, Output: 24 bytes (NonceSize) |
| Public key derivation | BLAKE2b-256 + Base58 | `crypto_generichash` + `base58Encode` | Input: 32-byte masterKey, Output: Base58 string (lookup key, not an asymmetric public key) |
| Signing keypair | Ed25519 | `crypto_sign_seed_keypair` | Seed: 32-byte masterKey |
| API signatures | Ed25519 | `crypto_sign_detached` | Canonical message: method + lookupKey + verifyKeyHex + version + timestamp + body |
| Key generation | XSalsa20-Poly1305 keygen | `crypto_secretbox_keygen` | Output: 32-byte random key |
| Asymmetric keypair | Curve25519 | `crypto_box_keypair` | Used for future extensions |
| Nonce generation | `randombytes` | `randombytes(24)` | 24 bytes of cryptographically secure randomness |

### Recovery Key Derivation Chain

The full derivation from mnemonic to all derived keys:

```
12-word mnemonic (standard BIP39: 128-bit entropy + SHA-256 checksum)
  │
  ▼  crypto_pwhash (Argon2i)
  │  salt = "mnemonic" (UTF-8, padded to 16 bytes with byte indices)
  │  opslimit = crypto_pwhash_opslimit_moderate()
  │  memlimit = crypto_pwhash_memlimit_moderate()
  │  output = 64 bytes
  ▼
seed (64 bytes)
  │
  ▼  crypto_generichash (BLAKE2b-256)
  │  input = seed (64 bytes)
  │  output = 32 bytes
  ▼
master key (32 bytes, stored as hex in config.toml [recovery].master_key)
  │
  ├──► crypto_generichash(masterKey, 32) + base58Encode
  │    → publicKeyB58 (lookup key for relay API, NOT an asymmetric public key)
  │
  ├──► crypto_sign_seed_keypair(masterKey)
  │    → Ed25519 signing keypair (for relay API authentication)
  │    → verify key hex used in signed headers (X-BD-Verify-Key, X-BD-Signature)
  │
  └──► decrypt the config snapshot → retrieve random folder keys
```

### Mnemonic Generation — Standard BIP39

BuddyDrive generates mnemonics following the **standard BIP39 specification**:

1. Generate 128 bits of cryptographically random entropy
2. Compute SHA-256 checksum of the entropy
3. Append the first 4 bits of the checksum to the entropy (132 bits total)
4. Encode the 132 bits as 12 words using the BIP39 English wordlist (11 bits per word)
5. Validation verifies word count, word membership, **and checksum** — many transcription errors are detected

This matches the BIP39 reference implementation (tested against official test vectors from the python-mnemonic repository).

**Key derivation divergence from BIP39**: While mnemonic generation and validation follow the BIP39 spec, the mnemonic-to-seed step uses **Argon2i** (via libsodium's `crypto_pwhash`) instead of BIP39's standard PBKDF2-HMAC-SHA512. Argon2i is more resistant to GPU and ASIC attacks than PBKDF2. This means BIP39-compatible tools cannot derive the same master key from the same mnemonic — only BuddyDrive can recover keys from its mnemonics.

### Argon2i Parameters for Recovery

The recovery key derivation uses `opslimit_moderate` and `memlimit_moderate`, which is the middle tier in libsodium. libsodium defines three tiers:

| Tier | Opslimit | Memlimit | Approximate cost |
|------|----------|----------|-------------------|
| Interactive | 2 | 67108864 (64 MB) | ~100ms on modern hardware |
| Moderate | 3 | 268435456 (256 MB) | ~500ms on modern hardware |
| Sensitive | 4 | 1073741824 (1 GB) | ~3s on modern hardware |

**Current choice**: Moderate tier. This provides a meaningful defense against GPU-based brute force while keeping recovery time under ~500ms — acceptable for a one-time operation on the user's machine. The interactive tier (the previous default) was too weak for a key that protects all synced data.

**Salt construction**: The salt is the UTF-8 string `"mnemonic"` padded to 16 bytes (the `crypto_pwhash_saltbytes()` length) by filling remaining bytes with their index value (`salt[i] = byte(i)` for `i >= 8`). This is a fixed salt, which means the same mnemonic always produces the same seed. This is necessary for deterministic recovery but means the salt is not a defense against precomputation — it is the same for all BuddyDrive users.

### Deterministic vs. Random Nonces

**Path encryption** uses deterministic nonces derived from `BLAKE2b(folderKey + "/path/" + plaintextPath)` truncated to 24 bytes. This is safe because:
- The plaintext (the path string) does not change between versions of a file at that path
- Same path always encrypts to the same ciphertext, enabling move detection
- The folder key provides domain separation — different folders produce different nonces even for the same path

**Chunk encryption** uses random 24-byte nonces, prepended to the ciphertext. This is required because:
- The same (file, offset) pair may contain different plaintext across file versions
- A deterministic nonce would reuse the same nonce with different plaintext under the same key — catastrophic for XSalsa20-Poly1305
- The 24-byte nonce space (2^192) makes collision probability negligible

### Ed25519 Signing for Relay API

The relay API mutations (PUT, DELETE) are authenticated with Ed25519 signatures derived from the master key:

1. `deriveSigningKeyPair(masterKey)` → `crypto_sign_seed_keypair(masterKey)` produces an Ed25519 keypair
2. The canonical message is: `METHOD\nlookupKey\nverifyKeyHex\nversion\ntimestamp\nbody`
3. Headers: `X-BD-Verify-Key` (hex verify key), `X-BD-Version`, `X-BD-Timestamp`, `X-BD-Signature` (hex detached signature)

The relay verifies signatures using the verify key previously stored alongside the encrypted config. This ensures only the key owner can mutate or delete their config blob.

### Password Hashing

`hashPassword` and `verifyPassword` use `crypto_pwhash_str` / `crypto_pwhash_str_verify`, which implement Argon2i with libsodium's default auto-upgrading parameters. Each hash includes its own random salt and parameter set, so hashes generated at different times may use different parameter levels.

---

## Implementation Plan

### Phase A: Crypto Foundation — COMPLETE

**Files**: `crypto.nim`, `types.nim`, `config.nim`

1. **Streaming content hash** — `hashFileStream(path: string): array[32, byte]` using `crypto_generichash_init/update/final` — DONE
2. **Deterministic path encryption** — `encryptPath(plainPath, folderKey): string` and `decryptPath(encPath, folderKey): string` using derived nonce — DONE
3. **Chunk encryption with random nonces** — `encryptChunk(data, folderKey): seq[byte]` (random nonce, prepended) and `decryptChunk(data, folderKey): seq[byte]` (extracts nonce from prefix) — DONE
4. **Folder key derivation helper (not the creation path)** — `deriveFolderKey(masterKey, folderId): string` — DONE
5. **Add folder ID and folder key to config** — `FolderConfig` has `id: string` (UUID) and `folderKey: string` fields. `add-folder` generates both. — DONE
6. **Remove old `hashFile`** — deleted the broken `std/hashes`-based function from scanner.nim — DONE
7. **Remove old `encryptFilename`/`decryptFilename`** — replaced with the new deterministic `encryptPath`/`decryptPath` — DONE

### Phase B: Index Redesign — COMPLETE

**Files**: `index.nim`, `types.nim`

1. **New owner schema** — `files` table with `path`, `encrypted_path`, `hash` (content_hash), `size`, `mtime`, `synced`, `last_sync`, `mode`, `symlink_target`. Indexes on `content_hash` and `encrypted_path`. — DONE
2. **New storage schema** — `storage_files` table with `encrypted_path`, `content_hash`, `size`, `mode`, `symlink_target`, `owner_buddy`. Index on `content_hash + owner_buddy`. — DONE, later removed (schema v5): the storage side keeps sidecar files instead
3. **Index API** — `getFileByHash`, `addStorageFile`, `getStorageFile`, `listByOwner`, `getFileByEncryptedPath`, `updateStoragePath` — DONE
4. **Migration** — schema versioning with v1→v2→v3 upgrades — DONE

### Phase C: Scanner Rewrite — COMPLETE

**Files**: `scanner.nim`

1. **Use streaming hash** — `scanFile` calls `hashFileStream` — DONE
2. **Compute encrypted_path** — `scanFile` computes `encrypted_path` via `encryptPath` — DONE
3. **Move detection** — `scanChanges` checks for same `content_hash` at a new path when the old path disappears, marks as `fcMoved` — DONE

### Phase D: Sync Protocol Update — COMPLETE

**Files**: `messages.nim`, `protocol.nim`, `transfer.nim`, `session.nim`

1. **Update FileList message** — includes `content_hash` and `encryptedPath` in `FileEntry` — DONE
2. **Add ListPaths message** — `msgListPathsRequest`/`msgListPathsResponse` for restore — DONE
3. **Add MoveFile message** — A tells B to rename an encrypted_path — DONE
4. **Add DeleteFile message handling** — `msgFileDelete` is sent and handled — DONE
5. **Encrypt chunks on send** — `sendFileData` encrypts each chunk with random nonce — DONE
6. **Decrypt chunks on receive** — `receiveFileData` extracts nonce and decrypts — DONE
7. **Session flow** — `syncBuddyFolders` handles both push (backup) and pull (restore) with move/delete support — DONE
8. **Unencrypted shortcut** — when `folder.encrypted == false`, skip encrypt/decrypt steps — DONE
9. **Hash verification** — `verifyRestoredFile` checks hashes and metadata on the temporary file; `receiveFileData` commits the regular file only after it passes — DONE
10. **Delete vs never-had** — `pruneConfirmedDeletes` preserves the history needed to distinguish deletions from restores across buddies — DONE
11. **Append-only honours deletes** — `deleteLocalFile` refuses to remove files in an append-only folder — DONE
12. **Session-end handshake** — `msgSessionEnd` closes a session in a fixed order: the side with the lower UUID sends it and waits for the buddy's, the other side answers and then waits for the buddy to hang up first. Before this, whoever finished first closed straight away; a relay drops whatever it still has buffered when one half closes, so the other side saw a truncated stream and reported failure on a sync that had already transferred everything. Only reproducible over a real link — on loopback the bytes are always flushed already. The exchange is deliberately alternating rather than simultaneous, which would deadlock on an unbuffered transport. A buddy that predates the message just costs a timeout — DONE

### Phase E: Connection & Scheduling — IMPLEMENTED WITH REMAINING WORK

**Files**: `daemon.nim`, `types.nim`, `config.nim`, `p2p/discovery.nim`

1. **Per-buddy window and interval** — `BuddyInfo.syncWindow` and `syncInterval`, config read/write, `shouldAttemptBuddySync` — DONE
2. **Discovery record extension** — `isPubliclyReachable: bool` and `syncTime: string` published in record — DONE
3. **Deterministic initiator** — `shouldInitiate()` implements the CGNAT-correct rule — DONE
4. **Remove incoming rejection** — `handleIncomingConnection` always accepts from known buddies — DONE
5. **Scheduled dialing** — `connectToBuddies` respects per-buddy windows and intervals — DONE
6. **Connection reuse** — checks for existing transport connections before new dial — NOT YET
7. **Connection upgrade** — replace relay with direct when possible — NOT YET
8. **Long-lived CGNAT connections** — keepalive and prompt redial — NOT YET

### Phase F: Restore — PARTIALLY COMPLETE

**Files**: `cli.nim`, `daemon.nim`, `p2p/protocol.nim`, `p2p/messages.nim`

1. **ListPaths protocol** — `msgListPathsRequest`/`msgListPathsResponse` — DONE
2. **Restore flow in daemon** — previously unseen paths requested from buddy only in a takeover session; indexed deletions are not restores — DONE
3. **Hash verification on restore** — before committing a regular file — DONE
4. **Index rebuild** — restored files are recorded in the owner index; a fresh scan also populates it — DONE
5. **Buddy-backed config fetch** — `fetchConfigFromBuddy()` not implemented yet — NOT YET

### Test coverage (2026-12-28)

| Repository / suite | Files | Verified cases (client after drill; relay baseline) |
|---|---:|---:|
| BuddyDrive unit | 17 | 398 passed |
| BuddyDrive integration | 8 | 29 passed |
| Relay unit (GeoIP, discovery ownership) | 2 | 13 passed |
| Relay TCP (matching, half-close) | 1 | 2 passed |
| Relay KV API | 1 | **12 skipped, not passes** |

The client suite covers crypto, recovery primitives, config, scanning, indexing, messages, policy, control, ownership, crash safety and sync sessions. Integration covers the CLI disaster recovery drill, CLI flows, config round trips, shutdown, direct libp2p, pairing, relay fallback and relay file sync. `tests/support/test_relay.nim` and `kv_stub.nim` are stand-ins, not the production server and database. The drill checks file bytes, mode, mtime, ownership, index and an unchanged resync separately from the configuration round trip.

Run `nimble test` or `make test`; `nimble testUnit` and `nimble testIntegration` select one group. With dependencies installed, the direct equivalent is:

```sh
nim c --parallelBuild:2 --hints:off -o:testresults/testrunner tests/testrunner.nim
testresults/testrunner pattern all --jobs:2
```

Before the new cases, the combined runner reproduced all 420 client test results in 119 s with a warm cache (79 s running tests), including relay tests while 41722 was occupied. The fixture now advertises a free port via `/relays/test`. Run `sh tests/test_runner.sh` to verify build count and failure propagation.

The old 14-core run took 793 s for unit and 295 s for integration, including repeated compilation of libp2p and its native dependencies. Compare equivalent cache states, not just wall times. The scenario checklist above defines the remaining coverage; a green count alone does not close Phase G.

## Public Relay

- **TCP relay**: `relay-eu.buddydrive.org:41722`
- **API**: `https://api.buddydrive.org`
- **Region**: Frankfurt (fra)

To deploy your own relay, see the [buddydrive-relay repository](https://github.com/gokr/buddydrive-relay).

## Infrastructure Status

Checked 2026-12-28: `/health` reported database up, `/relays/eu` returned the TCP endpoint, and two isolated instances on one machine completed an encrypted backup via public discovery and the EU relay. Local stand-ins also worked. Neither run proved a full replacement-machine restore or identified the deployed commit.

### Outstanding

- **`https://relay-eu.buddydrive.org` has no certificate** and fails the TLS
  handshake with `tlsv1 alert internal error`. Nothing depends on it: the client
  only speaks raw TCP to port 41722 on that host, which works. Worth removing
  from Caddy or giving a certificate, so it stops looking like an outage.
- Verify the deployed relay includes `9fee83f` (drain buffered bytes on half-close). This passed locally; an ordinary successful sync does not prove which version is deployed.
