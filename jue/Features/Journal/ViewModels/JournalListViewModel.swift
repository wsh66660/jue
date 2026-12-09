//
//  JournalListViewModel.swift
//  jue
//
//  修行日记列表 ViewModel
//  按日期降序加载最近 30 天日记
//

import Foundation
import Observation

@MainActor
@Observable
final class JournalListViewModel {

    private(set) var entries: [DailyJournal] = []
    var isLoading = false
    var errorMessage: String?

    private let journalService: any JournalServiceProtocol
    private let calendarProvider: CalendarProvider
    private let dateProvider: any DateProvider

    init(
        journalService: any JournalServiceProtocol,
        calendarProvider: CalendarProvider = CalendarProvider(),
        dateProvider: any DateProvider = SystemDateProvider()
    ) {
        self.journalService = journalService
        self.calendarProvider = calendarProvider
        self.dateProvider = dateProvider
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }

        do {
            let now = dateProvider.now
            let timezoneID = TimeZone.current.identifier
            let endDate = calendarProvider.localDateString(now, timezoneID: timezoneID)
            let monthAgo = now.addingTimeInterval(-30 * 24 * 3600)
            let startDate = calendarProvider.localDateString(
                calendarProvider.dayInterval(of: monthAgo, timezoneID: timezoneID)?.start ?? monthAgo,
                timezoneID: timezoneID
            )

            entries = try await journalService.fetchList(
                from: startDate,
                to: endDate,
                limit: 100,
                cursor: nil
            )
            errorMessage = nil
        } catch {
            errorMessage = error.jueDisplayMessage
        }
    }
}
