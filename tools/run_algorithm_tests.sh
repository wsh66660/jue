#!/bin/zsh
#
# 核心纯逻辑算法测试(详细开发文档 §14.2 案例 A~H + 边界用例)
# 无需 Xcode 测试 target:与应用 Core 源文件一起编译运行,
# 保证被测代码 = 出厂代码。工程测试 target 随 V1.1 补充。
#
# 注意:本机 /usr/local/include 存在 stray 头文件,可能污染默认模块缓存
# 导致 Darwin 模块构建失败;每次运行使用独立临时模块缓存规避(已验证)。
#
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=${1:-/tmp/jue_algorithm_tests}
CACHE=$(mktemp -d)

xcrun swiftc \
  -sdk "$(xcrun --show-sdk-path)" \
  -module-cache-path "$CACHE" \
  jue/Core/Utilities/DurationCalculator.swift \
  jue/Core/Utilities/TimeProviders.swift \
  jue/Core/Models/MeditationSession.swift \
  jue/Core/Models/DailyStatistics.swift \
  tools/AlgorithmTests/main.swift \
  -o "$OUT"

"$OUT"
