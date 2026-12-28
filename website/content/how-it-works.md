---
title: How It Works
---

## One connection, two independent backups

Both daemons publish discovery records under a key derived from the shared pairing code and their own distinct IDs. Records contain a peer ID, advertised public addresses, reachability, schedule and relay region. They expire after six hours and refresh every four hours. Private listen addresses are not published; configure `buddy-addresses` for a LAN peer.

The peer without a public address normally initiates. If reachability is equal, the lower ID initiates. A direct connection uses libp2p Noise and Yamux. If the peers cannot connect directly, both can join a TCP relay with the same token. The relay forwards bytes; folder encryption is separate from transport security.

## Changes and storage

Each owner keeps a local SQLite index. The peers exchange folder lists, process the lower ID's folders first and then reverse roles. The owner directs moves and deletions. During a takeover session the owner requests stored files it has no index row for; a normal sync ignores them, so a buddy cannot inject files into your folders. The storage side also fetches files it needs for its own backup. Both sides exchange session-end messages before closing.

Encrypted copies live under the owner ID and folder ID in the buddy's storage directory. A `.blob` contains encrypted chunks. A `.meta` sidecar records the sealed path, keyed hash and metadata. The buddy does not need your local index.

An indexed deletion normally propagates, not restores. The owner retains a deletion record until the relevant buddies confirm. An unreadable folder is skipped rather than treated as empty.

## Losing a machine

The 12 words unlock the configuration snapshot on the API. It holds the random folder keys, paths and buddy details. After you retire the original machine, the replacement claims ownership on its first sync. Because that session is a takeover, a fresh index lets it request previously unseen stored paths from the buddy; a normal sync would ignore them. Restored files and symlinks are verified in a temporary file before replacing the destination; the rebuilt index makes a subsequent sync transfer nothing.

## Practical limits

BuddyDrive 0.2.0 uses wire protocol version 7, so both peers must run compatible protocol 7 builds. A file list must fit in a 30 MiB message. The reference relay limits sessions to 64 MiB or 30 minutes. Prefer direct connectivity for large backups. Configuration recovery from a buddy without the API is not implemented; schedule and transport edge cases are tracked in the [development plan](https://github.com/gokr/buddydrive/blob/master/docs/PLAN.md).

[CLI walkthrough](docs.html) · [Technical reference](https://github.com/gokr/buddydrive/blob/master/docs/MANUAL.md)
