//
//  MeditationFlowViewModel.swift
//  jue
//
//  静坐流程 ViewModel(详细开发文档 §8.4~§8.6、§7.2~§7.3;PRD §3.3)。
//
//  计时规则(开发文档 §7.2 约束一、§0.3):
//  - UI 计时器只负责界面刷新;实际时长由 MeditationService 根据
//    开始时间 + 暂停区间 + 系统时钟计算,不依赖 Timer 累加。
//  - 进程内显示用 ContinuousClock,避免手动修改系统时间导致计时跳变。
//  - 回到前台/暂停恢复时,用数据库绝对时间重新同步显示基线。
//  - 启动发现未结束场次时进入恢复阶段,由用户确认处理方式,
//    不得未经确认把数小时甚至数天的时间计入静坐(开发文档 §7.2)。
//

import Foundation
import Observation

/// 流程阶段(开发文档 §7.3:准备 → 进行 →(暂停/恢复)→ 报告;
/// recovery 阶段处理异常中断,§7.2 恢复流程)
enum MeditationFlowPhase: Sendable {
    case prepare    // 静坐准备(PRD §3.3 A)
    case recovery   // 未结束场次恢复确认(开发文档 §7.2)
    case running    // 静坐进行中(PRD §3.3 B/C)
    case report     // 静坐报告(PRD §3.3 D、开发文档 §8.6)
}

@MainActor
@Observable
final class MeditationFlowViewModel {

    // MARK: - 流程状态

    private(set) var phase: MeditationFlowPhase = .prepare
    private(set) var activeSession: MeditationSession?

    // MARK: - 准备状态(PRD §3.3 A)

    /// 目标时长(秒),默认 15 分钟
    var targetDuration = 900
    /// 预设时长:5/10/15/20/30/45/60 分钟(PRD §3.3 A),支持自定义
    static let presetDurations: [Int] = [300, 600, 900, 1200, 1800, 2700, 3600]
    var sessionType: MeditationSessionType = .free

    // MARK: - 进行状态(仅显示用,开发文档 §7.2)

    private(set) var isPaused = false
    private(set) var awarenessCount = 0
    /// 本次场次暂停次数(报告字段,进入报告阶段前加载,开发文档 §8.6)
    private(set) var pauseCount = 0

    // MARK: - 报告

    private(set) var lastReport: MeditationReport?

    // MARK: - 状态

    var isLoading = false
    var errorMessage: String?

    // MARK: - 依赖

    private let meditationService: any MeditationServiceProtocol
    private let awarenessService: any AwarenessServiceProtocol
    private let dateProvider: any DateProvider

    // MARK: - 计时内部状态(开发文档 §7.2 推荐方案)
    // 基线 = (ContinuousClock 时刻, 该时刻的有效秒数);
    // 显示时长 = 基线 + 连续时钟增量;暂停冻结基线;
    // 前台返回/暂停恢复时用数据库绝对时间重新同步基线。

    private var clockBaseline: ContinuousClock.Instant?
    private var baselineDurationSeconds = 0

    init(
        meditationService: any MeditationServiceProtocol,
        awarenessService: any AwarenessServiceProtocol,
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.meditationService = meditationService
        self.awarenessService = awarenessService
        self.dateProvider = dateProvider
    }

    /// 显示用已静坐秒数(实时计算;UI 用 TimelineView 每秒重读刷新)
    var displayElapsedSeconds: Int {
        guard !isPaused, let baseline = clockBaseline else { return baselineDurationSeconds }
        let duration = ContinuousClock.now - baseline
        let components = duration.components
        // 拆分子表达式,避免 @Observable 宏与长表达式组合触发类型检查超时
        // components 为 (seconds, attoseconds):seconds 即总秒数,attoseconds 为不足 1 秒余数(显示用,截断)
        let increment = Int(components.seconds)
        return baselineDurationSeconds + increment
    }

    /// 距离目标的剩余秒数(负值 = 已达成目标)
    var remainingSeconds: Int {
        (activeSession?.targetDuration ?? targetDuration) - displayElapsedSeconds
    }

    // MARK: - 流程入口

    /// 进入流程时检查未结束场次(开发文档 §7.2:启动时查询)
    func checkActiveSession() async {
        isLoading = true
        defer { isLoading = false }
        do {
            guard let session = try await meditationService.fetchActiveSession() else {
                phase = .prepare
                return
            }
            activeSession = session
            isPaused = session.status == .paused
            baselineDurationSeconds = try await meditationService.calculateDuration(sessionID: session.id, asOf: dateProvider.now)
            clockBaseline = isPaused ? nil : ContinuousClock.now
            awarenessCount = try await meditationService.awarenessCount(sessionID: session.id)
            phase = .recovery
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
            phase = .prepare
        }
    }

    // MARK: - 准备 → 进行

