<!-- 来源:ChatGPT 会话 6af2e329-314c-83ec-8366-fc530fcbb254(标题:道家快速入定方法)
     提取时间:2026-12-08,经 chrome-use 浏览器工具读取并清洗格式 -->

# 觉 JUE — iOS 详细开发文档（技术设计说明书）

  **技术设计基线** V1.0

  **产品：** 觉 JUE

  **文档类型：** Software Design Document（SDD）

  **目标读者：** iOS 开发工程师、技术负责人、测试工程师

  **开发语言：** Swift

  **UI 框架：** SwiftUI

  **架构：** MVVM + Repository + Service

  **数据库：** SQLite + GRDB

  **图表：** Swift Charts

  **数据策略：** Local First，本地优先

  **产品基线：** 已确认的《觉 JUE PRD V1.0》

## 0. 技术设计总则

本技术文档以已经确认的 PRD 为产品依据，不重新定义产品功能，而是将产品需求转换为可以直接实施的工程规范、数据库结构、接口契约、业务算法、页面结构和测试标准。

### 0.1 核心技术决策

| 项目 | 确定方案 |
|---|---|
| 最低 iOS 版本 | iOS 17.0 |
| 开发语言 | Swift 6，采用严格并发检查 |
| UI | SwiftUI |
| 架构 | MVVM + Repository + Service |
| 数据库 | SQLite + GRDB |
| 数据访问 | Repository 统一封装 |
| 依赖注入 | AppContainer 手动依赖注入 |
| 图表 | Swift Charts |
| 本地通知 | UserNotifications |
| 小组件 | WidgetKit |
| 快捷操作 | App Intents |
| 隐私认证 | LocalAuthentication |
| 数据格式 | Codable + JSON |
| 测试 | XCTest + Swift Testing（适用处） |

选择 iOS 17 作为最低版本，是为了使用成熟的 SwiftUI、SwiftData 周边系统能力及现代系统交互，同时保持 SQLite/GRDB 为核心持久化方案。这里不使用 SwiftData 作为第二套数据库，避免出现两套数据源。

### 0.2 架构设计原则

1. 所有觉察、静坐、日记数据首先写入本地数据库。
2. UI 不直接访问 SQLite。
3. ViewModel 不直接编写 SQL。
4. Service 负责业务规则，不负责 UI 展示。
5. Repository 负责数据访问和事务边界。
6. 统计数据从原始事件计算，不以缓存汇总作为唯一数据源。
7. 静坐计时不能依赖后台 Timer 持续运行。
8. 任何数据修改都必须保证统计结果最终一致。
9. 核心功能在飞行模式下仍然可以完整使用。
10. 为未来 iCloud 同步和 AI 分析预留扩展接口，但 V1.0 不引入不必要的服务器依赖。

### 0.3 必须明确的两个工程约束

**约束一：计时与计时器不是一回事。**

静坐过程中，界面可以每秒刷新一次，但实际时长必须根据开始时间、暂停区间和系统单调时钟计算。App 进入后台、被挂起或重新启动，不能通过 Timer 的触发次数推算时间。

**约束二：UTC 时间和本地自然日必须分开处理。**

数据库保存绝对时间，统计按照用户指定的时区划分日期。不能直接通过 UTC 日期统计用户的每日觉察次数，否则跨时区、跨午夜时会出现错误。

---

# 觉 JUE — iOS 详细开发文档（技术设计说明书）

**文档版本：** V1.0  
**产品名称：** 觉 JUE  
**文档类型：** Software Design Document（SDD）  
**适用阶段：** V1.0 完整产品开发  
**开发平台：** iOS  
**开发语言：** Swift 6  
**UI 框架：** SwiftUI  
**架构模式：** MVVM + Repository + Service  
**数据库：** SQLite + GRDB  
**图表：** Swift Charts  
**最低系统版本：** iOS 17.0  
**数据策略：** Local First（本地优先）  
**文档状态：** 技术实施基线

---

# 目录

1. 技术架构设计
2. 工程目录结构
3. 数据库完整设计
4. 数据库迁移与版本管理
5. 核心数据模型
6. 核心服务层设计
7. 核心业务算法
8. SwiftUI 页面实现方案
9. 页面状态管理与导航
10. 设计系统落地规范
11. 本地通知与系统集成
12. 数据备份与恢复
13. 开发阶段与实施计划
14. 测试策略
15. 性能与稳定性要求
16. 隐私与数据安全
17. 异常处理规范
18. 发布与交付规范
19. 开发验收标准
20. 开发实施注意事项

---

# 1. 技术架构设计

## 1.1 技术选型

| 技术模块 | 技术方案 | 说明 |
|---|---|---|
| 开发语言 | Swift 6 | 严格并发安全 |
| 最低系统 | iOS 17.0 | 统一系统能力基线 |
| UI 框架 | SwiftUI | 声明式 UI |
| 架构模式 | MVVM | UI 与业务状态分离 |
| 数据访问 | Repository | 隔离数据持久化 |
| 业务服务 | Service Layer | 封装业务逻辑 |
| 本地数据库 | SQLite | 持久化存储 |
| 数据库框架 | GRDB.swift | SQL、事务、迁移、观察 |
| 图表 | Swift Charts | 统计可视化 |
| 通知 | UserNotifications | 本地提醒 |
| 桌面组件 | WidgetKit | 快速觉察 |
| 快捷操作 | App Intents | Siri、快捷指令 |
| 生物认证 | LocalAuthentication | Face ID |
| 数据序列化 | Codable | JSON 导入导出 |
| 测试 | XCTest / Swift Testing | 自动化测试 |
| 依赖管理 | Swift Package Manager | 依赖管理 |

### 为什么选择 SQLite + GRDB？

本项目不建议同时使用 SwiftData 和 SQLite。

原因：

1. 觉察事件是核心数据，涉及较多条件查询。
2. 统计模块需要执行 SQL 聚合查询。
3. 历史记录需要多条件筛选。
4. 数据导入导出需要控制事务。
5. 未来可能需要增加云同步和增量数据同步。

GRDB 能够直接使用 SQLite 的 SQL 能力，并提供数据库迁移、事务和数据变化观察能力。

官方项目：

https://github.com/groue/GRDB.swift

GRDB 数据库迁移参考：

https://github.com/groue/GRDB.swift/blob/master/Documentation/Migrations.md

## 1.2 整体架构

采用分层架构：

```text
┌──────────────────────────────────────────┐
│                 Presentation             │
│                                          │
│  SwiftUI Views                           │
│  ViewModels                              │
│  Navigation                              │
│  DesignSystem                            │
└────────────────────┬─────────────────────┘
                     │
                     ▼
┌──────────────────────────────────────────┐
│                Service Layer             │
│                                          │
│  AwarenessService                        │
│  MeditationService                       │
│  StatisticsService                       │
│  JournalService                          │
│  PracticeService                         │
│  QuoteService                            │
│  BackupService                           │
│  ReminderService                         │
└────────────────────┬─────────────────────┘
                     │
                     ▼
┌──────────────────────────────────────────┐
│              Repository Layer            │
│                                          │
│  AwarenessRepository                     │
│  MeditationRepository                    │
│  StatisticsRepository                    │
│  JournalRepository                       │
│  PracticeRepository                      │
│  QuoteRepository                         │
└────────────────────┬─────────────────────┘
                     │
                     ▼
┌──────────────────────────────────────────┐
│              Persistence Layer           │
│                                          │
│  GRDB                                    │
│  SQLite                                  │
│  DatabaseMigrator                        │
│  DatabasePool                            │
└──────────────────────────────────────────┘
```

系统外围能力：

```text
┌──────────────────────────────────────────┐
│               System Services            │
│                                          │
│  UserNotifications                       │
│  WidgetKit                               │
│  App Intents                             │
│  LocalAuthentication                     │
│  FileManager                             │
│  BackgroundTasks                         │
└──────────────────────────────────────────┘
```

## 1.3 分层职责

### Presentation Layer

负责：
- 页面展示。
- 用户输入。
- 页面状态。
- 导航。
- 动画。
- 交互反馈。

禁止：
- 直接执行 SQL。
- 直接操作数据库。
- 在 View 中计算复杂统计。
- 在 View 中实现静坐计时业务逻辑。

### ViewModel Layer

负责：
- 接收用户操作。
- 调用 Service。
- 管理页面状态。
- 将业务数据转换为 UI 数据。
- 管理异步加载状态。
- 错误信息转换。

不负责：
- 数据库访问。
- 数据持久化细节。
- 核心业务规则。

### Service Layer

负责：
- 核心业务逻辑。
- 数据校验。
- 事务协调。
- 静坐计时计算。
- 统计口径。
- 数据备份。
- 异常恢复。

### Repository Layer

负责：
- SQL 查询。
- 数据插入。
- 数据更新。
- 数据删除。
- 数据观察。
- 事务执行。

### Persistence Layer

负责：
- 数据库连接。
- SQLite 配置。
- 数据库迁移。
- 数据库文件管理。
- 数据库完整性。

## 1.4 并发模型

建议使用以下约定：

- Service 使用 `actor` 管理业务操作。
- Repository 使用 GRDB 的 `DatabasePool`。
- UI ViewModel 使用 `@MainActor @Observable`。
- 跨线程传递的模型使用 `Sendable`。
- 数据库写操作通过事务执行。
- 不允许在主线程执行耗时 SQL 查询。

示意：

```swift
@MainActor
@Observable
final class AwarenessViewModel {
    private let service: any AwarenessServiceProtocol

    var todayCount: Int = 0
    var isLoading = false

    init(service: any AwarenessServiceProtocol) {
        self.service = service
    }

    func recordDailyAwareness() async {
        do {
            try await service.recordDaily()
        } catch {
            // 转换为 UI 错误状态
        }
    }
}
```

具体 Service 和 Repository 的并发边界应统一由项目架构实现，避免对同一个 GRDB 连接进行无约束的跨 Actor 访问。

---

# 2. 工程目录结构

采用 Feature First（按业务模块组织）与 Layered Architecture（分层架构）结合的方式。

