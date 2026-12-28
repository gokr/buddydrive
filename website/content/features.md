---
title: Features
---

## Backup that stays yours

Choose one or more buddies for a folder. Each buddy stores your backup separately from their own files. Folder IDs survive renames. Two folders with the same name never merge.

- **Encrypted by default.** Your buddy stores opaque file contents and encrypted paths. File sizes, times, permissions and folder labels remain visible.
- **Incremental by content hash.** A rename reuses the existing stored copy. A changed file transfers in 64 KiB chunks, compressed with LZ4 when useful.
- **Owner-controlled deletion.** A deletion normally reaches every storage buddy. Append-only mode retains existing copies instead of updating or deleting them. It is not version history.
- **Independent schedules.** Set a sync window and interval per buddy. Incoming sessions from a known buddy are always accepted.

## Check the real result

Use the terminal, the daemon's local web dashboard, or the GTK4 desktop client on Linux. Look at per-folder status as well as the last session: a session can finish while a folder was skipped or refused. The dashboard shows live session counts, storage totals, pending sync requests, schedules and the build identifier.

## Recover on another machine

After pairing and adding folders, run `buddydrive setup-recovery`. Keep your 12 words private. Run `buddydrive sync-config` after changing settings. The API stores encrypted settings; your buddy stores the files. A new machine needs both to restore. A normal sync ignores stored files the owner has no record of; only a takeover after `recover` or `buddydrive takeover` restores them, so a buddy cannot inject files. Keep an independent backup as well.

The reproducible CLI recovery drill covers a real take-over and restore over both direct and relayed transports. It compares bytes, permissions, modification times, the rebuilt index and an unchanged follow-up sync. It runs against temporary homes and local fixture services, not your live data.

[Try the CLI walkthrough](docs.html) · [Read the security limits](security.html)
