//
//  ReminderRepositoryProtocol.swift
//  jue
//
//  提醒设置数据访问契约(V1.1 开发文档 §5.1.4)
//  提醒配置保存在本地数据库;通知系统中的待处理通知不需要直接导出
//

import Foundation

protocol ReminderRepositoryProtocol: Sendable {

    /// 创建提醒设置
    func insert(_ setting: ReminderSetting) async throws

    /// 更新提醒设置
    func update(_ setting: ReminderSetting) async throws

    /// 按 ID 查询
    func fetch(id: UUID) async throws -> ReminderSetting?

    /// 查询所有提醒设置(按创建时间降序)
    func fetchAll() async throws -> [ReminderSetting]

    /// 查询启用的提醒设置
    func fetchEnabled() async throws -> [ReminderSetting]

    /// 软删除提醒设置
    func softDelete(id: UUID, at date: Date) async throws
}