```text
JUE/
│
├── App/
│   ├── JUEApp.swift
│   ├── AppDelegate.swift
│   ├── AppContainer.swift
│   ├── AppEnvironment.swift
│   ├── AppRouter.swift
│   └── AppLifecycleManager.swift
│
├── Core/
│   │
│   ├── Database/
│   │   ├── DatabaseManager.swift
│   │   ├── DatabaseMigrator.swift
│   │   ├── DatabaseConfiguration.swift
│   │   ├── DatabaseError.swift
│   │   └── Migrations/
│   │       ├── Migration_v1.swift
│   │       └── Migration_v2.swift
│   │
│   ├── Models/
│   │   ├── AwarenessEvent.swift
│   │   ├── MeditationSession.swift
│   │   ├── MeditationPause.swift
│   │   ├── ThoughtCategory.swift
│   │   ├── AwarenessContext.swift
│   │   ├── DailyJournal.swift
│   │   ├── PracticePlan.swift
│   │   └── DailyStatistics.swift
│   │
│   ├── Repositories/
│   │   ├── Protocols/
│   │   │   ├── AwarenessRepositoryProtocol.swift
│   │   │   ├── MeditationRepositoryProtocol.swift
│   │   │   ├── JournalRepositoryProtocol.swift
│   │   │   ├── StatisticsRepositoryProtocol.swift
│   │   │   └── PracticeRepositoryProtocol.swift
│   │   │
│   │   └── GRDB/
│   │       ├── GRDBAwarenessRepository.swift
│   │       ├── GRDBMeditationRepository.swift
│   │       ├── GRDBJournalRepository.swift
│   │       ├── GRDBStatisticsRepository.swift
│   │       └── GRDBPracticeRepository.swift
│   │
│   ├── Services/
│   │   ├── AwarenessService.swift
│   │   ├── MeditationService.swift
│   │   ├── StatisticsService.swift
│   │   ├── JournalService.swift
│   │   ├── PracticeService.swift
│   │   ├── QuoteService.swift
│   │   ├── ReminderService.swift
│   │   └── BackupService.swift
│   │
│   ├── Utilities/
│   │   ├── DateProvider.swift
│   │   ├── CalendarProvider.swift
│   │   ├── DurationCalculator.swift
│   │   ├── UUIDGenerator.swift
│   │   └── JSONEncoderFactory.swift
│   │
│   └── Extensions/
│
├── Features/
│   │
│   ├── Awareness/
│   │   ├── Views/
│   │   │   ├── HomeView.swift
│   │   │   ├── QuickAwarenessView.swift
│   │   │   ├── AwarenessDetailView.swift
│   │   │   └── DailyAwarenessView.swift
│   │   ├── Components/
│   │   │   ├── AwarenessButton.swift
│   │   │   ├── TodayCounterCard.swift
│   │   │   └── RecentAwarenessList.swift
│   │   └── ViewModels/
│   │       ├── HomeViewModel.swift
│   │       └── AwarenessViewModel.swift
│   │
│   ├── Meditation/
│   │   ├── Views/
│   │   │   ├── MeditationPrepareView.swift
│   │   │   ├── MeditationRunningView.swift
│   │   │   ├── MeditationPauseView.swift
│   │   │   ├── MeditationEndView.swift
│   │   │   └── MeditationReportView.swift
│   │   ├── Components/
│   │   │   ├── MeditationTimer.swift
│   │   │   ├── MeditationCircle.swift
│   │   │   └── MeditationControls.swift
│   │   └── ViewModels/
│   │       └── MeditationViewModel.swift
│   │
│   ├── History/
│   │   ├── Views/
│   │   │   ├── HistoryView.swift
│   │   │   ├── HistoryFilterView.swift
│   │   │   └── HistoryDetailView.swift
│   │   └── ViewModels/
│   │       └── HistoryViewModel.swift
│   │
│   ├── Statistics/
│   │   ├── Views/
│   │   │   ├── StatisticsView.swift
│   │   │   ├── DailyStatisticsView.swift
│   │   │   ├── WeeklyStatisticsView.swift
│   │   │   ├── MonthlyStatisticsView.swift
│   │   │   ├── YearlyStatisticsView.swift
│   │   │   └── AwarenessTrendView.swift
│   │   ├── Components/
│   │   │   ├── StatisticsCard.swift
│   │   │   ├── AwarenessTrendChart.swift
│   │   │   ├── CategoryPieChart.swift
│   │   │   └── TimeDistributionChart.swift
│   │   └── ViewModels/
│   │       └── StatisticsViewModel.swift
│   │
│   ├── Practice/
│   │   ├── Views/
│   │   │   ├── PracticeCenterView.swift
│   │   │   ├── PracticePlanView.swift
│   │   │   └── PracticePlanEditorView.swift
│   │   └── ViewModels/
│   │
│   ├── Journal/
│   │   ├── Views/
│   │   │   ├── JournalListView.swift
│   │   │   ├── JournalEditorView.swift
│   │   │   └── JournalDetailView.swift
│   │   └── ViewModels/
│   │
│   ├── Quotes/
│   │   ├── Views/
│   │   │   ├── QuoteView.swift
│   │   │   └── FavoriteQuotesView.swift
│   │   └── ViewModels/
│   │
│   └── Profile/
│       ├── Views/
│       │   ├── ProfileView.swift
│       │   ├── SettingsView.swift
│       │   ├── ReminderSettingsView.swift
│       │   ├── PrivacySettingsView.swift
│       │   └── DataManagementView.swift
│       └── ViewModels/
│
├── DesignSystem/
│   ├── Theme/
│   │   ├── JUEColors.swift
│   │   ├── JUETypography.swift
│   │   ├── JUESpacing.swift
│   │   └── JUETheme.swift
│   ├── Components/
│   │   ├── JUEButton.swift
│   │   ├── JUECard.swift
│   │   ├── JUESectionHeader.swift
│   │   ├── JUEEmptyState.swift
│   │   ├── JUELoadingView.swift
│   │   └── JUEErrorView.swift
│   └── Modifiers/
│
├── SystemIntegration/
│   ├── Notifications/
│   ├── Widgets/
│   ├── AppIntents/
│   ├── Authentication/
│   └── Backup/
│
├── Resources/
│   ├── Assets.xcassets
│   ├── Quotes.json
│   └── Localizable.xcstrings
│
├── Tests/
│   ├── UnitTests/
│   ├── IntegrationTests/
│   ├── UITests/
│   ├── Fixtures/
│   └── Mocks/
│
└── Package.swift
```

说明：

- `Core` 存放领域模型、服务和数据访问。
- `Features` 按功能组织页面。
- `DesignSystem` 管理统一 UI 规范。
- `SystemIntegration` 管理 iOS 系统能力。
- `Tests` 按测试类型组织。
- Widget Extension 独立建立 Xcode Target，不应直接当作普通 App 页面处理。

---

# 3. 数据库完整设计

## 3.1 数据库基础规范

数据库文件：

```text
jue.sqlite
```

建议路径：

```text
Application Support/JUE/jue.sqlite
```

数据库采用 SQLite WAL 模式。

初始化配置：

```sql
PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;
PRAGMA synchronous = NORMAL;
PRAGMA busy_timeout = 5000;
PRAGMA temp_store = MEMORY;
```

说明：

- WAL：提高读写并发能力。
- foreign_keys：启用外键检查。
- synchronous=NORMAL：适合本地应用的性能与持久性平衡。
- busy_timeout：降低短暂数据库锁冲突导致的失败。

所有数据库时间统一使用：

**Unix Timestamp，单位毫秒，表示 UTC 时间。**

例如：

```text
2026-12-08T08:00:00+08:00

对应 UTC：

2026-12-08T00:00:00Z
```

SQLite 使用 INTEGER 存储。

## 3.2 数据表清单

| 序号 | 表名 | 用途 |
|---|---|---|
| 1 | user_profile | 本地用户资料 |
| 2 | awareness_event | 觉察事件 |
| 3 | meditation_session | 静坐场次 |
| 4 | meditation_pause | 静坐暂停区间 |
| 5 | thought_category | 念头分类 |
| 6 | awareness_context | 觉察场景 |
| 7 | daily_journal | 修行日记 |
| 8 | practice_plan | 修行计划 |
| 9 | practice_completion | 计划执行记录 |
| 10 | quote | 每日语录 |
| 11 | quote_favorite | 收藏语录 |
| 12 | reminder_setting | 提醒配置 |
| 13 | app_settings | 应用配置 |
| 14 | daily_summary | 每日统计缓存 |

共 14 张业务表。

GRDB 自己维护的迁移元数据由 `DatabaseMigrator` 管理，不另外创建重复的迁移表。

---

## 3.3 user_profile：用户资料表

```sql
CREATE TABLE user_profile (
    id TEXT PRIMARY KEY,

    nickname TEXT NOT NULL DEFAULT '修行者',

    avatar_path TEXT,

    timezone_id TEXT NOT NULL DEFAULT 'Asia/Shanghai',

    created_at INTEGER NOT NULL,

    updated_at INTEGER NOT NULL
);
```

设计说明：

第一版不需要用户注册系统。

本表仅作为本地用户配置载体，默认只存在一条记录。

timezone_id 保存 IANA 时区标识，例如：

```text
Asia/Shanghai
America/Los_Angeles
Asia/Tokyo
```

不能只保存 UTC+8 这样的固定偏移量，因为夏令时会导致计算错误。

---

## 3.4 awareness_event：觉察事件表

这是整个应用最重要的数据表。

```sql
CREATE TABLE awareness_event (
    id TEXT PRIMARY KEY,

    session_id TEXT,

    mode INTEGER NOT NULL,

    event_time INTEGER NOT NULL,

    category_id TEXT,

    context_id TEXT,

    delay_level INTEGER NOT NULL DEFAULT 0,

    return_status INTEGER NOT NULL DEFAULT 0,

    return_time INTEGER,

    note TEXT,

    created_at INTEGER NOT NULL,

    updated_at INTEGER NOT NULL,

    deleted_at INTEGER,

    CHECK (mode IN (1, 2)),

    CHECK (
        (mode = 1 AND session_id IS NOT NULL)
        OR
        (mode = 2 AND session_id IS NULL)
    ),

    CHECK (delay_level BETWEEN 0 AND 3),

    CHECK (return_status IN (0, 1, 2)),

    CHECK (
        (return_status = 1 AND return_time IS NOT NULL)
        OR
        (return_status != 1 AND return_time IS NULL)
    ),

    FOREIGN KEY (session_id)
        REFERENCES meditation_session(id)
        ON DELETE RESTRICT,

    FOREIGN KEY (category_id)
        REFERENCES thought_category(id)
        ON DELETE RESTRICT,

    FOREIGN KEY (context_id)
        REFERENCES awareness_context(id)
        ON DELETE RESTRICT
);
```

字段定义：

| 字段 | 类型 | 说明 |
|---|---|---|
| id | TEXT | UUID |
| session_id | TEXT | 静坐场次 |
| mode | INTEGER | 1静坐、2日常 |
| event_time | INTEGER | 事件发生时间 |
| category_id | TEXT | 念头分类 |
| context_id | TEXT | 发生场景 |
| delay_level | INTEGER | 觉察迟缓程度 |
| return_status | INTEGER | 回归状态 |
| return_time | INTEGER | 回归时间 |
| note | TEXT | 备注 |
| created_at | INTEGER | 创建时间 |
| updated_at | INTEGER | 修改时间 |
| deleted_at | INTEGER | 软删除时间 |

delay_level：

```text
0 = 未填写
1 = 很快发现
2 = 过一会儿发现
3 = 陷入较久后发现
```

return_status：

```text
0 = 未填写
1 = 已回归
2 = 尚未回归
```

mode：

```text
1 = 静坐觉察
2 = 日常觉察
```

索引：

```sql
CREATE INDEX idx_awareness_event_time
ON awareness_event(event_time)
WHERE deleted_at IS NULL;

CREATE INDEX idx_awareness_event_mode_time
ON awareness_event(mode, event_time)
WHERE deleted_at IS NULL;

CREATE INDEX idx_awareness_event_category_time
ON awareness_event(category_id, event_time)
WHERE deleted_at IS NULL;

CREATE INDEX idx_awareness_event_context_time
ON awareness_event(context_id, event_time)
WHERE deleted_at IS NULL;

CREATE INDEX idx_awareness_event_session
ON awareness_event(session_id)
WHERE deleted_at IS NULL;
```

重要规则：

