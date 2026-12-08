# 觉 JUE

> 念起即觉,觉而不随。
> 记录每一次觉察,见证每一次清醒。

**觉 JUE** 是一款 iOS 个人觉察、静心训练与修行管理工具。
它记录你每一次主动意识到「自己走神了」的瞬间,帮助你在日常与静坐中
培养「念起即觉、觉而不随」的觉察能力。

本地优先(Local First):无需账号、无需云端,全部数据仅保存在本设备。

## 核心功能(V1.0)

- **一键觉察**:一次点击记录一次觉察(日常模式),轻量反馈,支持撤销
- **静坐模式**:时长预设/自定义、计时、暂停恢复、静坐觉察、结束报告;
  异常中断(系统终止/设备重启)后下次启动提供恢复确认
- **日常觉察**:可选补充场景、念头分类、迟缓程度、回归状态
- **历史记录**:日期导航(中文格式)、模式/分类/场景/回归状态筛选、编辑、删除
- **统计中心**:日/周/月/年四维度、觉察趋势折线图、念头分类分布图
- **念头分类与场景**:默认种子(8 分类 / 7 场景),稳定 ID 关联
- **数据管理**:版本化 JSON 导出/导入(合并或覆盖)、清除数据(清除前自动备份)
- **体验**:中文主流日期格式(2026-12-08 12:11:11)、浅色/深色模式、
  Dynamic Type、VoiceOver、触觉反馈(可关闭)、减少动态效果支持

## 技术栈

| 模块 | 技术 |
|---|---|
| 语言 / UI | Swift 6(严格并发)+ SwiftUI |
| 架构 | MVVM + Repository + Service,AppContainer 手动依赖注入 |
| 数据库 | SQLite + GRDB 7.12(WAL、DatabaseMigrator 迁移、14 张业务表)|
| 图表 | Swift Charts |
| 最低系统 | iOS 17.0 |
| 依赖管理 | Swift Package Manager(Package.resolved 锁定)|

## 架构分层

```text
Presentation(SwiftUI Views / ViewModels / DesignSystem)
        ↓
Service 层(Awareness / Meditation / Statistics / Journal / Backup)
        ↓
Repository 层(协议 + GRDB 实现,统一事务边界)
        ↓
Persistence(GRDB / SQLite / DatabaseMigrator)
```

- UI 不直接执行 SQL,ViewModel 不编写 SQL
- 所有统计从原始事件实时计算(口径统一,编辑/删除后统计同步)
- 静坐计时 = 开始时间 + 暂停区间 + 系统时钟,不依赖 Timer 累加;
  支持后台挂起与进程终止后恢复

## 构建与运行

要求:Xcode 16+(实测 Xcode 26.6)、iOS 17+ 模拟器或真机。

```bash
# 命令行构建(iOS Simulator)
xcodebuild -project jue.xcodeproj -scheme jue \
  -destination 'generic/platform=iOS Simulator' -configuration Debug build

# 或直接用 Xcode 打开运行
open jue.xcodeproj
```

首次启动进入引导页,无需注册。

## 测试

```bash
# 核心算法测试(26 项:有效时长 / 暂停合并 / 跨午夜 / 夏令时 / 密度 / 回归率 / 边界)
tools/run_algorithm_tests.sh
```

测试与应用 Core 源文件同编译,保证被测代码即出厂代码。
Xcode XCTest target 与 UI 测试随 V1.1 补充。

## 项目文档

- `doc/01-产品需求文档-觉JUE-PRD-v1.0.md` — 产品需求(页面 / 交互 / 数据 / 业务规则 / 优先级)
- `doc/02-详细开发文档-觉JUE-v1.0.md` — 技术设计(DDL / 接口契约 / 算法 / 页面实现 / 验收标准)

## 目录结构

```text
jue/
├── App/              # 入口、依赖注入、根导航
├── Core/
│   ├── Database/     # DatabaseManager、迁移、Records
│   ├── Models/       # 领域模型
│   ├── Repositories/ # 数据访问协议 + GRDB 实现
│   ├── Services/     # 业务服务
│   └── Utilities/   # 时间 / 时长 / 格式 / 错误等工具
├── Features/        # 功能模块(Awareness / Meditation / History / Statistics /
│                   #   Practice / Profile / Onboarding)
├── DesignSystem/    # 色彩 / 字体 / 间距 / 组件
tools/               # 独立算法测试脚本
doc/                 # 需求与开发文档
```

## 路线图

- **V1.1**:修行计划、修行日记、每日语录、Widget、App Intents、通知提醒、
  Face ID 隐私锁、Xcode 测试 target
- **V1.2**:iCloud 同步、Apple Watch、AI 修行助手(需用户主动授权)、音频练习

## 隐私声明

所有觉察记录、静坐数据与日记内容仅保存在本设备:
不要求账号、不上传数据、不发送给 AI、不含广告追踪;备份文件由用户主动选择保存位置。

---

**产品原则**:记录是手段,觉察是核心,清静是修习方向。
