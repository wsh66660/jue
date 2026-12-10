//
//  JUEError.swift
//  jue
//
//  统一业务错误定义(详细开发文档 §17)
//

import Foundation

enum JUEError: Error, Sendable {
    case databaseError(underlying: String?)
    case invalidSession
    case sessionNotFound
    case sessionAlreadyRunning
    case sessionNotRunning
    case invalidDuration
    case eventNotFound
    case journalNotFound
    case journalAlreadyExists
    case invalidCategory
    case planNotFound
    case reminderNotFound
    case invalidReminderTime
    case backupInvalid
    case backupVersionUnsupported(version: Int)
    case importConflict(detail: String?)
    case permissionDenied
    case unknown(underlying: String?)
}

extension JUEError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .databaseError:
            return "数据库操作失败,请稍后重试。"
        case .invalidSession:
            return "静坐场次状态无效。"
        case .sessionNotFound:
            return "找不到对应的静坐场次。"
        case .sessionAlreadyRunning:
            return "已有一场静坐正在进行中。"
        case .sessionNotRunning:
            return "该静坐场次已结束。"
        case .invalidDuration:
            return "静坐时长无效。"
        case .eventNotFound:
            return "找不到对应的觉察记录。"
        case .journalNotFound:
            return "找不到对应的日记。"
        case .journalAlreadyExists:
            return "当天已有一篇日记,请直接编辑。"
        case .planNotFound:
            return "找不到对应的修行计划。"
        case .reminderNotFound:
            return "找不到对应的提醒设置。"
        case .invalidReminderTime:
            return "提醒时间无效(小时 0-23,分钟 0-59)。"
        case .invalidCategory:
            return "念头分类无效或已被禁用。"
        case .backupInvalid:
            return "备份文件无效或已损坏。"
        case .backupVersionUnsupported(let version):
            return "备份文件版本不受支持(v\(version))。"
        case .importConflict:
            return "导入数据与现有记录冲突。"
        case .permissionDenied:
            return "权限被拒绝。"
        case .unknown:
            return "发生未知错误。"
        }
    }
}
