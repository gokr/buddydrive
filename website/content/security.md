---
title: Security
---

## What the buddy stores

By default, BuddyDrive uses libsodium secretbox (XSalsa20-Poly1305) with a random key per folder. File paths are encrypted deterministically within the folder so moves can be detected. Each content chunk uses a fresh random nonce. A keyed content hash lets the buddy compare data without seeing a plain file hash.

The storage peer can still see the folder label, approximate file count and activity, file sizes, permissions and modification times. It can withhold or destroy its copy. Keep another independent backup and test restores.

## Connections and pairing

Exchange IDs and a single pairing code privately. A code is used for discovery and as the relay token. It is not proof of the remote person's identity. Direct libp2p connections use Noise and Yamux. The TCP relay sees the matching token and forwards raw streams: **do not disable folder encryption for private data**. With `--no-encrypt`, files are readable on the buddy and exposed on the relay path.

## Recovery secrets

The 12-word phrase uses the BIP39 word list and checksum. BuddyDrive uses Argon2i and BLAKE2b for its own recovery key derivation, not standard wallet seed derivation. Encrypted configuration uploads use Ed25519-signed API mutations. The words unlock the saved config; they do not recreate random folder keys without it. Run `buddydrive sync-config` after configuration changes.

Protect `~/.buddydrive/config.toml` like the original data. It contains keys and pairing codes. `export-recovery` prints the secret master key, **not** the words. Do not share logs or terminal captures containing secrets.

## Keep the control port private

The normal daemon listens on all IPv4 interfaces on port 17521. Local requests need no password. Remote requests use a path derived from the first eight hex characters of the buddy ID. This is plain HTTP and the prefix is not strong authentication. The API can expose recovery keys and change settings. Restrict it with a firewall; never forward this port on your router.

## What backup cannot undo

Indexed deletions normally propagate. Append-only mode retains existing copies but is not version history. A buddy cannot inject files into a normal sync: stored paths with no local index record are restored only during a takeover after `recover` or `buddydrive takeover`. Neither encryption nor a recovery phrase prevents a compromised owner from changing files. A successful session is not proof that every folder was backed up. Check folder status and practice the [recovery drill](docs.html#one-computer-recovery-drill).
