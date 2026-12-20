#!/usr/bin/env bash
# Checks each watched folder (arguments; a leading ~ means $HOME) against its
# upstream for services/Repos.qml. One tab-separated line per folder:
#
#   path state branch upstream behind ahead dirty fetched systemBehind incoming
#
# state is ok, missing, notgit or noupstream. incoming is up to five
# "hash subject" lines joined with \x1f. systemBehind counts the upstream
# commits since the one the running NixOS system was built from, when that
# commit is in the folder (system.configurationRevision).
#
# Fetching never prompts: a remote that wants a password or a passphrase
# fails, and the folder reports fetched=0 instead of hanging.
set -uo pipefail

export GIT_TERMINAL_PROMPT=0
export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=8"

sysrev=$(nixos-version --configuration-revision 2>/dev/null || true)
sysrev=${sysrev%-dirty}
[[ $sysrev =~ ^[0-9a-f]{7,40}$ ]] || sysrev=""

for p in "$@"; do
  d=$p
  [[ $d == "~"* ]] && d="$HOME${d:1}"
  if [[ ! -d $d ]]; then
    printf '%s\tmissing\n' "$p"
    continue
  fi
  if ! git -C "$d" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    printf '%s\tnotgit\n' "$p"
    continue
  fi

  branch=$(git -C "$d" branch --show-current 2>/dev/null)
  up=$(git -C "$d" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)
  dirty=$(git -C "$d" status --porcelain 2>/dev/null | wc -l)
  if [[ -z $up ]]; then
    printf '%s\tnoupstream\t%s\t\t0\t0\t%s\t1\t0\t\n' "$p" "$branch" "$dirty"
    continue
  fi

  fetched=0
  timeout 25 git -C "$d" fetch --quiet "${up%%/*}" >/dev/null 2>&1 && fetched=1

  read -r ahead behind < <(git -C "$d" rev-list --left-right --count 'HEAD...@{u}' 2>/dev/null || echo "0 0")

  sysb=0
  if [[ -n $sysrev ]] && git -C "$d" cat-file -e "$sysrev^{commit}" 2>/dev/null; then
    sysb=$(git -C "$d" rev-list --count "$sysrev..@{u}" 2>/dev/null || echo 0)
  fi

  incoming=$(git -C "$d" log --format='%h %s' -5 'HEAD..@{u}' 2>/dev/null | tr '\t' ' ' | paste -sd $'\x1f')

  printf '%s\tok\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$p" "$branch" "$up" "$behind" "$ahead" "$dirty" "$fetched" "$sysb" "$incoming"
done
