# BuddyDrive architecture

A daemon owns the local identity, scans its folders and hosts storage for other identities. A single connection can carry backups in both directions. Two folders called `docs` never become one shared directory.

```mermaid
sequenceDiagram
    participant A as Owner A
    participant API as Discovery and config API
    participant R as TCP relay
    participant B as Storage buddy B
    A->>API: PUT own discovery record
    B->>API: PUT own discovery record
    A->>API: GET B's record
    alt Direct address reachable
        A->>B: libp2p Noise and Yamux, pairing stream
    else Both join relay
        A->>R: Token and proof of work
        B->>R: Same token and proof of work
        R-->>A: OK
        R-->>B: OK
    end
    A->>B: Exchange buddy IDs, check configured peers
    A->>B: Folder lists and ownership claims
    B-->>A: Stored paths and hashes
    A->>B: Moves, deletes and restore requests
    B->>A: Request missing or changed files
    A-->>B: File chunks
    B-->>A: Acknowledge transfer
    Note over A,B: Repeat for B's folders, then exchange session-end markers
```

The diagram assumes A has the lower UUID and initiates. In general the non-public side dials the public side; when their reachability is equal the lower UUID initiates. Folder processing order follows UUID, not dial direction. Each session ends with the connection closing. See [scheduling](MANUAL.md#per-buddy-sync-window-and-interval).

## Discovery and transport

Each buddy publishes under a key derived from the pairing code **and its own ID**. The API stores a discovery owner token hash for updates. Records include the current libp2p peer ID, advertised addresses, reachability, window and relay region. They expire after six hours and are refreshed every four hours. Manually configured addresses take precedence, but a peer ID must still come from discovery or cache.

Direct sync runs on `/buddydrive/pairing/2.0.0`. The separate `/buddydrive/sync/1.0.0` handler is not the file-transfer path. The relay splices TCP streams; it does not wrap them in libp2p Noise. Both paths use BuddyDrive wire version 7, with a 30 MiB message limit. Matching an ID is not independent proof of identity.

## Persistent state

- `config.toml` holds identity, buddy relationships and per-folder UUIDs and random keys. `state.db` holds operational data including cached addresses and session history.
- The owner's `index.db` tracks paths under a folder ID and normalized source location. Previously indexed paths that disappear normally propagate deletes. Confirmation records survive until every applicable buddy confirms. Stored paths the owner has no index row for are restored only in a takeover session and ignored in a normal sync. An unreadable source should be skipped, not treated as an empty folder.
- For encrypted backups the storage peer keeps sealed `.blob` frames and `.meta` sidecars under `<storage root>/<folder ID>/`, with a sibling `.owner` record. Symlinks have metadata only. Unencrypted backups use ordinary files. The storage peer does not need the owner's index.
- `machine-id` belongs to the installation, not the recovered config. `recover` schedules takeover on the replacement. Never run two active owners for the same backup.

## Recovery

`setup-recovery` and `sync-config` upload an encrypted config snapshot, not file data. `recover` retrieves the snapshot from the API and schedules a takeover. The takeover marks the session as allowed to restore stored files with no local index row; with an empty destination the owner requests them, verifies temporary files, commits them and rebuilds the index. See the [CLI tutorial](TUTORIAL.md), the [0.2.0 changelog](../CHANGELOG.md), and [remaining failure scenarios](PLAN.md).
