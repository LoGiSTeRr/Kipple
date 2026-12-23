#!/bin/bash
# Copies the AI analysis prompt (system prompt, verdict schema, user message format, levels) from KippleCore into
# the license server, so the server and the app's own-key mode always ask Claude the same thing.
# Run after editing AIPrompt.json. CI fails if server/license/ai-prompt.json is out of date.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cp "$ROOT/KippleCore/Sources/KippleCore/Resources/AIPrompt.json" "$ROOT/server/license/ai-prompt.json"
echo "Wrote server/license/ai-prompt.json"
