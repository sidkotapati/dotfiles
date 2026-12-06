#!/usr/bin/env bash
cd "$(dirname "$0")"

listed() {
  sed -E 's/[[:space:]]*#.*$//; /^[[:space:]]*$/d' \
    packages/pacman/*.txt packages/aur/*.txt | sort -u
}

echo "== installed but not listed =="
comm -13 <(listed) <(pacman -Qqe | sort)

echo
echo "== listed but not installed =="
comm -23 <(listed) <(pacman -Qqe | sort)
