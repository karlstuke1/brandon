#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PROJECT_PATH="${ROOT_DIR}/unity/BeachGirlAvatarSpike"
EDITOR_PATH="${UNITY_EDITOR_PATH:-/Applications/Unity/Hub/Editor/2022.3.62f3/Unity.app/Contents/MacOS/Unity}"
OUTPUT_PATH="${UNITY_IOS_EXPORT_PATH:-${ROOT_DIR}/unity/Builds/iOS}"
LOG_PATH="${UNITY_BUILD_LOG_PATH:-${ROOT_DIR}/unity/Builds/export-ios.log}"

if [[ ! -x "${EDITOR_PATH}" ]]; then
  echo "Unity editor binary not found: ${EDITOR_PATH}" >&2
  echo "Set UNITY_EDITOR_PATH to your Unity binary path." >&2
  exit 1
fi

mkdir -p "$(dirname "${OUTPUT_PATH}")"
mkdir -p "$(dirname "${LOG_PATH}")"

echo "Exporting Unity iOS project..."
echo "Project: ${PROJECT_PATH}"
echo "Output : ${OUTPUT_PATH}"
echo "Log    : ${LOG_PATH}"

"${EDITOR_PATH}" \
  -batchmode \
  -quit \
  -projectPath "${PROJECT_PATH}" \
  -executeMethod "Codex.BeachGirlSpike.Editor.BeachGirlIOSExport.BuildFromCommandLine" \
  -codexBuildOutputPath "${OUTPUT_PATH}" \
  -logFile "${LOG_PATH}"

echo "Unity iOS export complete: ${OUTPUT_PATH}"
