//
//  ReminderService.swift
//  jue
//
//  提醒服务(V1.1 开发文档 §5.1.4)
//  所有提醒写入必须经过本服务;通知系统中的待处理通知不需要直接导出,恢复配置后重新调度
//  通知文案不包含私人日记/念头描述/用户情绪描述
//

import Foundation

protocol ReminderServiceProtocol: Sendable {

    /// 创建提醒
    func createReminder(
        reminderType: ReminderType,
        title: String,
        hour: Int,
        minute: Int,
        weekdays: [Int]?
    ) async throws -> ReminderSetting

    /// 更新提醒(取消旧通知并创建新通知)
    func updateReminder(
        id: UUID,
        title: String?,
        hour: Int?,
        minute: Int?,
        weekdays: [Int]?
    ) async throws

    /// 删除提醒(取消系统待处理通知)
    func deleteReminder(id: UUID) async throws

    /// 启用/禁用提醒
    func setEnabled(id: UUID, enabled: Bool) async throws

    /// 查询所有提醒设置
    func fetchReminders() async throws -> [ReminderSetting]

    /// 重新调度所有启用的提醒(时区变化后调用)
    func rescheduleAll() async throws
}

final class ReminderService: ReminderServiceProtocol {

    private let reminderRepository: any ReminderRepositoryProtocol
    private let notificationClient: any LocalNotificationClient
    private let dateProvider: any DateProvider

    init(
        reminderRepository: any ReminderRepositoryProtocol,
        notificationClient: any LocalNotificationClient = UNLocalNotificationClient(),
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.reminderRepository = reminderRepository
        self.notificationClient = notificationClient
        self.dateProvider = dateProvider
    }

    func createReminder(
        reminderType: ReminderType,
        title: String,
        hour: Int,
        minute: Int,
        weekdays: [Int]?
    ) async throws -> ReminderSetting {
        guard hour >= 0 && hour <= 23 else { throw JUEError.invalidReminderTime }
        guard minute >= 0 && minute <= 59 else { throw JUEError.invalidReminderTime }

        let now = dateProvider.now
        let setting = ReminderSetting(
            reminderType: reminderType,
            title: title,
            hour: hour,
            minute: minute,
            weekdays: weekdays,
            isEnabled: true,
            timezoneMode: .deviceLocal,
            createdAt: now,
            updatedAt: now
        )

        try await reminderRepository.insert(setting)

        // 调度系统通知
        try await scheduleNotification(for: setting)

        return setting
    }

    func updateReminder(
        id: UUID,
        title: String?,
        hour: Int?,
        minute: Int?,
        weekdays: [Int]?
    ) async throws {
        guard var setting = try await reminderRepository.fetch(id: id) else {
            throw JUEError.reminderNotFound
        }

        if let hour { 
            guard hour >= 0 && hour <= 23 else { throw JUEError.invalidReminderTime }
            setting.hour = hour 
        }
        if let minute { 
            guard minute >= 0 && minute <= 59 else { throw JUEError.invalidReminderTime }
            setting.minute = minute 
        }
        if let title { setting.title = title }
        setting.weekdays = weekdays ?? setting.weekdays
        setting.updatedAt = dateProvider.now

        try await reminderRepository.update(setting)

        // 取消旧通知并创建新通知
        await notificationClient.cancel(identifier: setting.notificationIdentifier)
        if setting.isEnabled {
            try await scheduleNotification(for: setting)
        }
    }

    func deleteReminder(id: UUID) async throws {
        guard let setting = try await reminderRepository.fetch(id: id) else {
            throw JUEError.reminderNotFound
        }

        // 取消系统待处理通知
        await notificationClient.cancel(identifier: setting.notificationIdentifier)

        // 删除数据库记录
        try await reminderRepository.softDelete(id: id, at: dateProvider.now)
    }

    func setEnabled(id: UUID, enabled: Bool) async throws {
        guard var setting = try await reminderRepository.fetch(id: id) else {
            throw JUEError.reminderNotFound
        }

        setting.isEnabled = enabled
        setting.updatedAt = dateProvider.now
        try await reminderRepository.update(setting)

        if enabled {
            try await scheduleNotification(for: setting)
        } else {
            await notificationClient.cancel(identifier: setting.notificationIdentifier)
        }
    }

    func fetchReminders() async throws -> [ReminderSetting] {
        try await reminderRepository.fetchAll()
    }

    func rescheduleAll() async throws {
        // 取消所有系统通知
        await notificationClient.cancelAll()

        // 重新调度所有启用的提醒
        let enabledReminders = try await reminderRepository.fetchEnabled()
        for setting in enabledReminders {
            try await scheduleNotification(for: setting)
        }
    }

    // MARK: - 私有:调度系统通知

    private func scheduleNotification(for setting: ReminderSetting) async throws {
        // 通知文案使用通用表达(不包含私人内容)
        let body = reminderBody(for: setting.reminderType)

        let request = LocalReminderRequest(
            identifier: setting.notificationIdentifier,
            title: setting.title,
            body: body,
            hour: setting.hour,
            minute: setting.minute,
            weekdays: setting.weekdays
        )

        try await notificationClient.schedule(request: request)
    }

    private func reminderBody(for type: ReminderType) -> String {
        switch type {
        case .meditation:
            return "给自己一段安静的时间,观察呼吸与念头。"
        case .dailyAwareness:
            return "此刻,觉察一下。看看自己的心,现在在哪里?"
        case .journal:
            return "回顾今天的觉察与感悟,记录内心的变化。"
        case .custom:
            return ""  // 自定义提醒使用用户设置的标题,无默认正文
        }
    }
}
