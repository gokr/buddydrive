import std/strutils

const buildCommit {.strdefine.} = ""
  ## Set with -d:buildCommit=<id> where the source is not a git checkout,
  ## such as a Debian source package.

proc nimbleVersion(): string {.compileTime.} =
  for line in staticRead("../../buddydrive.nimble").splitLines():
    let parts = line.split("=", 1)
    if parts.len == 2 and parts[0].strip() == "version":
      return parts[1].strip().strip(chars = {'"'})
  "unknown"

proc gitCommit(): string {.compileTime.} =
  let (commit, code) = gorgeEx("git rev-parse --short=7 HEAD")
  if code != 0:
    return "unknown"
  result = commit.strip()
  let (changes, statusCode) = gorgeEx("git status --porcelain --untracked-files=no")
  if statusCode == 0 and changes.strip().len > 0:
    result.add("-dirty")

const
  BuddyDriveVersion* = nimbleVersion()
  BuildCommit* = (if buildCommit.len > 0: buildCommit else: gitCommit())
  BuildTime* = when defined(posix):
      block:
        let (utc, code) = gorgeEx("date -u +%Y-%m-%dT%H:%M:%SZ")
        if code == 0 and utc.strip.len > 0: utc.strip()
        else: CompileDate & "T" & CompileTime & "Z"
    else:
      CompileDate & "T" & CompileTime & "Z"
  BuildId* = BuddyDriveVersion & " (" & BuildCommit & ", built " & BuildTime & ")"