1. 每次有效觉察都生成独立 UUID。
2. 不因短时间内连续点击而自动合并。
3. 静坐模式必须关联静坐场次。
4. 日常模式不能关联静坐场次。
5. 默认使用软删除。
6. 所有统计排除 deleted_at 不为空的记录。

---

## 3.5 meditation_session：静坐场次表

```sql
CREATE TABLE meditation_session (
    id TEXT PRIMARY KEY,

    start_time INTEGER NOT NULL,

    end_time INTEGER,

    target_duration INTEGER NOT NULL DEFAULT 900,

    actual_duration INTEGER NOT NULL DEFAULT 0,

    session_status INTEGER NOT NULL DEFAULT 0,

    session_type INTEGER NOT NULL DEFAULT 1,

    self_rating INTEGER,

    note TEXT,

    last_checkpoint_at INTEGER,

    created_at INTEGER NOT NULL,

    updated_at INTEGER NOT NULL,

    deleted_at INTEGER,

    CHECK (target_duration > 0),

    CHECK (actual_duration >= 0),

    CHECK (session_status BETWEEN 0 AND 4),

    CHECK (session_type BETWEEN 1 AND 5),

    CHECK (
        self_rating IS NULL
        OR self_rating BETWEEN 1 AND 5
    ),

    CHECK (
        end_time IS NULL
        OR end_time >= start_time
    )
);
```

session_status：

```text
0 = 进行中
1 = 暂停中
2 = 已完成
3 = 提前结束
4 = 异常中断
```

session_type：

```text
1 = 自由静坐
2 = 调息
3 = 守一
4 = 静心
5 = 自定义
```

索引：

```sql
CREATE INDEX idx_meditation_session_start
ON meditation_session(start_time)
WHERE deleted_at IS NULL;

CREATE INDEX idx_meditation_session_status
ON meditation_session(session_status)
WHERE deleted_at IS NULL;
```

注意：

actual_duration 是最终确认的有效时长缓存，不是计时的唯一依据。

有效时长必须能够通过开始时间和暂停区间重新计算。

---

## 3.6 meditation_pause：静坐暂停区间表

```sql
CREATE TABLE meditation_pause (
    id TEXT PRIMARY KEY,

    session_id TEXT NOT NULL,

    pause_time INTEGER NOT NULL,

    resume_time INTEGER,

    created_at INTEGER NOT NULL,

    CHECK (
        resume_time IS NULL
        OR resume_time >= pause_time
    ),

    FOREIGN KEY (session_id)
        REFERENCES meditation_session(id)
        ON DELETE RESTRICT
);
```

索引：

```sql
CREATE INDEX idx_meditation_pause_session
ON meditation_pause(session_id);

CREATE INDEX idx_meditation_pause_time
ON meditation_pause(pause_time);
```

一个静坐场次允许存在多条暂停记录，但同一场次最多允许存在一条尚未恢复的暂停记录。

```sql
CREATE UNIQUE INDEX idx_meditation_pause_open
ON meditation_pause(session_id)
WHERE resume_time IS NULL;
```

---

## 3.7 thought_category：念头分类表

```sql
CREATE TABLE thought_category (
    id TEXT PRIMARY KEY,

    name TEXT NOT NULL,

    icon TEXT,

    sort_order INTEGER NOT NULL DEFAULT 0,

    is_default INTEGER NOT NULL DEFAULT 0,

    is_enabled INTEGER NOT NULL DEFAULT 1,

    created_at INTEGER NOT NULL,

    updated_at INTEGER NOT NULL,

    deleted_at INTEGER,

    CHECK (is_default IN (0, 1)),

    CHECK (is_enabled IN (0, 1))
);
```

默认数据：

```sql
INSERT INTO thought_category
(id, name, icon, sort_order, is_default, is_enabled, created_at, updated_at)
VALUES
('cat_memory', '回忆', 'clock', 1, 1, 1, 0, 0),
('cat_worry', '担忧', 'cloud', 2, 1, 1, 0, 0),
('cat_desire', '欲望', 'heart', 3, 1, 1, 0, 0),
('cat_emotion', '情绪', 'activity', 4, 1, 1, 0, 0),
('cat_fantasy', '幻想', 'sparkles', 5, 1, 1, 0, 0),
('cat_work', '工作', 'briefcase', 6, 1, 1, 0, 0),
('cat_body', '身体', 'user', 7, 1, 1, 0, 0),
('cat_other', '其他', 'circle', 8, 1, 1, 0, 0);
```

实际初始化时，时间字段应由 DateProvider 生成真实 UTC 时间，不使用上面示例中的 0。

---

## 3.8 awareness_context：觉察场景表

```sql
CREATE TABLE awareness_context (
    id TEXT PRIMARY KEY,

    name TEXT NOT NULL,

    sort_order INTEGER NOT NULL DEFAULT 0,

    is_default INTEGER NOT NULL DEFAULT 0,

    is_enabled INTEGER NOT NULL DEFAULT 1,

    created_at INTEGER NOT NULL,

    updated_at INTEGER NOT NULL,

    deleted_at INTEGER,

    CHECK (is_default IN (0, 1)),

    CHECK (is_enabled IN (0, 1))
);
```

默认场景：

```sql
INSERT INTO awareness_context
(id, name, sort_order, is_default, is_enabled, created_at, updated_at)
VALUES
('ctx_work', '工作', 1, 1, 1, 0, 0),
('ctx_study', '学习', 2, 1, 1, 0, 0),
('ctx_life', '生活', 3, 1, 1, 0, 0),
('ctx_walking', '行走', 4, 1, 1, 0, 0),
('ctx_rest', '休息', 5, 1, 1, 0, 0),
('ctx_emotion', '情绪', 6, 1, 1, 0, 0),
('ctx_other', '其他', 7, 1, 1, 0, 0);
```

---

## 3.9 daily_journal：修行日记表

```sql
CREATE TABLE daily_journal (
    id TEXT PRIMARY KEY,

    journal_date TEXT NOT NULL,

    timezone_id TEXT NOT NULL,

    content TEXT NOT NULL DEFAULT '',

    self_rating INTEGER,

    created_at INTEGER NOT NULL,

    updated_at INTEGER NOT NULL,

    deleted_at INTEGER,

    CHECK (
        self_rating IS NULL
        OR self_rating BETWEEN 1 AND 5
    )
);
```

索引：

```sql
CREATE UNIQUE INDEX idx_daily_journal_date
ON daily_journal(journal_date)
WHERE deleted_at IS NULL;

CREATE INDEX idx_daily_journal_updated
ON daily_journal(updated_at);
```

一个本地日期默认对应一篇日记。

journal_date 格式：

```text
2026-12-08
```

注意：

journal_date 是用户当地的自然日，不是 UTC 日期。

创建日记时必须同时保存 timezone_id，避免未来更改时区后无法追溯原始日期。

---

## 3.10 practice_plan：修行计划表

```sql
CREATE TABLE practice_plan (
    id TEXT PRIMARY KEY,

    name TEXT NOT NULL,

    description TEXT,

    plan_type INTEGER NOT NULL,

    target_value INTEGER NOT NULL DEFAULT 1,

    target_unit INTEGER NOT NULL DEFAULT 1,

    repeat_rule TEXT NOT NULL,

    start_date TEXT NOT NULL,

    end_date TEXT,

    is_enabled INTEGER NOT NULL DEFAULT 1,

    created_at INTEGER NOT NULL,

    updated_at INTEGER NOT NULL,

    deleted_at INTEGER,

    CHECK (plan_type BETWEEN 1 AND 5),

    CHECK (target_value > 0),

    CHECK (target_unit BETWEEN 1 AND 4),

    CHECK (is_enabled IN (0, 1))
);
```

plan_type：

```text
1 = 静坐计划
2 = 日常觉察计划
3 = 修行日记计划
4 = 综合计划
5 = 自定义计划
```

target_unit：

```text
1 = 次
2 = 分钟
3 = 小时
4 = 天
```

repeat_rule 使用 JSON 字符串存储。

示例：

```json
{
  "type": "weekly",
  "weekdays": [1, 2, 3, 4, 5, 6, 7]
}
```

---

## 3.11 practice_completion：计划执行记录表

```sql
CREATE TABLE practice_completion (
    id TEXT PRIMARY KEY,

    plan_id TEXT NOT NULL,

    completion_date TEXT NOT NULL,

    actual_value INTEGER NOT NULL DEFAULT 0,

    is_completed INTEGER NOT NULL DEFAULT 0,

    note TEXT,

    created_at INTEGER NOT NULL,

    updated_at INTEGER NOT NULL,

    FOREIGN KEY (plan_id)
        REFERENCES practice_plan(id)
        ON DELETE RESTRICT,

    CHECK (actual_value >= 0),

    CHECK (is_completed IN (0, 1))
);
```

索引：

```sql
CREATE INDEX idx_practice_completion_plan_date
ON practice_completion(plan_id, completion_date);
```

---

## 3.12 quote：每日语录表

```sql
CREATE TABLE quote (
    id TEXT PRIMARY KEY,

    content TEXT NOT NULL,

    author TEXT,

    source TEXT,

    explanation TEXT,

    category TEXT,

    sort_order INTEGER NOT NULL DEFAULT 0,

    created_at INTEGER NOT NULL
);
```

语录建议通过 JSON 资源初始化，再导入数据库。

来源信息必须经过审核，不允许将未经核实的网络语句直接标记为经典原文。

---

## 3.13 quote_favorite：收藏语录表

```sql
CREATE TABLE quote_favorite (
    id TEXT PRIMARY KEY,

    quote_id TEXT NOT NULL,

    created_at INTEGER NOT NULL,

    FOREIGN KEY (quote_id)
        REFERENCES quote(id)
        ON DELETE RESTRICT
);
```

索引：

```sql
CREATE UNIQUE INDEX idx_quote_favorite_unique
ON quote_favorite(quote_id);
```

---

## 3.14 reminder_setting：提醒配置表

```sql
CREATE TABLE reminder_setting (
    id TEXT PRIMARY KEY,

    reminder_type INTEGER NOT NULL,

    title TEXT NOT NULL,

    hour INTEGER NOT NULL,

    minute INTEGER NOT NULL,

    weekdays TEXT,

    is_enabled INTEGER NOT NULL DEFAULT 1,

    created_at INTEGER NOT NULL,

    updated_at INTEGER NOT NULL,

    CHECK (reminder_type BETWEEN 1 AND 4),

    CHECK (hour BETWEEN 0 AND 23),

    CHECK (minute BETWEEN 0 AND 59),

    CHECK (is_enabled IN (0, 1))
);
```

reminder_type：

```text
1 = 静坐提醒
2 = 日常觉察提醒
3 = 日记提醒
4 = 自定义提醒
```

weekdays 为 JSON 数组。

示例：

```json
[1, 2, 3, 4, 5]
```

---

## 3.15 app_settings：应用配置表

```sql
CREATE TABLE app_settings (
    key TEXT PRIMARY KEY,

    value TEXT NOT NULL,

    updated_at INTEGER NOT NULL
);
```

示例：

| key | value |
|---|---|
| theme_mode | system |
| haptic_enabled | true |
| meditation_default_duration | 900 |
| keep_screen_on | false |
| biometric_lock | false |
| reporting_timezone | Asia/Shanghai |
| reminder_enabled | true |

