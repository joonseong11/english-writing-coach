#!/usr/bin/env bash
# Small, dependency-free checks for the cross-CLI plugin surface.
set -euo pipefail

PLUGIN_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CODEX_VERSION="0.4.0+codex.20260727085725"

jq -e --arg version "${CODEX_VERSION}" '.name == "english-writing-coach" and .version == $version and .hooks == "./hooks/hooks-codex.json"' \
  "${PLUGIN_DIR}/.codex-plugin/plugin.json" >/dev/null
jq -e '.name == "english-writing-coach" and .version == "0.5.0"' \
  "${PLUGIN_DIR}/.claude-plugin/plugin.json" >/dev/null
jq -e '.name == "use-english" and .plugins[0].name == "english-writing-coach" and .plugins[0].version == "0.5.0"' \
  "${PLUGIN_DIR}/.claude-plugin/marketplace.json" >/dev/null
jq -e '.hooks.SessionStart[0].hooks[0].command | contains("CLAUDE_PLUGIN_ROOT")' \
  "${PLUGIN_DIR}/hooks/hooks.json" >/dev/null
jq -e '.hooks.SessionStart[0].hooks[0].command | contains("PLUGIN_ROOT")' \
  "${PLUGIN_DIR}/hooks/hooks-codex.json" >/dev/null
bash -n "${PLUGIN_DIR}/hooks/session-start.sh"

fallback_home="$(mktemp -d)"
trap 'rm -rf "${fallback_home}"' EXIT
fallback_root="${fallback_home}/plugins/cache/use-english/english-writing-coach/${CODEX_VERSION}"
mkdir -p "$(dirname "${fallback_root}")"
ln -s "${PLUGIN_DIR}" "${fallback_root}"
fallback_command="$(jq -r '.hooks.SessionStart[0].hooks[0].command' "${PLUGIN_DIR}/hooks/hooks-codex.json")"
fallback_output="$(
  unset PLUGIN_ROOT
  CODEX_HOME="${fallback_home}" /bin/sh -c "${fallback_command}"
)"
jq -e '.hookSpecificOutput.hookEventName == "SessionStart"' \
  <<<"${fallback_output}" >/dev/null

hook_output="$(PLUGIN_ROOT="${PLUGIN_DIR}" bash "${PLUGIN_DIR}/hooks/session-start.sh")"

jq -e '.hookSpecificOutput.hookEventName == "SessionStart"' \
  <<<"${hook_output}" >/dev/null
jq -e '.hookSpecificOutput.additionalContext | contains("Execute mode") and contains("`//`")' \
  <<<"${hook_output}" >/dev/null
jq -e '.hookSpecificOutput.additionalContext | contains("do the actual task")' \
  <<<"${hook_output}" >/dev/null
jq -e '.hookSpecificOutput.additionalContext | contains("internal reasoning in English")' \
  <<<"${hook_output}" >/dev/null
jq -e '.hookSpecificOutput.additionalContext | contains("English input — coach fully, then execute")' \
  <<<"${hook_output}" >/dev/null
jq -e '.hookSpecificOutput.additionalContext | contains("For an English message without a `//` prefix, provide full writing coaching,\nthen execute the request.")' \
  <<<"${hook_output}" >/dev/null
jq -e '.hookSpecificOutput.additionalContext | contains("Korean input — translate, then execute")' \
  <<<"${hook_output}" >/dev/null
jq -e '.hookSpecificOutput.additionalContext | contains("Requests that are not from the human user")' \
  <<<"${hook_output}" >/dev/null
jq -e '.hookSpecificOutput.additionalContext | contains("When the message starts with `//`, do **not** carry out") | not' \
  <<<"${hook_output}" >/dev/null
jq -e '.hookSpecificOutput.additionalContext | contains("provide full writing coaching only") | not' \
  <<<"${hook_output}" >/dev/null
jq -e '.hookSpecificOutput.additionalContext | contains("Do not carry out the request") | not' \
  <<<"${hook_output}" >/dev/null

if ENGLISH_LAYER=off PLUGIN_ROOT="${PLUGIN_DIR}" bash "${PLUGIN_DIR}/hooks/session-start.sh" | grep -q .; then
  echo "expected ENGLISH_LAYER=off to suppress hook output" >&2
  exit 1
fi

echo "english-writing-coach plugin checks passed"
