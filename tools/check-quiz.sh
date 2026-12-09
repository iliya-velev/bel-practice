#!/usr/bin/env bash
# Checks quiz HTML files against the rules in AUTHORING.md.
# Usage: bash tools/check-quiz.sh path/to/index.html [more files...]
# Exit code 0 = no failures (warnings may still be printed), 1 = at least one failure.

fail=0

absent() { # <regex> <message> <file>
  local hits
  hits=$(grep -nE "$1" "$3" | head -3)
  if [ -n "$hits" ]; then
    echo "  FAIL  $2"
    echo "$hits" | cut -c1-110 | sed 's/^/          /'
    fail=1
  fi
}

present() { # <regex> <message> <file>
  if ! grep -qiE "$1" "$3"; then
    echo "  FAIL  $2"
    fail=1
  fi
}

[ "$#" -eq 0 ] && { echo "Usage: bash tools/check-quiz.sh path/to/index.html [...]"; exit 2; }

for f in "$@"; do
  echo "== $f"
  [ -f "$f" ] || { echo "  FAIL  file not found"; fail=1; continue; }

  # Required
  present '<!DOCTYPE html>'                         'missing <!DOCTYPE html>' "$f"
  present '<html[^>]*lang="bg"'                     'missing <html lang="bg">' "$f"
  present '<meta charset=["'"'"']?utf-8'            'missing <meta charset="utf-8">' "$f"
  present 'name="viewport"'                         'missing viewport meta tag' "$f"
  present '<title>[^<]+</title>'                    'missing or empty <title>' "$f"

  # Forbidden: external resources and network
  absent '<script[^>]+src='                         'external <script src>' "$f"
  absent '<link[ >]'                                '<link> tag (external stylesheet/font/icon)' "$f"
  absent '<iframe'                                  '<iframe>' "$f"
  absent 'fetch\(|XMLHttpRequest|type=["'"'"']module|^[[:space:]]*import[[:space:]]' 'network request or ES module' "$f"
  hits=$(grep -nE 'https?://' "$f" | grep -v 'www\.w3\.org' | head -3)
  if [ -n "$hits" ]; then echo "  FAIL  external URL"; echo "$hits" | cut -c1-110 | sed 's/^/          /'; fail=1; fi

  # Forbidden: dialogs
  absent '(^|[^A-Za-z_.])(alert|confirm|prompt)\('  'alert()/confirm()/prompt() (blocked in many in-app browsers)' "$f"

  # Forbidden: newer JavaScript
  absent '\?\.[A-Za-z_$[(]'                         'optional chaining ?.' "$f"
  absent '[^?]\?\?[^?]'                             'nullish coalescing ??' "$f"
  absent '(\|\||&&)='                               'logical assignment ||= or &&=' "$f"
  absent '\.(replaceAll|at)\(|structuredClone'      '.at() / .replaceAll() / structuredClone' "$f"

  # Forbidden: newer CSS
  absent ':has\(|@container|@layer|color-mix\(|aspect-ratio|[^a-z-]inset:' 'newer CSS feature' "$f"

  # Privacy
  absent 'saved from url|C:\\|C:/Users|/Users/|[A-Za-z0-9._-]+@[A-Za-z0-9-]+\.[A-Za-z]{2,}' 'local path, saved-from comment or e-mail address' "$f"

  # Size
  size=$(wc -c < "$f" | tr -d ' ')
  if [ "$size" -gt 1048576 ]; then echo "  FAIL  file larger than 1 MB ($size bytes)"; fail=1
  elif [ "$size" -gt 307200 ]; then echo "  WARN  file larger than 300 KB ($size bytes)"; fi

  # Soft checks
  if grep -q 'localStorage' "$f"; then
    grep -q 'try' "$f" || echo "  WARN  localStorage used but no try/catch found"
    echo "  NOTE  check the localStorage key is unique to this quiz: $(grep -oE "(KEY|key)[ ]*[:=][ ]*['\"][^'\"]+['\"]" "$f" | head -1)"
  fi
  grep -qi '<noscript>' "$f" || echo "  WARN  no <noscript> message"

  [ "$fail" -eq 0 ] && echo "  OK"
done

exit "$fail"