注意：敏感凭证不能保存在此表，应使用 Keychain。

---

## 3.16 daily_summary：每日统计缓存表

本表属于派生数据，不是原始业务数据。

```sql
CREATE TABLE daily_summary (
    id TEXT PRIMARY KEY,

    local_date TEXT NOT NULL,

    timezone_id TEXT NOT NULL,

    daily_count INTEGER NOT NULL DEFAULT 0,

    meditation_count INTEGER NOT NULL DEFAULT 0,

    daily_awareness_count INTEGER NOT NULL DEFAULT 0,

    meditation_duration INTEGER NOT NULL DEFAULT 0,

    meditation_sessions INTEGER NOT NULL DEFAULT 0,

    updated_at INTEGER NOT NULL,

    CHECK (daily_count >= 0),

    CHECK (meditation_count >= 0),

    CHECK (daily_awareness_count >= 0),

    CHECK (meditation_duration >= 0)
);
```

索引：

```sql
CREATE UNIQUE INDEX idx_daily_summary_date_timezone
ON daily_summary(local_date, timezone_id);
```

使用原则：

- 原始数据始终是真实数据源。
- 汇总表只是缓存。
- 缓存错误可以删除后重新计算。
- 不允许仅依赖 daily_summary 恢复原始记录。

V1.0 可以先实现实时聚合，只有经过性能测试确认需要时再启用该缓存。

---

# 4. 数据库迁移与版本管理

## 4.1 迁移策略

使用 GRDB `DatabaseMigrator`。

迁移版本使用不可重复的字符串。

例如：

```text
v1_initial
v2_add_awareness_context
v3_add_return_time
v4_add_daily_summary
```

规则：

1. 已发布的迁移不能修改。
2. 结构变化必须创建新迁移。
3. 每次升级必须执行数据库备份保护。
4. 迁移失败必须终止启动流程并提供恢复提示。
5. 数据迁移必须具备可测试性。

## 4.2 初始化代码

```swift
import GRDB

final class DatabaseManager {

    let dbPool: DatabasePool

    init(databaseURL: URL) throws {

        var configuration = Configuration()

        configuration.foreignKeysEnabled = true

        configuration.busyMode = .timeout(5)

        configuration.prepareDatabase { db in
            try db.execute(
                sql: "PRAGMA journal_mode = WAL"
            )

            try db.execute(
                sql: "PRAGMA synchronous = NORMAL"
            )

            try db.execute(
                sql: "PRAGMA temp_store = MEMORY"
            )
        }

        dbPool = try DatabasePool(
            path: databaseURL.path,
            configuration: configuration
        )

        try Self.migrator.migrate(dbPool)
    }

    static var migrator: DatabaseMigrator {

        var migrator = DatabaseMigrator()

        migrator.registerMigration("v1_initial") { db in
            // 创建全部 V1 表
            // 创建索引
            // 初始化默认分类
            // 初始化默认场景
        }

        return migrator
    }
}
```

实际项目应将每个迁移放入独立文件，避免一个文件承载所有 DDL。

## 4.3 事务规范

所有跨表业务操作使用事务。

例如：创建一次静坐觉察。

```swift
try await dbPool.write { db in

    try awarenessEvent.insert(db)

    // 同一事务中执行必要的数据更新

}
```

如果任何步骤失败，整个事务回滚。

---

# 5. 核心数据模型

建议采用领域模型和数据库 Record 模型分离的方式。

示例：

```swift
enum AwarenessMode: Int, Codable, Sendable {
    case meditation = 1
    case daily = 2
}

enum ReturnStatus: Int, Codable, Sendable {
    case unknown = 0
    case returned = 1
    case notReturned = 2
}

enum MeditationStatus: Int, Codable, Sendable {
    case running = 0
    case paused = 1
    case completed = 2
    case endedEarly = 3
    case interrupted = 4
}

struct AwarenessEvent: Identifiable, Codable, Sendable {

    let id: UUID

    let sessionID: UUID?

    let mode: AwarenessMode

    let eventTime: Date

    var categoryID: UUID?

    var contextID: UUID?

    var delayLevel: Int

    var returnStatus: ReturnStatus

    var returnTime: Date?

    var note: String?
}
```

静坐模型：

```swift
struct MeditationSession: Identifiable, Codable, Sendable {

    let id: UUID

    let startTime: Date

    var endTime: Date?

    let targetDuration: Int

    var actualDuration: Int

    var status: MeditationStatus

    var selfRating: Int?

    var note: String?
}
```

所有数据库 Record 与领域模型之间使用明确的转换方法。

不要将 GRDB 数据库连接对象、Row 对象或数据库游标传入 ViewModel。

---

# 6. 核心服务层接口设计

## 6.1 服务接口总览

| Service | 负责内容 |
|---|---|
| AwarenessService | 觉察记录管理 |
| MeditationService | 静坐生命周期和计时 |
| StatisticsService | 统计计算 |
| JournalService | 修行日记 |
| BackupService | 数据备份与恢复 |
| PracticeService | 修行计划 |
| QuoteService | 语录管理 |
| ReminderService | 提醒管理 |

核心五个 Service 必须优先完成。

## 6.2 AwarenessService

### 职责

- 创建日常觉察。
- 创建静坐觉察。
- 修改觉察。
- 删除觉察。
- 撤销记录。
- 更新分类。
- 更新回归状态。
- 查询历史事件。

### Protocol

```swift
protocol AwarenessServiceProtocol: Sendable {

    func recordDaily(
        at date: Date
    ) async throws -> UUID

    func recordMeditation(
        sessionID: UUID,
        at date: Date
    ) async throws -> UUID

    func updateEvent(
        id: UUID,
        categoryID: UUID?,
        contextID: UUID?,
        delayLevel: Int,
        note: String?
    ) async throws

    func updateReturnStatus(
        id: UUID,
        status: ReturnStatus,
        returnTime: Date?
    ) async throws

    func deleteEvent(
        id: UUID
    ) async throws

    func undoEvent(
        id: UUID
    ) async throws

    func fetchEvents(
        from start: Date,
        to end: Date,
        mode: AwarenessMode?
    ) async throws -> [AwarenessEvent]
}
```

### 核心实现规则

记录日常觉察：

1. 生成 UUID。
2. 生成当前 UTC 时间。
3. mode = daily。
4. session_id = NULL。
5. 保存数据库。
6. 更新相关统计观察。
7. 返回事件 ID。

记录静坐觉察：

1. 验证静坐场次存在。
2. 验证静坐场次状态为 running。
3. 生成事件。
4. mode = meditation。
5. 写入 session_id。
6. 保存事件。
7. 更新 UI 数据。

所有新增事件必须在一个事务内完成。

## 6.3 MeditationService

这是第二个核心服务。

### 职责

- 创建静坐场次。
- 开始静坐。
- 暂停静坐。
- 恢复静坐。
- 结束静坐。
- 处理异常中断。
- 计算有效时长。
- 恢复进行中的静坐。
- 生成静坐报告。

### Protocol

```swift
protocol MeditationServiceProtocol: Sendable {

    func startSession(
        targetDuration: Int,
        type: Int
    ) async throws -> UUID

    func pauseSession(
        sessionID: UUID
    ) async throws

    func resumeSession(
        sessionID: UUID
    ) async throws

    func finishSession(
        sessionID: UUID,
        rating: Int?,
        note: String?
    ) async throws -> MeditationReport

    func interruptSession(
        sessionID: UUID
    ) async throws

    func recoverSession(
        sessionID: UUID,
        decision: RecoveryDecision
    ) async throws

    func calculateDuration(
        sessionID: UUID,
        asOf date: Date
    ) async throws -> Int

    func fetchActiveSession()
        async throws -> MeditationSession?
}
```

RecoveryDecision：

```swift
enum RecoveryDecision: Sendable {
    case resume
    case finish
    case discard
}
```

### 开始静坐

事务流程：

```text
检查是否存在进行中的静坐
          |
          v
检查目标时长
          |
          v
创建 meditation_session
          |
          v
保存 start_time
          |
          v
session_status = running
          |
          v
返回 session_id
```

规则：

同一用户同时只能存在一个未结束的静坐场次。

应在数据库事务中执行检查和创建，防止重复开始。

### 暂停静坐

事务：

1. 验证场次状态。
2. 检查是否存在未结束暂停区间。
3. 创建 meditation_pause。
4. 设置 pause_time。
5. 更新 session_status = paused。
6. 更新 updated_at。

### 恢复静坐

事务：

1. 查询最后一条未恢复暂停记录。
2. 设置 resume_time。
3. 更新 session_status = running。
4. 更新 updated_at。

### 结束静坐

事务：

1. 查询所有暂停区间。
2. 计算有效时长。
3. 保存 end_time。
4. 保存 actual_duration。
5. 保存自评。
6. 更新状态为 completed 或 endedEarly。
7. 保存备注。

---

## 6.4 StatisticsService

### 职责

- 今日统计。
- 每周统计。
- 每月统计。
- 年度统计。
- 分类分布。
- 场景分布。
- 觉察趋势。
- 静坐时长。
- 觉察密度。
- 回归完成率。

### Protocol

```swift
protocol StatisticsServiceProtocol: Sendable {

    func getDailyStatistics(
        date: Date,
        timezoneID: String
    ) async throws -> DailyStatistics

    func getWeeklyStatistics(
        date: Date,
        timezoneID: String
    ) async throws -> WeeklyStatistics

    func getMonthlyStatistics(
        date: Date,
        timezoneID: String
    ) async throws -> MonthlyStatistics

    func getYearlyStatistics(
        year: Int,
        timezoneID: String
    ) async throws -> YearlyStatistics

    func getCategoryDistribution(
        from start: Date,
        to end: Date,
        mode: AwarenessMode?
    ) async throws -> [CategoryStatistics]

    func getContextDistribution(
        from start: Date,
        to end: Date
    ) async throws -> [ContextStatistics]

    func getAwarenessTrend(
        from start: Date,
        to end: Date,
        timezoneID: String
    ) async throws -> [TrendPoint]

    func getAwarenessDensity(
        from start: Date,
        to end: Date
    ) async throws -> Double?

    func getReturnRate(
        from start: Date,
        to end: Date
    ) async throws -> Double?
}
```

### 统计结果模型

```swift
struct DailyStatistics: Sendable {

    let date: Date

    let totalCount: Int

    let meditationCount: Int

    let dailyCount: Int

    let meditationDuration: Int

    let sessionCount: Int

    let categoryDistribution: [CategoryStatistics]

    let contextDistribution: [ContextStatistics]

    let returnRate: Double?
}
```

注意：统计接口必须统一接受明确的时间范围或时区，不能在各个页面自行计算自然日。

---

## 6.5 JournalService

### 职责

- 创建日记。
- 修改日记。
- 删除日记。
- 查询日记。
- 查询某一天日记。
- 保存草稿。

### Protocol

```swift
protocol JournalServiceProtocol: Sendable {

    func createJournal(
        date: String,
        timezoneID: String,
        content: String
    ) async throws -> UUID

    func updateJournal(
        id: UUID,
        content: String,
        rating: Int?
    ) async throws

    func deleteJournal(
        id: UUID
    ) async throws

    func getJournal(
        date: String
    ) async throws -> DailyJournal?

    func getJournals(
        from startDate: String,
        to endDate: String
    ) async throws -> [DailyJournal]
}
```

