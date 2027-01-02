#!/usr/bin/env bash
# Checks the SwiftLint limits that can be counted without SwiftLint (it only runs in CI).
# Run before every push: scripts/precheck.sh   (checks all Swift files changed against origin/main)
# Limits: see .swiftlint.yml and CLAUDE.md "Lint rules to meet before pushing".
set -u
fail=0
files=$(git diff --name-only origin/main...HEAD -- '*.swift'; git diff --name-only -- '*.swift'; git ls-files --others --exclude-standard -- '*.swift')
for f in $(echo "$files" | sort -u); do
  [ -f "$f" ] || continue
  lines=$(wc -l < "$f")
  if [ "$lines" -gt 400 ]; then echo "$f: $lines lines (file_length max 400)"; fail=1; fi
  awk -v f="$f" 'length($0) > 120 { printf "%s:%d: line is %d characters (max 120)\n", f, NR, length($0); bad=1 } END { exit bad }' "$f" || fail=1
  case "$f" in FamilyPlanner/*)
    case "$f" in FamilyPlanner/Design/TextSize.swift|FamilyPlanner/Design/Theme.swift) ;; *)
      grep -nE '\.system\(size:|design: \.serif|RoundedRectangle\(cornerRadius:|\.cornerRadius\(' "$f" | sed "s|^|$f:|; s|$|  <- use Font.app / Theme.card|" && fail=1;;
    esac;;
  esac
  grep -nE '\b(let|var) [a-z]{1,2}\b *[:=]' "$f" | grep -vE '\b(id|x|y|de|en|tr)\b' | sed "s|^|$f:|; s|$|  <- identifier_name: at least 3 characters|" && fail=1
  grep -nE '[^!]=\s*[^=]*[A-Za-z0-9_\)]!(\s|\.|\)|$)' "$f" | grep -v '!=' | sed "s|^|$f:|; s|$|  <- check: force unwrap|" | head -5
done
[ "$fail" = 0 ] && echo "precheck ok" || { echo "precheck FAILED"; exit 1; }