    func startNewSession() async {
        guard targetDuration > 0 else {
            errorMessage = "目标时长需大于 0"
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            let id = try await meditationService.startSession(targetDuration: targetDuration, type: sessionType)
            guard let session = try await meditationService.fetchSession(id: id) else {
                throw JUEError.sessionNotFound
            }
            activeSession = session
            isPaused = false
            awarenessCount = 0
            pauseCount = 0
            baselineDurationSeconds = 0
            clockBaseline = ContinuousClock.now
            phase = .running
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    // MARK: - 暂停 / 恢复(PRD §3.3 C:暂停期间不累计时长)

    func pause() async {
        guard let session = activeSession, !isPaused, session.status == .running else { return }
        do {
            // 冻结显示基线
            baselineDurationSeconds = displayElapsedSeconds
            clockBaseline = nil
            try await meditationService.pauseSession(sessionID: session.id)
            isPaused = true
            activeSession?.status = .paused
            HapticFeedback.meditationPaused()
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    func resume() async {
        guard let session = activeSession, isPaused else { return }
        do {
            try await meditationService.resumeSession(sessionID: session.id)
            isPaused = false
            // 用数据库绝对时间重新同步基线,防止显示漂移
            baselineDurationSeconds = try await meditationService.calculateDuration(sessionID: session.id, asOf: dateProvider.now)
            clockBaseline = ContinuousClock.now
            activeSession?.status = .running
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    // MARK: - 静坐觉察(PRD §3.3 C:不强制显示分类)

    func recordAwareness() async {
        // 暂停期间不记录(UI 同时禁用按钮);每次点击都允许记录,不合并
        guard let session = activeSession, !isPaused else { return }
        do {
            _ = try await awarenessService.recordMeditation(sessionID: session.id, at: dateProvider.now)
            awarenessCount += 1
            HapticFeedback.awarenessRecorded()
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
            // 可能场次已被结束/中断:同步最新状态
            await syncFromDatabase()
        }
    }

    // MARK: - 结束 → 报告(开发文档 §8.6)

    /// 结束并进入报告阶段:先暂停冻结时长(报告页停留时间不计入静坐),
    /// 收集自评/备注后由 saveReport 完成结束(finishSession 内部闭合暂停区间)。
    func enterReportPhase() async {
        guard let session = activeSession, !isPaused else { return }
        do {
            baselineDurationSeconds = displayElapsedSeconds
            clockBaseline = nil
            try await meditationService.pauseSession(sessionID: session.id)
            isPaused = true
            activeSession?.status = .paused
            phase = .report
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    /// 保存并结束(生成报告)。finishSession 会先闭合暂停区间再计算有效时长
    @discardableResult
    func saveReport(rating: Int?, note: String?) async -> Bool {
        guard let session = activeSession else { return false }
        do {
            let report = try await meditationService.finishSession(sessionID: session.id, rating: rating, note: note)
            lastReport = report
            HapticFeedback.meditationFinished()
            errorMessage = nil
            return true
        } catch {
            errorMessage = error.jueDisplayMessage
            return false
        }
    }

    // MARK: - 恢复(开发文档 §7.2)

    /// 处理未结束场次的恢复决策。
    /// - Returns: true 表示应退出流程(discard 放弃后回到首页)
    func recover(decision: RecoveryDecision) async -> Bool {
        guard let session = activeSession else { return false }
        do {
            switch decision {
            case .resume:
                // 继续:仅更新检查点;重新同步基线并进入进行阶段
                try await meditationService.recoverSession(sessionID: session.id, decision: .resume)
                guard let fresh = try await meditationService.fetchSession(id: session.id) else {
                    throw JUEError.sessionNotFound
                }
                activeSession = fresh
                isPaused = fresh.status == .paused
                baselineDurationSeconds = try await meditationService.calculateDuration(sessionID: session.id, asOf: dateProvider.now)
                clockBaseline = isPaused ? nil : ContinuousClock.now
                awarenessCount = try await meditationService.awarenessCount(sessionID: session.id)
                phase = .running
            case .finish:
                // 结束保存:进入报告阶段(finish 时闭合暂停并计算时长);
                // 若当前仍在运行,先暂停冻结,避免报告停留时间被计入
                if !isPaused {
                    baselineDurationSeconds = displayElapsedSeconds
                    clockBaseline = nil
                    try await meditationService.pauseSession(sessionID: session.id)
                    isPaused = true
                    activeSession?.status = .paused
                }
                phase = .report
            case .discard:
                // 放弃:软删除场次及其关联觉察事件(UI 层负责二次确认)
                try await meditationService.recoverSession(sessionID: session.id, decision: .discard)
                activeSession = nil
                phase = .prepare
                return true
            }
            errorMessage = nil
            return false
        } catch {
            errorMessage = error.jueDisplayMessage
            return false
        }
    }

    // MARK: - 前台返回同步(开发文档 §7.2:根据绝对时间重算显示时长)

    func syncFromDatabase() async {
        guard let session = activeSession, session.status.isActive else { return }
        do {
            guard let fresh = try await meditationService.fetchSession(id: session.id) else { return }
            activeSession = fresh
            isPaused = fresh.status == .paused
            baselineDurationSeconds = try await meditationService.calculateDuration(sessionID: session.id, asOf: dateProvider.now)
            clockBaseline = isPaused ? nil : ContinuousClock.now
            awarenessCount = try await meditationService.awarenessCount(sessionID: session.id)
        } catch {
            // 同步失败不打断 UI;下次同步/操作时再试
        }
    }

    /// 进入报告阶段前加载报告补充信息(暂停次数,开发文档 §8.6)
    func loadReportExtras() async {
        guard let session = activeSession else { return }
        do {
            pauseCount = try await meditationService.pauseCount(sessionID: session.id)
        } catch {
            // 报告补充信息加载失败不阻塞主流程
        }
    }

    // MARK: - 报告展示(报告阶段基于已暂停的冻结值,数值稳定)

    /// 报告预览:冻结时刻的有效时长
    var reportDurationSeconds: Int { displayElapsedSeconds }

    /// 报告觉察密度;有效时长为零时为 nil(开发文档 §8.6、§7.5)
    var reportDensity: Double? {
        MeditationReport.density(awarenessCount: awarenessCount, durationSeconds: reportDurationSeconds)
    }
}
