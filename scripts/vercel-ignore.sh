#!/usr/bin/env bash
# Vercel skips only on exit 0. Build on first deploy, manual redeploy or missing history.
base=${VERCEL_GIT_PREVIOUS_SHA:-}
if [[ ! $base =~ ^[0-9a-f]{40}$ || $base == "$(git rev-parse HEAD)" ]]; then
  exit 1
fi

# Compare the entire push, including deletions and moves out of site directories.
git diff --quiet --no-renames "$base" HEAD -- . \
  ':(exclude)mobile/**' ':(exclude)docs/**' ':(exclude).github/**' \
  ':(exclude,top,glob)README.md' ':(exclude,top,glob)AGENTS.md' || exit 1
echo "Skipping Vercel build: only Android, maintenance docs or GitHub files changed."