日记保存原则：

- 支持自动保存。
- 输入时采用防抖。
- 离开页面前执行一次强制保存。
- 自动保存失败时保留当前编辑内容。
- 不因网络状态影响保存。

建议防抖间隔为 500～800ms。

---

## 6.6 BackupService

### 职责

- 导出全部数据。
- 导出指定时间范围数据。
- 校验备份文件。
- 导入备份文件。
- 合并备份。
- 覆盖恢复。
- 数据完整性检查。

### Protocol

```swift
protocol BackupServiceProtocol: Sendable {

    func exportAll() async throws -> URL

    func export(
        from start: Date,
        to end: Date
    ) async throws -> URL

    func validateBackup(
        fileURL: URL
    ) async throws -> BackupValidationResult

    func importBackup(
        fileURL: URL,
        mode: BackupImportMode
    ) async throws -> BackupImportResult

    func createDatabaseBackup()
        async throws -> URL
}
```

导入模式：

```swift
enum BackupImportMode: Sendable {
    case merge
    case replace
}
```

合并策略：

- UUID 相同的数据视为同一记录。
- 不重复插入相同 UUID。
- 不自动覆盖较新的用户数据。
- 冲突记录生成报告。
- 导入前自动备份数据库。

覆盖策略：

- 必须二次确认。
- 自动创建当前数据备份。
- 使用事务导入。
- 失败时回滚。

---

# 7. 核心业务算法

本章节直接决定产品数据是否准确，必须严格按照统一算法实现。

## 7.1 静坐有效时长计算

定义：

- 开始时间：S
- 结束时间：E
- 暂停区间：P1、P2……Pn

有效静坐时长：

```text
有效时长 = 总经过时长 - 暂停时长
```

公式：

\[
T_{active}=(E-S)-\sum_{i=1}^{n}(R_i-P_i)
\]

其中：

- Pi：第 i 次暂停时间。
- Ri：第 i 次恢复时间。

如果最后一次暂停尚未恢复，则使用当前时间作为恢复区间的右边界。

### 示例

开始：

09:00

暂停一次：

09:10～09:13

暂停二次：

09:20～09:22

结束：

09:30

计算：

```text
总时间 = 30分钟

暂停时间 = 3 + 2 = 5分钟

有效时长 = 30 - 5

         = 25分钟
```

### Swift 算法

```swift
struct PauseInterval: Sendable {
    let pauseTime: Date
    let resumeTime: Date?
}

struct DurationCalculator {

    static func calculate(
        start: Date,
        end: Date,
        pauses: [PauseInterval]
    ) -> Int {

        let total = max(
            0,
            end.timeIntervalSince(start)
        )

        let paused = pauses.reduce(0.0) { result, item in

            let pauseEnd = item.resumeTime ?? end

            let left = max(start, item.pauseTime)
            let right = min(end, pauseEnd)

            return result + max(
                0,
                right.timeIntervalSince(left)
            )
        }

        return max(
            0,
            Int(total - paused)
        )
    }
}
```

生产环境还需要校验暂停区间不重叠，避免异常数据导致重复扣除。

## 7.2 静坐计时与中断恢复

必须明确区分：

- UI 显示计时。
- 实际业务计时。
- 持久化时间。

不能使用：

```swift
timer += 1
```

作为最终静坐时长。

因为：
- iOS 可能挂起应用。
- 后台 Timer 不保证持续执行。
- App 可能被系统终止。
- 设备可能重启。

### 推荐方案

使用：

1. Date 保存 UTC 时间点。
2. ContinuousClock 计算当前进程内的连续时间差。
3. SQLite 保存开始时间和暂停区间。
4. App 生命周期事件更新检查点。
5. App 重启时提供恢复确认。

### 运行中计时

UI 可以使用：

```swift
Timer.publish(
    every: 1,
    on: .main,
    in: .common
)
.autoconnect()
```

但是它只负责刷新界面。

实际时间通过业务服务计算。

### 后台处理

App 进入后台时：

- 保存当前 session 状态。
- 保存 last_checkpoint_at。
- 确保数据库事务完成。
- 不依赖后台 Timer。

App 回到前台时：

- 查询当前 session。
- 查询暂停区间。
- 根据绝对时间重新计算显示时长。
- 恢复 UI。

### App 被终止后恢复

启动时：

```text
查询未结束的静坐场次
         |
         v
是否存在 running / paused？
         |
         +---- 否 ----> 正常启动
         |
         +---- 是
               |
               v
         检查上次检查点
               |
               v
         展示恢复界面
               |
       ┌───────┼────────┐
       v       v        v
     继续    结束保存   放弃
       |       |        |
       v       v        v
     恢复    生成报告   软删除
```

对于短时间进入后台再返回，可以直接继续。

对于 App 被系统终止、设备重启或时间间隔异常，应要求用户确认，不能未经确认就把数小时甚至数天的时间计入静坐。

特别注意：iOS 不保证 App 在被系统终止前一定收到清理回调。因此不能依赖 `applicationWillTerminate` 保证数据持久化。

### 时间校准

运行期间使用 ContinuousClock，避免用户手动修改系统时间导致正在进行的计时突然变化。

跨进程恢复使用保存的 UTC 时间和系统当前时间估算。

如果检测到系统时间出现明显回拨或不合理跳变，应进入恢复确认状态。

设备重启后的绝对计时不可能仅靠旧进程的单调时钟恢复，因此必须明确这种情况的恢复策略。

## 7.3 跨午夜处理

例如：

静坐开始：

23:50

静坐结束：

次日 00:20

总时长：

30 分钟。

静坐场次必须作为一个完整 session 保存，不能拆成两个 session。

但是每日统计必须按照时间区间切分。

示例：

```text
12月08日 23:50
       |
       | 10分钟
       |
12月09日 00:00
       |
       | 20分钟
       |
12月09日 00:20
```

统计：

12月08日：10分钟。

12月09日：20分钟。

静坐场次总时长：30分钟。

觉察事件按照各自 event_time 归属自然日。

注意：静坐时长按有效活动区间分摊，暂停期间不计入任何一天。

实现方式：

将有效静坐区间切分为多个自然日区间，再对每个区间求交集。

## 7.4 UTC 存储与本地时间显示

数据库：

```text
event_time = UTC Unix Timestamp
```

显示：

```swift
var formatter = DateFormatter()

formatter.timeZone = TimeZone(
    identifier: timezoneID
)

formatter.dateFormat = "yyyy-MM-dd HH:mm"
```

统计时：

```swift
var calendar = Calendar(identifier: .gregorian)

calendar.timeZone = TimeZone(
    identifier: timezoneID
)
```

获取本地自然日：

```swift
let interval = calendar.dateInterval(
    of: .day,
    for: date
)
```

不能使用：

```swift
start + 86400
```

来计算第二天。

因为存在夏令时，自然日可能是 23 小时或 25 小时。

正确方法是使用 Calendar 的日期运算。

### 时区变化规则

建议区分：

- event_time：UTC 绝对时间。
- timezone_id：当前统计时区。
- journal_date：日记创建时的本地日期。

默认统计时区跟随用户设置。

用户更改统计时区时，历史觉察事件可以重新归入新时区的自然日，但原始 UTC 时间不变。

## 7.5 觉察密度计算

定义：

\[
D=\frac{N}{T}
\]

其中：

- N：静坐觉察次数。
- T：有效静坐小时数。

例如：

静坐30分钟。

觉察15次。

```text
D = 15 / 0.5

  = 30次/小时
```

注意：

- 只统计静坐觉察。
- 不将日常觉察混入静坐密度。
- 没有有效静坐时长时返回 null。
- 不把觉察密度越低解释为修行越好。

## 7.6 回归完成率计算

定义：

\[
R=\frac{N_{returned}}{N_{returned}+N_{notReturned}}\times100\%
\]

例如：

已填写回归状态20条。

其中已回归15条。

```text
回归率 = 15 / 20 × 100%

       = 75%
```

未填写回归状态的记录不进入分母。

如果没有任何已填写状态的记录，返回 null，不返回 0%。

## 7.7 统计时间区间算法

统一使用：

```text
[start, end)
```

即包含开始时间，不包含结束时间。

SQL：

```sql
SELECT COUNT(*)
FROM awareness_event
WHERE event_time >= ?
  AND event_time < ?
  AND deleted_at IS NULL;
```

这样可以避免相邻日期边界重复统计。

### 每日统计

使用用户时区获取当天起止时间。

### 每周统计

使用 Calendar 的 weekOfYear 或 dateInterval(of:.weekOfYear)。

### 每月统计

使用 Calendar 的 month 区间。

### 年度统计

使用 Calendar 的 year 区间。

不能通过字符串截取时间戳或简单除以 86400 实现日期统计。

## 7.8 统计 SQL 示例

今日总觉察：

```sql
SELECT COUNT(*)
FROM awareness_event
WHERE event_time >= :start
  AND event_time < :end
  AND deleted_at IS NULL;
```

静坐觉察：

```sql
SELECT COUNT(*)
FROM awareness_event
WHERE mode = 1
  AND event_time >= :start
  AND event_time < :end
  AND deleted_at IS NULL;
```

日常觉察：

```sql
SELECT COUNT(*)
FROM awareness_event
WHERE mode = 2
  AND event_time >= :start
  AND event_time < :end
  AND deleted_at IS NULL;
```

念头分类：

```sql
SELECT
    category_id,
    COUNT(*) AS total
FROM awareness_event
WHERE event_time >= :start
  AND event_time < :end
  AND deleted_at IS NULL
GROUP BY category_id
ORDER BY total DESC;
```

回归统计：

```sql
SELECT
    SUM(
        CASE
            WHEN return_status = 1 THEN 1
            ELSE 0
        END
    ) AS returned_count,

    SUM(
        CASE
            WHEN return_status IN (1, 2) THEN 1
            ELSE 0
        END
    ) AS evaluated_count

FROM awareness_event

WHERE event_time >= :start
  AND event_time < :end

  AND deleted_at IS NULL;
```

---

# 8. SwiftUI 页面实现方案

## 8.1 Tab 导航框架

底部四个 Tab：

```swift
enum AppTab: Hashable {
    case awareness
    case statistics
    case practice
    case profile
}
```

根视图：

```swift
struct RootView: View {

    @State private var selectedTab: AppTab = .awareness

    var body: some View {

        TabView(selection: $selectedTab) {

            HomeView()
                .tabItem {
                    Label("觉察", systemImage: "eye")
                }
                .tag(AppTab.awareness)

            StatisticsView()
                .tabItem {
                    Label("统计", systemImage: "chart.bar")
                }
                .tag(AppTab.statistics)

            PracticeCenterView()
                .tabItem {
                    Label("修行", systemImage: "leaf")
                }
                .tag(AppTab.practice)

            ProfileView()
                .tabItem {
                    Label("我的", systemImage: "person")
                }
                .tag(AppTab.profile)
        }
    }
}
```

每个 Tab 应拥有独立 NavigationStack，避免切换 Tab 时丢失导航状态。

## 8.2 首页 HomeView

### 页面结构

