#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
UNITY_EXPORT_DIR="${UNITY_EXPORT_DIR:-${ROOT_DIR}/unity/Builds/iOS}"
UNITY_PROJECT_PATH="${UNITY_PROJECT_PATH:-${UNITY_EXPORT_DIR}/Unity-iPhone.xcodeproj}"
UNITY_SCHEME="${UNITY_SCHEME:-UnityFramework}"
UNITY_CONFIGURATION="${UNITY_CONFIGURATION:-Release}"
UNITY_SDK="${UNITY_SDK:-iphoneos}"
UNITY_DERIVED_DATA_PATH="${UNITY_DERIVED_DATA_PATH:-${ROOT_DIR}/unity/Builds/unity-derived}"
UNITY_RUNTIME_STAGING="${UNITY_RUNTIME_STAGING:-${ROOT_DIR}/UnityRuntime}"

if [[ ! -d "${UNITY_EXPORT_DIR}" ]]; then
  echo "Unity export directory not found: ${UNITY_EXPORT_DIR}" >&2
  exit 1
fi

if [[ ! -d "${UNITY_PROJECT_PATH}" ]]; then
  echo "Unity Xcode project not found: ${UNITY_PROJECT_PATH}" >&2
  exit 1
fi

FRAMEWORK_SOURCE="${UNITY_DERIVED_DATA_PATH}/Build/Products/${UNITY_CONFIGURATION}-${UNITY_SDK}/UnityFramework.framework"
DATA_SOURCE="${UNITY_EXPORT_DIR}/Data"

mkdir -p "${UNITY_RUNTIME_STAGING}"

echo "Building ${UNITY_SCHEME} from ${UNITY_PROJECT_PATH}"
xcodebuild \
  -project "${UNITY_PROJECT_PATH}" \
  -scheme "${UNITY_SCHEME}" \
  -configuration "${UNITY_CONFIGURATION}" \
  -sdk "${UNITY_SDK}" \
  -derivedDataPath "${UNITY_DERIVED_DATA_PATH}" \
  build \
  CODE_SIGNING_ALLOWED=NO

if [[ ! -d "${FRAMEWORK_SOURCE}" ]]; then
  echo "Built UnityFramework not found: ${FRAMEWORK_SOURCE}" >&2
  exit 1
fi

if [[ ! -d "${DATA_SOURCE}" ]]; then
  echo "Unity Data folder not found: ${DATA_SOURCE}" >&2
  exit 1
fi

mkdir -p "${UNITY_RUNTIME_STAGING}/UnityFramework.framework"
mkdir -p "${UNITY_RUNTIME_STAGING}/Data"
mkdir -p "${UNITY_RUNTIME_STAGING}/UnityFramework.framework/Data"

rsync -a --delete "${FRAMEWORK_SOURCE}/" "${UNITY_RUNTIME_STAGING}/UnityFramework.framework/"
rsync -a --delete "${DATA_SOURCE}/" "${UNITY_RUNTIME_STAGING}/Data/"
rsync -a --delete "${DATA_SOURCE}/" "${UNITY_RUNTIME_STAGING}/UnityFramework.framework/Data/"

echo "Unity runtime staged at ${UNITY_RUNTIME_STAGING}"
