#!/usr/bin/env bash
# Copyright © 2026 Zhengyang Shen
# Licensed under the MIT License. See LICENSE.
set -euo pipefail
cd "$(dirname "$0")/.."

case "${1:-}" in
  core)
    files=(
      tests/records.test.ts
      tests/links.test.ts
      tests/native-selection-refusal.test.ts
      tests/the-launcher-starts-the-runtimes-in-the-map.test.ts
      tests/the-provider-router-harness-table.test.ts
      tests/the-provider-router-logs-go-switches-and-pins.test.ts
      tests/the-provider-router-turns-between-go-slots.test.ts
      tests/a-start-goes-to-dsh-when-every-go-slot-is-used-up.test.ts
      tests/a-go-fallback-stops-when-the-switch-log-cannot-be-written.test.ts
      tests/a-dsh-start-requires-the-settings-handoff.test.ts
      tests/a-dsh-start-without-its-check-is-refused.test.ts
      tests/a-supervisor-chooses-its-workers-model.test.ts
    )
    ;;
  extended)
    files=(
      tests/search.test.ts
      tests/a-manual-start-waits-for-its-version-gate.test.ts
      tests/a-supervisor-starts-its-own-worker.test.ts
      tests/a-failed-worker-start-closes-the-row-it-filed.test.ts
      tests/a-worker-is-started-on-the-row-it-was-given.test.ts
      tests/a-codex-worker-is-given-the-images-its-ask-names.test.ts
      tests/a-claude-worker-outside-a-sandbox-starts-on-the-host.test.ts
      tests/a-codex-worker-outside-a-sandbox-starts-on-the-host.test.ts
      tests/an-opencode-worker-outside-a-sandbox-starts-on-the-host.test.ts
      tests/no-workers-brief-is-on-a-command-line.test.ts
      tests/the-provider-router-carries-a-tools-request.test.ts
      tests/the-provider-router-carries-harness-paths.test.ts
      tests/the-provider-router-carries-openai.test.ts
      tests/the-provider-router-carries-openrouter.test.ts
      tests/the-provider-router-installs-and-opens-no-tcp.test.ts
      tests/the-provider-router-issues-a-tool-token.test.ts
      tests/the-provider-router-swaps-a-run-token-for-a-slot-key.test.ts
    )
    ;;
  guards)
    files=(tests/the-supervisor-stops-at-the-guards-refusal.test.ts)
    ;;
  *)
    echo 'Usage: bash scripts/ci-tests.sh core|extended|guards' >&2
    exit 2
    ;;
esac

# Vitest treats paths as filters and can silently ignore a renamed file.
for file in "${files[@]}"; do
  if [[ ! -f "$file" ]]; then
    echo "Missing CI test file: $file" >&2
    exit 1
  fi
done
npm test -- --maxWorkers=1 "${files[@]}"