```text
HomeView
│
├── HeaderSection
│   ├── AppLogo
│   ├── CurrentDate
│   └── SettingsButton
│
├── TodayAwarenessCard
│   ├── TotalCount
│   ├── MeditationCount
│   ├── DailyCount
│   └── MeditationDuration
│
├── MainActions
│   ├── MeditationButton
│   └── DailyAwarenessButton
│
├── RecentAwarenessSection
│   └── AwarenessEventRow
│
└── TodayPracticeSection
```

ViewModel：

```swift
@MainActor
@Observable
final class HomeViewModel {

    var totalCount = 0
    var meditationCount = 0
    var dailyCount = 0

    var meditationDuration = 0

    var recentEvents: [AwarenessEvent] = []

    var isLoading = false
    var errorMessage: String?

    func loadToday() async {
        // 调用 StatisticsService
        // 加载最近觉察事件
    }

    func recordDaily() async {
        // 调用 AwarenessService
    }
}
```

首页不执行复杂计算。

所有数字由 StatisticsService 返回。

## 8.3 快速觉察 QuickAwarenessView

主要组件：

```text
QuickAwarenessView
│
├── AwarenessAnimation
├── AwarenessSuccessLabel
├── TodayCount
└── UndoButton
```

核心交互：

点击按钮后立即执行：

```swift
Task {
    await viewModel.recordAwareness()
}
```

成功后：

- 数字增加。
- 显示轻量提示。
- 触发触觉反馈。
- 提供撤销入口。

不要弹出强制分类表单。

## 8.4 静坐准备 MeditationPrepareView

组件：

```text
MeditationPrepareView
│
├── MeditationTitle
├── DurationSelector
├── SessionTypeSelector
├── KeepScreenOnToggle
├── EndReminderToggle
└── StartButton
```

状态：

```swift
enum MeditationPrepareState {
    case idle
    case starting
    case failed(String)
}
```

目标时长默认15分钟。

## 8.5 静坐进行 MeditationRunningView

页面结构：

```text
MeditationRunningView
│
├── SessionStatus
├── MeditationTimer
├── MeditationCircle
├── AwarenessCounter
├── AwarenessButton
└── MeditationControls
    ├── PauseButton
    └── FinishButton
```

ViewModel：

```swift
@MainActor
@Observable
final class MeditationViewModel {

    var sessionID: UUID?

    var elapsedSeconds = 0

    var awarenessCount = 0

    var isRunning = false

    var isPaused = false

    var targetDuration = 900

    func start() async {
        // MeditationService.startSession
    }

    func pause() async {
        // MeditationService.pauseSession
    }

    func resume() async {
        // MeditationService.resumeSession
    }

    func recordAwareness() async {
        // AwarenessService.recordMeditation
    }

    func finish() async {
        // MeditationService.finishSession
    }

    func refreshDuration() async {
        // 根据服务端式业务计算模型
        // 从本地数据库重新计算有效时长
    }
}
```

这里的“服务端式业务计算模型”指独立于 UI 的业务层，不表示需要网络服务器。

计时显示使用 TimelineView 或定时刷新机制均可，但最终时间必须来自 MeditationService。

## 8.6 静坐报告 MeditationReportView

组件：

```text
MeditationReportView
│
├── DurationSummary
├── AwarenessCount
├── AwarenessTimeline
├── SelfRatingSelector
├── NoteEditor
└── SaveButton
```

报告字段：

- 实际有效时长。
- 觉察次数。
- 觉察密度。
- 暂停次数。
- 主观安定程度。
- 备注。

觉察密度在有效时长为零时隐藏。

## 8.7 日常觉察 DailyAwarenessView

提供快速记录和可选详情编辑。

组件：

```text
DailyAwarenessView
│
├── QuickRecordButton
├── CategorySelector
├── ContextSelector
├── DelayLevelSelector
├── ReturnStatusSelector
└── NoteEditor
```

默认只记录时间和模式。

## 8.8 历史记录 HistoryView

组件：

```text
HistoryView
│
├── DatePicker
├── StatisticsHeader
├── FilterButton
├── FilterPanel
├── EventList
└── EventDetailSheet
```

筛选：

- 日期。
- 模式。
- 分类。
- 场景。
- 回归状态。

支持分页加载。

## 8.9 统计中心 StatisticsView

组件：

```text
StatisticsView
│
├── StatisticsPeriodSelector
├── TotalAwarenessCard
├── MeditationDurationCard
├── AwarenessModeComparison
├── CategoryDistributionChart
├── TimeDistributionChart
└── TrendNavigation
```

时间选择：

```swift
enum StatisticsPeriod {
    case day
    case week
    case month
    case year
}
```

所有图表数据通过 StatisticsService 获取。

## 8.10 趋势分析 AwarenessTrendView

使用 Swift Charts。

示例：

```swift
struct TrendPoint: Identifiable {

    let id: UUID

    let date: Date

    let meditationCount: Int

    let dailyCount: Int
}
```

折线图：

```swift
Chart(data) { point in

    LineMark(
        x: .value("日期", point.date),
        y: .value(
            "静坐觉察",
            point.meditationCount
        )
    )

    LineMark(
        x: .value("日期", point.date),
        y: .value(
            "日常觉察",
            point.dailyCount
        )
    )
}
```

图表必须支持：

- 空数据。
- 单数据点。
- 长时间范围。
- 动态字体。
- VoiceOver 描述。

## 8.11 修行中心 PracticeCenterView

组件：

```text
PracticeCenterView
│
├── DailyPracticeSummary
├── PracticePlanList
├── MeditationEntry
├── JournalEntry
└── DailyQuoteCard
```

修行计划支持创建、修改、暂停和结束。

## 8.12 修行计划 PracticePlanView

支持：

- 每日静坐。
- 每日觉察。
- 每日日记。
- 自定义计划。

执行情况通过 practice_completion 查询。

计划目标只提供参考，不强迫用户达到某个觉察次数。

## 8.13 日记 JournalEditorView

组件：

```text
JournalEditorView
│
├── JournalDate
├── DailySummary
├── PromptQuestions
├── RichTextEditor
├── SelfRating
└── SaveStatus
```

第一版使用 SwiftUI TextEditor 即可，不需要引入复杂富文本编辑器。

自动保存采用 500～800ms 防抖。

## 8.14 每日语录 QuoteView

组件：

```text
QuoteView
│
├── QuoteContent
├── QuoteAuthor
├── QuoteSource
├── QuoteExplanation
└── FavoriteButton
```

语录内容优先使用本地 JSON 初始化数据库。

## 8.15 个人中心 ProfileView

组件：

```text
ProfileView
│
├── UserProfileSection
├── PracticeGoalSection
├── ReminderSettingsEntry
├── ThemeSettingsEntry
├── PrivacySettingsEntry
├── DataManagementEntry
└── AboutSection
```

设置页面需要按照业务模块拆分，不应全部放进一个超大 View。

---

# 9. 页面状态管理与依赖注入

## 9.1 AppContainer

统一管理 Service 和 Repository 实例。

```swift
@MainActor
final class AppContainer {

    let database: DatabaseManager

    let awarenessService: AwarenessServiceProtocol

    let meditationService: MeditationServiceProtocol

    let statisticsService: StatisticsServiceProtocol

    let journalService: JournalServiceProtocol

    let backupService: BackupServiceProtocol

    init() throws {

        let database = try DatabaseManager(
            databaseURL: DatabaseManager.defaultURL
        )

        self.database = database

        // 初始化 GRDB Repositories

        // 初始化各 Service
    }
}
```

所有 ViewModel 从 AppContainer 获取依赖。

不允许每个页面自行创建 DatabaseManager。

## 9.2 状态规范

页面状态统一：

```swift
enum ViewState<T> {
    case idle
    case loading
    case loaded(T)
    case empty
    case error(String)
}
```

对于复杂页面，也可以使用多个独立状态变量。

要求：

- 加载状态清晰。
- 错误状态可恢复。
- 不允许静默吞掉数据库错误。
- 不允许使用大量全局变量管理页面状态。

## 9.3 数据变化观察

统计页面和首页应能及时响应数据变化。

可以使用 GRDB ValueObservation。

例如：

```swift
let observation = ValueObservation.tracking { db in

    try AwarenessEvent
        .filter(Column("deleted_at") == nil)
        .fetchCount(db)
}
```

观察结果通过 Repository 转换为领域数据，再传给 ViewModel。

GRDB 提供数据库观察机制，可以在数据发生变化后通知界面刷新。

参考：

https://github.com/groue/GRDB.swift

---

# 10. 设计系统落地规范

## 10.1 色彩体系

使用 Color Asset Catalog 管理颜色。

### Light Mode

| Token | 色值 | 用途 |
|---|---|---|
| background | #F7F6F1 | 页面背景 |
| surface | #FFFFFF | 卡片 |
| primary | #354B3D | 主色 |
| secondary | #DCE7DD | 次色 |
| textPrimary | #242A26 | 主文字 |
| textSecondary | #858D85 | 次文字 |
| accent | #C7AD78 | 强调 |
| divider | #E8E7E0 | 分割线 |

### Dark Mode

| Token | 色值 | 用途 |
|---|---|---|
| background | #171C19 | 页面背景 |
| surface | #222A24 | 卡片 |
| primary | #A6BDA9 | 主色 |
| secondary | #34463A | 次色 |
| textPrimary | #E8ECE8 | 主文字 |
| textSecondary | #A3ADA4 | 次文字 |
| accent | #D2BA88 | 强调 |
| divider | #343D36 | 分割线 |

所有颜色必须支持系统深浅模式。

## 10.2 字体规范

建议：

| 元素 | 字号 |
|---|---|
| 页面标题 | 24～28pt |
| 统计数字 | 36～48pt |
| 区块标题 | 17～20pt |
| 正文 | 15～17pt |
| 辅助文字 | 12～14pt |
| 按钮文字 | 15～17pt |

数字可以使用 `.monospacedDigit()`，避免计时变化时布局抖动。

## 10.3 间距规范

统一采用 4pt 基础间距：

```swift
enum JUESpacing {

    static let xs: CGFloat = 4

    static let sm: CGFloat = 8

    static let md: CGFloat = 12

    static let lg: CGFloat = 16

    static let xl: CGFloat = 24

    static let xxl: CGFloat = 32
}
```

## 10.4 组件规范

必须统一以下组件：

- PrimaryButton。
- SecondaryButton。
- AwarenessButton。
- StatisticsCard。
- SectionHeader。
- EmptyState。
- LoadingView。
- ErrorView。
- CategoryChip。
- DateSelector。
- RatingSelector。

避免不同页面重复实现相同样式。

## 10.5 动效规范

| 动效 | 建议时间 |
|---|---|
| 按钮反馈 | 150～200ms |
| 数字变化 | 200～300ms |
| 页面过渡 | 200～300ms |
| 卡片展开 | 200～250ms |

所有动效支持系统减少动态效果设置。

## 10.6 触觉反馈

使用 UIKit：

```swift
UIImpactFeedbackGenerator(
    style: .light
).impactOccurred()
```

觉察记录成功时使用轻量触觉反馈。

暂停和结束可以使用不同反馈。

用户必须可以关闭触觉反馈。

## 10.7 无障碍

要求：

