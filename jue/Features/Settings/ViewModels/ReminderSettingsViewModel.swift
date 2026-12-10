//
//  ReminderSettingsViewModel.swift
//  jue
//
//  提醒设置 ViewModel(V1.1 开发文档 §5.1.2)
//  支持四种提醒类型:静坐/日常觉察/日记/自定义;权限按需申请
//

import Foundation
import Observation

@MainActor
@Observable
final class ReminderSettingsViewModel {

    private(set) var reminders: [ReminderSetting] = []
    var isLoading = false
    var errorMessage: String?
    var notificationPermissionGranted: Bool?

    private let reminderService: any ReminderServiceProtocol
    private let notificationClient: any LocalNotificationClient

    init(
        reminderService: any ReminderServiceProtocol,
        notificationClient: any LocalNotificationClient = UNLocalNotificationClient()
    ) {
        self.reminderService = reminderService
        self.notificationClient = notificationClient
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }

        do {
            reminders = try await reminderService.fetchReminders()

            // 检查通知权限状态
            let status = await notificationClient.authorizationStatus()
            notificationPermissionGranted = (status == .authorized)

            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    /// 请求通知权限(用户主动开启提醒时调用)
    func requestNotificationPermission() async -> Bool {
        do {
            let granted = try await notificationClient.requestAuthorization()
            notificationPermissionGranted = granted
            return granted
        } catch {
            errorMessage = error.jueDisplayMessage
            return false
        }
    }

    func createReminder(
        type: ReminderType,
        title: String,
        hour: Int,
        minute: Int,
        weekdays: [Int]?
    ) async -> Bool {
        isLoading = true
        defer { isLoading = false }

        do {
            _ = try await reminderService.createReminder(
                reminderType: type,
                title: title,
                hour: hour,
                minute: minute,
                weekdays: weekdays
            )
            await load()  // 重新加载列表
            return true
        } catch {
            errorMessage = error.jueDisplayMessage
            return false
        }
    }

    func toggleReminder(id: UUID, enabled: Bool) async {
        do {
            try await reminderService.setEnabled(id: id, enabled: enabled)
            await load()
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }

    func deleteReminder(id: UUID) async {
        do {
            try await reminderService.deleteReminder(id: id)
            await load()
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }
}
