//
//  ReminderSettingsView.swift
//  jue
//
//  提醒设置页(V1.1 开发文档 §5.1.2)
//  总开关 + 四种提醒类型(静坐/日常觉察/日记/自定义)+ 时间设置 + 星期重复
//  权限按需申请(用户主动开启提醒时才请求)
//

import SwiftUI

struct ReminderSettingsView: View {

    let container: AppContainer

    @State private var viewModel: ReminderSettingsViewModel
    @State private var showCreateSheet = false
    @State private var createType: ReminderType = .meditation

    init(container: AppContainer) {
        self.container = container
        _viewModel = State(initialValue: ReminderSettingsViewModel(
            reminderService: container.reminderService
        ))
    }

    var body: some View {
        List {
            Section("提醒类型") {
                ForEach(ReminderType.allCases, id: \.self) { type in
                    reminderTypeRow(type: type)
                }
            }

            Section("已设置的提醒") {
                if viewModel.reminders.isEmpty {
                    Text("暂无提醒")
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.textSecondary)
                } else {
                    ForEach(viewModel.reminders) { reminder in
                        ReminderRow(reminder: reminder) {
                            Task { await viewModel.toggleReminder(id: reminder.id, enabled: !reminder.isEnabled) }
                        } onDelete: {
                            Task { await viewModel.deleteReminder(id: reminder.id) }
                        }
                    }
                    .onDelete { indexSet in
                        for index in indexSet {
                            Task { await viewModel.deleteReminder(id: viewModel.reminders[index].id) }
                        }
                    }
                }
            }

            if let errorMessage = viewModel.errorMessage {
                Section {
                    Text(errorMessage)
                        .font(JUETypography.caption)
                        .foregroundStyle(JUEColors.destructive)
                }
            }

            Section {
                Text("提醒不会包含日记正文、念头备注等私人内容。拒绝通知权限不影响其他功能。")
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
            }
        }
        .navigationTitle("提醒设置")
        .task {
            await viewModel.load()
        }
        .sheet(isPresented: $showCreateSheet) {
            NavigationStack {
                ReminderCreateView(
                    viewModel: viewModel,
                    reminderType: createType
                )
            }
        }
    }

    private func reminderTypeRow(type: ReminderType) -> some View {
        Button {
            // 检查权限
            Task {
                if viewModel.notificationPermissionGranted != true {
                    _ = await viewModel.requestNotificationPermission()
                }
                createType = type
                showCreateSheet = true
            }
        } label: {
            HStack {
                Image(systemName: iconName(for: type))
                    .foregroundStyle(JUEColors.primary)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                Text(type.displayName)
                    .font(JUETypography.body)
                    .foregroundStyle(JUEColors.textPrimary)
                Spacer()
                Image(systemName: "plus.circle")
                    .foregroundStyle(JUEColors.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("创建\(type.displayName)")
    }

    private func iconName(for type: ReminderType) -> String {
        switch type {
        case .meditation: return "figure.mind.and.body"
        case .dailyAwareness: return "eye"
        case .journal: return "book.closed"
        case .custom: return "bell"
        }
    }
}

struct ReminderRow: View {
    let reminder: ReminderSetting
    let onToggle: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(reminder.title)
                    .font(JUETypography.body)
                    .foregroundStyle(JUEColors.textPrimary)
                Text(timeText)
                    .font(JUETypography.caption)
                    .foregroundStyle(JUEColors.textSecondary)
            }
            Spacer()
            Toggle("", isOn: Binding(
                get: { reminder.isEnabled },
                set: { _ in onToggle() }
            ))
            .labelsHidden()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(reminder.title),\(timeText)")
    }

    private var timeText: String {
        let hourStr = String(format: "%02d", reminder.hour)
        let minuteStr = String(format: "%02d", reminder.minute)
        var text = "\(hourStr):\(minuteStr)"
        if let weekdays = reminder.weekdays, !weekdays.isEmpty {
            let weekdayNames = weekdays.map { weekdayName($0) }.joined(separator: "、")
            text += "(\(weekdayNames))"
        } else {
            text += "(每天)"
        }
        return text
    }

    private func weekdayName(_ weekday: Int) -> String {
        let names = ["", "周一", "周二", "周三", "周四", "周五", "周六", "周日"]
        guard weekday >= 1 && weekday <= 7 else { return "?" }
        return names[weekday]
    }
}

struct ReminderCreateView: View {
    @Bindable var viewModel: ReminderSettingsViewModel  // @Observable 用 @Bindable
    let reminderType: ReminderType

    @Environment(\.dismiss) private var dismiss
    @State private var title: String = ""
    @State private var hour: Int = 20
    @State private var minute: Int = 0
    @State private var selectedWeekdays: [Int] = []
    @State private var repeatType: RepeatType = .daily

    var body: some View {
        Form {
            Section("提醒名称") {
                TextField("例如:静坐提醒", text: $title)
                    .accessibilityLabel("提醒名称输入框")
            }

            Section("时间") {
                Stepper("小时:\(hour)", value: $hour, in: 0...23)
                Stepper("分钟:\(minute)", value: $minute, in: 0...59)
            }

            Section("重复") {
                Picker("重复类型", selection: $repeatType) {
                    Text("每天").tag(RepeatType.daily)
                    Text("指定星期").tag(RepeatType.selectedWeekdays)
                }
                .accessibilityLabel("重复类型选择器")

                if repeatType == .selectedWeekdays {
                    WeekdaySelector(selectedWeekdays: $selectedWeekdays)
                }
            }
        }
        .navigationTitle("创建\(reminderType.displayName)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("保存") {
                    Task {
                        let weekdays = repeatType == .selectedWeekdays ? selectedWeekdays : nil
                        let success = await viewModel.createReminder(
                            type: reminderType,
                            title: title.isEmpty ? reminderType.displayName : title,
                            hour: hour,
                            minute: minute,
                            weekdays: weekdays
                        )
                        if success {
                            dismiss()
                        }
                    }
                }
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}