- 支持 Dynamic Type。
- 支持 VoiceOver。
- 重要按钮设置 accessibilityLabel。
- 不只通过颜色表达状态。
- 点击区域建议至少达到 44×44pt。
- 图表提供文本摘要。
- 支持减少动态效果。

---

# 11. 本地通知与系统集成

## 11.1 UserNotifications

通知类型：

- 静坐提醒。
- 日常觉察提醒。
- 日记提醒。
- 自定义提醒。

通知内容建议：

```text
标题：此刻，觉察一下

内容：看看自己的心，现在在哪里？
```

通知不得暴露用户私人日记和历史念头内容。

用户拒绝通知权限后，其他功能不受影响。

## 11.2 WidgetKit

建议 P1 开发。

Widget：

- 小尺寸：今日觉察次数。
- 中尺寸：今日统计 + 快速入口。
- 锁屏：简洁的今日数据。

交互按钮通过 App Intents 执行。

如果 Widget 需要直接访问主应用数据库：

1. 将数据库文件放入 App Group Container。
2. App 与 Widget 使用相同数据库路径。
3. 使用 SQLite WAL 和 GRDB 多进程访问能力。
4. 通过数据库事务保证写入一致性。
5. 避免 App 与 Widget 同时修改同一条业务记录。

Widget 运行在独立进程中，不能假设主应用一直处于运行状态。

因此建议把 Widget 的快速记录实现为独立 App Intent，复用 AwarenessService 的业务规则。

Apple 官方资料：

https://developer.apple.com/documentation/widgetkit/

https://developer.apple.com/documentation/appintents/

## 11.3 App Intents

提供：

- 记录一次日常觉察。
- 开始静坐。
- 查看今日觉察次数。
- 打开静坐页面。

示例意图：

```swift
struct RecordAwarenessIntent: AppIntent {

    static var title: LocalizedStringResource =
        "记录一次觉察"

    func perform() async throws -> some IntentResult {

        // 调用共享业务服务

        return .result()
    }
}
```

App Intents 的执行环境和依赖初始化必须考虑 App Extension 或系统进程环境，不可直接依赖仅存在于主 App 内存中的对象。

## 11.4 Face ID

使用 LocalAuthentication。

建议：

- 用户主动开启。
- 进入 App 时验证。
- 可配置短暂后台切换后不重新验证。
- 不将 Face ID 认证结果保存为永久授权。

---

# 12. 数据备份与恢复

## 12.1 导出格式

建议采用版本化 JSON。

```json
{
  "app": "JUE",
  "schema_version": 1,
  "export_time": "2026-12-08T00:00:00Z",
  "profile": {},
  "awareness_events": [],
  "meditation_sessions": [],
  "meditation_pauses": [],
  "thought_categories": [],
  "awareness_contexts": [],
  "journals": [],
  "practice_plans": [],
  "practice_completions": [],
  "quotes": [],
  "quote_favorites": [],
  "reminder_settings": [],
  "app_settings": []
}
```

## 12.2 导入流程

```text
选择备份文件
      |
      v
读取文件
      |
      v
检查 JSON 格式
      |
      v
检查 schema_version
      |
      v
检查数据关联
      |
      v
显示导入预览
      |
      v
选择合并或覆盖
      |
      v
自动备份当前数据库
      |
      v
执行事务导入
      |
      v
校验导入结果
      |
      v
完成
```

## 12.3 备份安全

建议：

- 导出文件由用户主动选择保存位置。
- 支持系统文件保护。
- 导入前自动备份。
- 不自动上传备份文件。
- 后续可以增加加密备份功能。

数据库备份不能简单复制正在写入的 SQLite 主文件而忽略 WAL 文件。

应使用 SQLite 在线备份机制，或者在受控条件下完成一致性备份。

---

# 13. 开发阶段与实施计划

严格对齐 PRD 的 P0、P1、P2。

建议分为三个主要版本。

## 第一阶段：V1.0 核心产品

**P0**

目标：完成可长期使用的基础觉察工具。

### 任务一：工程初始化

- 创建 Xcode 项目。
- 配置 iOS 17。
- 配置 Swift 6。
- 引入 GRDB。
- 配置数据库迁移。
- 创建 AppContainer。
- 建立 DesignSystem。
- 创建底部导航。

验收：
- 工程可以正常编译。
- 数据库初始化成功。
- 迁移可以正常执行。
- 四个 Tab 正常切换。

### 任务二：觉察模块

- 首页。
- 一键觉察。
- 日常觉察。
- 念头分类。
- 历史记录。
- 事件编辑。
- 事件删除。
- 撤销操作。

验收：
- 一次点击生成一条事件。
- 多次点击生成多条事件。
- 事件保存后重新启动仍然存在。
- 分类修改后统计正确。
- 删除后统计正确。

### 任务三：静坐模块

- 静坐准备。
- 计时。
- 暂停。
- 恢复。
- 静坐觉察。
- 结束。
- 报告。
- 异常恢复。

验收：
- 计时正确。
- 暂停不计入有效时长。
- 后台返回后时间正确。
- 异常终止后能够恢复或确认结束。
- 跨午夜统计正确。

### 任务四：基础统计

- 今日统计。
- 每周统计。
- 静坐次数。
- 日常次数。
- 静坐时长。
- 分类统计。

验收：
- SQL 结果与测试数据一致。
- 修改事件后统计正确。
- 删除事件后统计正确。

### 任务五：数据管理

- JSON 导出。
- JSON 导入。
- 数据合并。
- 数据覆盖。
- 数据校验。

验收：
- 导出的数据可以重新导入。
- 导入失败不会破坏原有数据。
- 重复导入不会无故重复业务记录。

## 第二阶段：V1.1 完整修行系统

**P1**

目标：提高长期使用价值。

任务：

- 月度统计。
- 年度统计。
- 趋势分析。
- 场景分析。
- 回归率。
- 觉察密度。
- 修行计划。
- 计划执行记录。
- 修行日记。
- 每日语录。
- 通知提醒。
- 深色模式。
- Widget。
- App Intents。
- Face ID。

验收：

- 所有统计口径统一。
- 计划执行记录正确。
- 日记自动保存正常。
- 通知可配置和关闭。
- Widget 能正确显示数据。
- App Intents 能执行快速觉察。
- 隐私锁正常工作。

## 第三阶段：V1.2 智能扩展

**P2**

目标：提高产品能力和系统集成度。

任务：

- AI 修行报告。
- Apple Watch。
- 高级数据分析。
- 高级导出。
- 多设备同步。
- 音频练习。
- 更多修行内容。
- 自定义分析维度。

AI 功能原则：

- 默认不上传私人日记。
- 用户主动选择需要分析的内容。
- 不输出未经验证的修行境界判断。
- 不将觉察次数作为唯一评价依据。

---

# 14. 测试策略

## 14.1 单元测试

使用 Swift Testing 或 XCTest。

重点测试：

### AwarenessService

- 创建日常觉察。
- 创建静坐觉察。
- 分类更新。
- 回归状态更新。
- 删除。
- 撤销。
- 无效 session 拒绝记录。

### MeditationService

- 开始静坐。
- 暂停。
- 恢复。
- 多次暂停。
- 正常结束。
- 提前结束。
- 异常中断。
- 计时恢复。
- 有效时长计算。

### StatisticsService

- 日统计。
- 周统计。
- 月统计。
- 年统计。
- 分类分布。
- 场景分布。
- 觉察密度。
- 回归率。
- 跨午夜。

### BackupService

- 正常导出。
- 正常导入。
- 错误文件。
- 版本不兼容。
- 重复 UUID。
- 数据关联错误。
- 事务回滚。

## 14.2 关键算法测试案例

### 案例 A：普通静坐

开始：09:00

结束：09:30

预期：1800 秒。

### 案例 B：一次暂停

开始：09:00

暂停：09:10

恢复：09:15

结束：09:30

预期：1500 秒。

### 案例 C：多次暂停

开始：09:00

暂停一：09:10～09:13

暂停二：09:20～09:22

结束：09:30

预期：1500 秒。

### 案例 D：跨午夜

开始：23:50

结束：次日00:20

预期：1800 秒。

前一天统计：600 秒。

第二天统计：1200 秒。

### 案例 E：夏令时

使用 America/Los_Angeles 测试夏令时切换。

要求：

- UTC 时间不变。
- 本地日期计算正确。
- 不使用固定 86400 秒划分自然日。

### 案例 F：觉察密度

静坐30分钟。

觉察15次。

预期：30次/小时。

### 案例 G：回归率

已回归15次。

未回归5次。

未填写10次。

预期：75%。

### 案例 H：回归率空数据

没有任何填写回归状态的记录。

预期：null。

## 14.3 集成测试

使用临时 SQLite 数据库。

测试：

- Service + Repository。
- 多表事务。
- 数据库迁移。
- 外键约束。
- 软删除。
- 统计同步。
- 数据导入导出。
- 多次启动恢复。

每个测试使用独立数据库文件，测试完成后清理。

## 14.4 UI 自动化测试

使用 XCUITest。

覆盖：

1. 首次打开。
2. 完成首次引导。
3. 记录日常觉察。
4. 开始静坐。
5. 暂停静坐。
6. 恢复静坐。
7. 结束静坐。
8. 查看报告。
9. 修改分类。
10. 查看统计。
11. 编辑日记。
12. 数据导出。

## 14.5 生命周期测试

必须专门测试：

- App 进入后台。
- App 返回前台。
- App 被系统终止。
- 设备重启。
- 数据库迁移期间中断。
- 通知权限拒绝。
- 用户手动修改系统时间。
- 用户切换时区。
- iCloud 或网络不可用。

---

# 15. 性能与稳定性要求

## 15.1 性能指标

建议设定：

| 指标 | 目标 |
|---|---|
| 首页本地数据显示 | P95 ≤ 500ms |
| 一键觉察保存 | P95 ≤ 200ms |
| 普通历史查询 | P95 ≤ 300ms |
| 今日统计 | P95 ≤ 300ms |
| 数据库初始化 | P95 ≤ 1s |
| 普通页面交互 | 不出现明显掉帧 |

以上指标以常见近年 iPhone 设备、合理测试数据量和 Release 构建为基准，最终通过性能测试校准。

## 15.2 数据量测试

模拟：

- 1万条觉察记录。
- 10万条觉察记录。
- 1000条静坐场次。
- 1000篇日记。

要求：

- 首页加载不明显变慢。
- 历史记录分页正常。
- 统计查询使用索引。
- 不在主线程执行大批量查询。
- 数据库不会因批量操作出现长时间锁定。

## 15.3 数据库优化

- 为高频筛选字段建立索引。
- 使用参数化 SQL。
- 批量操作使用事务。
- 避免 N+1 查询。
- 避免无意义的全表扫描。
- 定期通过 EXPLAIN QUERY PLAN 检查重要 SQL。
- 统计缓存仅作为优化，不能代替原始数据。

---

# 16. 隐私与数据安全

## 16.1 本地优先

V1.0：

- 不要求账号。
- 不需要后端服务器。
- 不上传觉察数据。
- 不上传日记。
- 不使用用户麦克风。
- 不收集精确位置。
- 不接入广告追踪。

## 16.2 数据保护

建议数据库文件放入 Application Support。

文件保护等级根据产品使用场景选择，例如：

`NSFileProtectionCompleteUntilFirstUserAuthentication`

