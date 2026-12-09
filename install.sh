#!/usr/bin/env bash
# Install ai-switch into ~/bin and make sure ~/bin is on PATH.
set -euo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)/ai-switch"
DEST="$HOME/bin/ai-switch"

mkdir -p "$HOME/bin"
install -m 755 "$SRC" "$DEST"
echo "installed: $DEST"

for rc in "$HOME/.zshrc" "$HOME/.bashrc"; do
  [ -f "$rc" ] || continue
  if ! grep -q 'HOME/bin' "$rc"; then
    printf '\n# ai-switch\nexport PATH="$HOME/bin:$PATH"\n' >> "$rc"
    echo "added ~/bin to PATH in $rc"
  fi
done

echo
echo "open a new terminal (or run: source ~/.zshrc) and then:"
echo "  ai-switch status"
