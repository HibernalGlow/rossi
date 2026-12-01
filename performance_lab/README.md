# Rossi Flutter + FRB Performance Lab

独立的跨平台性能实验室（macOS + Android），使用固定种子的合成数据集（不依赖真实业务数据）对 **Dart / Rust / FRB 桥接 / Flutter UI / 内存与并发** 进行可复现基准测试、历史基线回归检测、热点定位与 HTML 报告生成。

## 目录结构

```text
performance_lab/
├── README.md
├── config/
│   ├── workloads.yaml        # 固定种子与测试规模矩阵
│   ├── thresholds.yaml       # Quick / Full 回归阈值
│   └── devices.yaml          # macOS / Android 设备目标定义
├── fixtures/
│   └── generate_fixtures.py  # 固定种子合成数据生成器（JSON / 集合 / 图像 RGBA）
├── dart_bench/
│   └── run_dart_bench.dart   # 纯 Dart 微基准（JSON / List / Map / Sort / RGBA / Memory）
├── rust_bench/
│   ├── Cargo.toml            # Criterion.rs 统计微基准配置
│   ├── src/lib.rs            # Rust 纯计算 + C-ABI 桥接导出（供 FRB/FFI 对照）
│   └── src/main.rs           # 独立 Release Runner（输出统一 JSON）
├── frb_bench/
│   └── run_frb_bench.dart    # 跨语言桥接专项（空调用 / 标量 / Vector / 大载荷 / Batch vs Single / 并发）
├── flutter_bench/
│   ├── lib/perf_lab_app.dart # 独立合成 UI 压测 App（长列表/网格/复杂布局/动画 + 对照组）
│   └── integration_test/perf_lab_test.dart # Timeline 帧耗时采集
├── runners/
│   └── run.py                # 统一入口（一条命令运行 Quick / Full / Diagnostic）
├── analyzer/
│   └── analyze.py            # 合并 JSON、基线对比、回归判定、热点诊断、HTML 报告
└── reports/
    ├── raw/
    ├── history/
    └── html/
```

## 快速开始

```bash
# Quick 档（每次改动：合成数据 + Dart + Rust + FFI/FRB 桥接 + 基线对比 + HTML 报告）
python3 performance_lab/runners/run.py --tier quick --platform macos

# Full 档（含 Flutter UI integration_test 帧时间线压测）
python3 performance_lab/runners/run.py --tier full --platform macos

# Android 真机（需 adb 连接骁龙真机，Profile 模式）
python3 performance_lab/runners/run.py --tier full --platform android --device <device_id>

# 更新当前平台历史基线
python3 performance_lab/runners/run.py --tier quick --platform macos --update-baseline
```