这样设备首次解锁后，系统可以在适当的后台状态下访问受保护文件。

如果产品要求设备锁定后立即禁止数据库访问，可以考虑更严格的保护级别，但需要评估后台 Widget 和备份场景。

## 16.3 Face ID

Face ID 是应用访问控制，不等同于数据库加密。

不能仅仅开启 Face ID 就声称数据已经加密。

如果后续需要数据库级加密，应评估 SQLCipher 或其他成熟加密方案，并妥善管理加密密钥。

## 16.4 日记隐私

- 不在通知中展示日记内容。
- 不向日志输出日记正文。
- 不在崩溃报告中输出私人备注。
- 导出时由用户主动操作。
- AI 分析必须明确授权。

## 16.5 日志规范

允许：

```text
Database initialized
Meditation session started
Awareness event saved
Statistics calculated
```

禁止：

```text
User journal content: ...
User private thought: ...
```

---

# 17. 异常处理规范

统一定义业务错误：

```swift
enum JUEError: Error {

    case databaseError

    case invalidSession

    case sessionAlreadyRunning

    case sessionNotRunning

    case invalidDuration

    case eventNotFound

    case invalidCategory

    case backupInvalid

    case backupVersionUnsupported

    case importConflict

    case permissionDenied

    case unknown
}
```

错误分为：

### 可恢复错误

- 数据库短暂锁定。
- 通知权限拒绝。
- 文件读取失败。
- 网络不可用。

### 业务错误

- 静坐场次不存在。
- 重复开始静坐。
- 无效分类。
- 重复结束静坐。

### 严重错误

- 数据库损坏。
- 数据迁移失败。
- 备份恢复失败。
- 数据关联异常。

严重错误需要：

1. 保存错误日志。
2. 避免继续写入不一致数据。
3. 提供恢复操作。
4. 尽可能保留原始数据库备份。

---

# 18. 发布与交付规范

## 18.1 Xcode 配置

建议：

```text
Product Name: JUE

Bundle Identifier:
com.yourcompany.jue

Deployment Target:
iOS 17.0

Language:
Swift

UI:
SwiftUI

Dependency Manager:
Swift Package Manager
```

Bundle Identifier 在正式发布前由开发者确定。

## 18.2 构建环境

- 使用正式 Xcode 稳定版本。
- 固定 GRDB 依赖版本。
- 使用 Package.resolved 锁定依赖。
- Debug 和 Release 分别配置。
- 开启 Swift 6 严格并发检查。
- 开启必要的静态分析。
- 配置自动化测试。

## 18.3 发布前检查

- [ ] App 图标。
- [ ] 启动页。
- [ ] 隐私政策。
- [ ] App Store 描述。
- [ ] 截图。
- [ ] 数据安全说明。
- [ ] 权限说明。
- [ ] 崩溃测试。
- [ ] 不同 iPhone 尺寸适配。
- [ ] TestFlight 测试。
- [ ] 正式签名。

---

# 19. 开发验收标准

开发团队交付时必须满足以下标准。

## 19.1 工程验收

- [ ] 工程目录符合设计。
- [ ] 所有核心 Service 已实现。
- [ ] Repository 不被 View 直接绕过。
- [ ] 数据库迁移正常。
- [ ] Swift 6 并发检查通过。
- [ ] Release 构建成功。

## 19.2 核心业务验收

- [ ] 日常觉察记录正常。
- [ ] 静坐觉察记录正常。
- [ ] 两种模式统计隔离。
- [ ] 静坐暂停恢复正常。
- [ ] 静坐异常恢复正常。
- [ ] 有效时长准确。
- [ ] 跨午夜计算正确。
- [ ] UTC 存储正确。
- [ ] 本地时区显示正确。
- [ ] 觉察密度正确。
- [ ] 回归率正确。

## 19.3 页面验收

- [ ] 首页。
- [ ] 快速觉察。
- [ ] 静坐准备。
- [ ] 静坐进行。
- [ ] 静坐报告。
- [ ] 日常觉察。
- [ ] 历史记录。
- [ ] 统计中心。
- [ ] 趋势分析。
- [ ] 修行计划。
- [ ] 修行日记。
- [ ] 每日语录。
- [ ] 个人中心。

## 19.4 数据验收

- [ ] 所有数据库表创建成功。
- [ ] 外键约束有效。
- [ ] 索引有效。
- [ ] 软删除有效。
- [ ] 数据导出正常。
- [ ] 数据导入正常。
- [ ] 失败回滚正常。
- [ ] 数据迁移正常。

## 19.5 隐私验收

- [ ] 无强制账号。
- [ ] 无强制网络。
- [ ] 本地数据正常保存。
- [ ] 日记不进入普通日志。
- [ ] 通知不泄露私人内容。
- [ ] Face ID 正常。
- [ ] 用户可以清除所有数据。

---

# 20. 开发实施注意事项

本章节是给实际编码人员的最终约束。

## 20.1 不允许出现的架构问题

1. 不允许 SwiftUI View 直接执行 SQL。
2. 不允许 ViewModel 保存数据库连接。
3. 不允许使用多个数据库管理器。
4. 不允许静坐计时依赖 Timer 累加。
5. 不允许统计页面各自实现统计口径。
6. 不允许将 UTC 日期直接当成本地日期。
7. 不允许通过觉察次数直接评价修行水平。
8. 不允许将日记内容写入普通日志。
9. 不允许无事务执行跨表写操作。
10. 不允许修改已经发布的数据库迁移。

## 20.2 必须统一的业务入口

所有觉察记录必须经过：

`AwarenessService`

所有静坐状态变化必须经过：

`MeditationService`

所有统计必须经过：

`StatisticsService`

所有日记写入必须经过：

`JournalService`

所有数据导入导出必须经过：

`BackupService`

任何 Widget、App Intent 或其他系统入口都不能绕过这些服务。

## 20.3 开发顺序

不要一开始就开发所有 UI。

推荐顺序：

```text
数据库
  |
  v
领域模型
  |
  v
Repository
  |
  v
Service
  |
  v
Service 单元测试
  |
  v
ViewModel
  |
  v
SwiftUI 页面
  |
  v
UI 自动化测试
  |
  v
TestFlight
```

尤其是静坐计时和统计模块，应该先完成业务逻辑和测试，再开发最终页面。

## 20.4 第一版不做的内容

为控制项目复杂度，明确不纳入 V1.0：

- AI 自动分析念头。
- AI 修行境界判断。
- 云端账号系统。
- 服务端数据库。
- 多设备同步。
- Apple Watch 独立应用。
- 音频录制。
- 麦克风分析。
- 社交分享。
- 排行榜。
- 修行等级系统。

这些功能不能影响 V1.0 的架构，但可以在后续版本通过模块化方式扩展。

---

# 附录 A：核心业务关系图

```mermaid
erDiagram
    USER_PROFILE {
        TEXT id PK
        TEXT nickname
        TEXT timezone_id
    }

    MEDITATION_SESSION {
        TEXT id PK
        INTEGER start_time
        INTEGER end_time
        INTEGER session_status
        INTEGER actual_duration
    }

    MEDITATION_PAUSE {
        TEXT id PK
        TEXT session_id FK
        INTEGER pause_time
        INTEGER resume_time
    }

    AWARENESS_EVENT {
        TEXT id PK
        TEXT session_id FK
        INTEGER mode
        INTEGER event_time
        TEXT category_id FK
        TEXT context_id FK
        INTEGER return_status
    }

    THOUGHT_CATEGORY {
        TEXT id PK
        TEXT name
    }

    AWARENESS_CONTEXT {
        TEXT id PK
        TEXT name
    }

    DAILY_JOURNAL {
        TEXT id PK
        TEXT journal_date
        TEXT content
    }

    PRACTICE_PLAN {
        TEXT id PK
        TEXT name
        INTEGER plan_type
    }

    PRACTICE_COMPLETION {
        TEXT id PK
        TEXT plan_id FK
        TEXT completion_date
    }

    MEDITATION_SESSION ||--o{ MEDITATION_PAUSE : contains
    MEDITATION_SESSION ||--o{ AWARENESS_EVENT : generates
    THOUGHT_CATEGORY ||--o{ AWARENESS_EVENT : classifies
    AWARENESS_CONTEXT ||--o{ AWARENESS_EVENT : occurs_in
    PRACTICE_PLAN ||--o{ PRACTICE_COMPLETION : tracks
```

# 附录 B：核心数据流

```mermaid
flowchart TD
    A[用户操作] --> B[SwiftUI View]
    B --> C[ViewModel]
    C --> D[Service]
    D --> E[Repository]
    E --> F[GRDB]
    F --> G[SQLite]
    G --> H[数据观察]
    H --> I[ViewModel 更新]
    I --> J[SwiftUI 刷新]

    D --> K[业务校验]
    K --> E
```

# 附录 C：产品核心理念与技术实现的关系

| 产品理念 | 技术实现 |
|---|---|
| 念起即觉 | 一键创建觉察事件 |
| 不怕念起 | 不限制记录次数 |
| 觉之即无 | 可选记录回归状态 |
| 静坐收心 | MeditationSession |
| 日常觉察 | Daily Awareness |
| 认识念头 | 分类与趋势统计 |
| 长期观察 | 历史数据与年度统计 |
| 不执着数字 | 不设置修行排行榜 |
| 修行复盘 | DailyJournal |
| 数据自主 | 本地存储和备份 |

---

# 文档结束

**觉 JUE 的技术实现最终应遵循：**

记录必须简单，数据必须准确，系统必须稳定，隐私必须优先。

技术上不追求复杂，而是保证每一次觉察都能被可靠记录，每一场静坐都能被准确计算，每一段长期积累都能够完整保留。

这才是这款应用最重要的工程价值。

---

## 技术负责人补充：正式开工前的三个重要说明

这份文档已经覆盖核心工程实现，但我建议开发时特别注意以下三个问题。

**1. 静坐计时是整个项目最容易出 Bug 的模块。**

不能用 Timer 每秒累加作为最终时长。必须采用时间点、暂停区间和恢复机制。特别是 App 被系统终止、设备重启、跨午夜等情况，必须提前测试。

**2. 统计模块必须以原始事件为准。**

不要让首页、统计页、历史页各自实现计数逻辑。全部通过 `StatisticsService` 统一计算，否则未来修改历史记录后，很容易出现数字不一致。

**3. 我建议第一版不急着做 Widget。**

先保证主 App 的觉察记录、静坐、历史和统计完全可靠，再通过 App Intents 将快速记录扩展到锁屏和桌面。Widget 可以作为 P1 功能。

官方技术参考：

- [Apple SwiftUI 文档](https://developer.apple.com/documentation/swiftui)
- [Apple WidgetKit 文档](https://developer.apple.com/documentation/widgetkit)
- [Apple App Intents 文档](https://developer.apple.com/documentation/appintents)
- [GRDB.swift 官方项目](https://github.com/groue/GRDB.swift)
- [GRDB 数据库迁移文档](https://github.com/groue/GRDB.swift/blob/master/Documentation/Migrations.md)

**我的建议是：下一步不要继续扩充 PRD，而是进入工程实施阶段。** 先创建完整的 Xcode 工程、数据库迁移、Repository 和五个核心 Service，并为静坐计时和统计算法建立自动化测试，再开始逐页开发 UI。
