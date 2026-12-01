#!/usr/bin/env bash
# 把最近一次 macOS 构建的 .app 增量同步到 /Applications。
#
# 动机：build/ 与 rust/target 会被 flutter clean / 手动清理，放在里面的 app 会一起没掉。
# /Applications 里的副本是完整 bundle（windcore.framework 等已嵌入），可独立双击运行；
# flutter run 仍然从 build/macos/Build/Products/<Config>/ 启动，两者互不影响。
#
# 用法: bash script/sync_macos_app.sh [Profile|Release] [目标 .app 路径]
#   Profile 对应 task dev，Release 对应 task b / task r。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG="${1:-Profile}"
DEST="${2:-/Applications/Rossi Profile.app}"
SRC_DIR="${ROOT}/build/macos/Build/Products/${CONFIG}"
EXPECTED_BUNDLE_ID="com.hibernalglow.rossi"

# 构建失败（例如 SwiftPM 解析挂了）时 Xcode 可能只留下空壳 .app。
# 挑第一个结构完整的产物，别让残骸把 /Applications 里能用的副本覆盖掉。
SRC=""
while IFS= read -r candidate; do
  BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "${candidate}/Contents/Info.plist" 2>/dev/null || true)"
  if [[ "${BUNDLE_ID}" == "${EXPECTED_BUNDLE_ID}" && -d "${candidate}/Contents/Frameworks/App.framework" && -d "${candidate}/Contents/MacOS" ]]; then
    SRC="${candidate}"
    break
  fi
done < <(find "${SRC_DIR}" -maxdepth 1 -name '*.app' -type d 2>/dev/null || true)

if [[ -z "${SRC}" ]]; then
  echo "⚠️  ${CONFIG} 产物不存在、不完整或 bundle ID 不是 ${EXPECTED_BUNDLE_ID}（${SRC_DIR}），跳过同步" >&2
  exit 0
fi

# 更新前留一份旧版：把现有副本挪到 "<名字> Previous.app"，只保留一份。
# 放在完整性校验之后：空壳产物 / 构建失败不会动现有可用副本。
# DEST 与 Previous 同目录（同文件系统），mv 是原子重命名，瞬间完成且不额外占空间。
PREV="${DEST%.app} Previous.app"
if [[ "${PREV}" != "${DEST}" && -d "${DEST}" ]]; then
  echo "备份旧版 ${DEST} → ${PREV}"
  rm -rf "${PREV}"                       # 只留一份，旧的上一版丢掉
  mv "${DEST}" "${PREV}"
fi

echo "同步 ${SRC} → ${DEST}"
# -a 保留可执行文件里内嵌的 ad-hoc 签名与 _CodeSignature，副本可直接启动；
# --checksum 避免「同尺寸同秒」的改动被 rsync 跳过；--delete 让副本不残留旧 framework。
rsync -a --checksum --delete "${SRC}/" "${DEST}/"
xattr -cr "${DEST}" 2>/dev/null || true # 清 quarantine，避免首次打开被 Gatekeeper 拦
touch "${DEST}"                         # 让 LaunchServices 注意到 bundle 变了
echo "✅ 已更新 ${DEST} ($(du -sh "${DEST}" | cut -f1))"
