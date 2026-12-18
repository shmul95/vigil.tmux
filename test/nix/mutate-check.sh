#!/usr/bin/env bash
# Mutation control: each mutant removes one guard and the tree check MUST fail.
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
sys="${SYSTEM:-x86_64-linux}"

run_mutant() {
  local name="$1" file="$2" expr="$3" tmp
  tmp="$(mktemp -d)"
  cp -r "$root/." "$tmp/src"
  rm -rf "$tmp/src/.git"
  perl -0pi -e "$expr" "$tmp/src/$file"
  if cmp -s "$root/$file" "$tmp/src/$file"; then
    echo "mutant $name did not change $file (stale mutation)" >&2
    rm -rf "$tmp"; exit 1
  fi
  if nix build "path:$tmp/src#checks.$sys.tree" --no-link >/dev/null 2>&1; then
    echo "SURVIVED: mutant $name passed the check" >&2
    rm -rf "$tmp"; exit 1
  fi
  echo "killed: $name"
  rm -rf "$tmp"
}

run_mutant guard-tshmuxOn home-manager.nix 's/\(cfg\.enable && tshmuxOn\)/(cfg.enable)/'
run_mutant hooks-ignore-claudeHooks home-manager.nix 's/cfg\.enable && cfg\.claudeHooks\.enable/cfg.enable/'
run_mutant drop-mergeKeys home-manager.nix 's/\n\s*mergeKeys = \[ "hooks" \];//'
echo "all mutants killed"
