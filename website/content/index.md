---
title: BuddyDrive
tagline: Backup your life, with a friend
---

## Hero Section

**Title:** Backup your life, with a friend
**Eyebrow:** Encrypted backup. No vendor in the middle.
**Description:** Back up folders encrypted on a friend's machine. Your 12-word phrase restores your configuration; your buddy supplies the files when a machine is lost. Built for direct connections, with an encrypted relay fallback.

**CTA Primary:** Install and try the walkthrough
**CTA Secondary:** See how it works

## Why BuddyDrive?

Your NAS can burn. Your external drive can fail. Ransomware can encrypt everything. Cloud backups cost money every month and keep your data on servers you do not control.

BuddyDrive makes a trusted friend your offsite backup, without giving them readable copies of your files.

- **Encrypted by default** — filenames and file contents are sealed before they leave your machine.
- **One recovery phrase** — unlock an encrypted configuration snapshot on the API, then restore files from your buddy.
- **No accounts or subscriptions** — use hardware you already own and keep control of your keys.
- **Practical restore testing** — a repeatable CLI drill backs up, retires the owner, recovers on a fresh machine and verifies the result.

## How It Works

1. **Install BuddyDrive** on both machines from source or the release package.
2. **Pair once** by exchanging IDs and one generated pairing command.
3. **Protect a folder** and save your 12 recovery words offline.
4. **Restore when needed** after retiring the old machine: recover the config, let the takeover claim ownership and verify each restored file.

## What's in 0.2.0

- Per-folder random encryption keys and deterministic encrypted paths for move detection.
- Incremental 64 KiB chunk transfers with LZ4 compression and keyed content hashes.
- Direct libp2p with Noise, or relay fallback when a direct path is unavailable.
- Web dashboard and a GTK4 desktop client on Linux.
- Append-only backup mode, per-buddy schedules and explicit ownership takeover.

The honest limits: the TCP relay does not add transport encryption, a successful session does not prove every folder was backed up, and recovery from a buddy without the API is not implemented yet. Read the [security notes](security.html) and the [development plan](https://github.com/gokr/buddydrive/blob/master/docs/PLAN.md).

## Get Started

Follow the [CLI walkthrough](docs.html), try the [one-computer recovery drill](docs.html#one-computer-recovery-drill), or browse the [features](features.html).
