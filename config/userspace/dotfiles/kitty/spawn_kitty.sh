#!/usr/bin/env bash
export PATH="$HOME/.local/bin:$PATH"
if [ -S /tmp/mykitty ]; then
  if [ "$#" -gt 0 ]; then
    kitten @ --to=unix:/tmp/mykitty launch --type=os-window --env PATH="$PATH" "$@" 2>/dev/null && exit 0
  else
    kitten @ --to=unix:/tmp/mykitty launch --type=os-window --env PATH="$PATH" 2>/dev/null && exit 0
  fi
fi
if [ "$#" -gt 0 ]; then
  exec kitty --listen-on=unix:/tmp/mykitty -e "$@"
else
  exec kitty --listen-on=unix:/tmp/mykitty
fi
