import Foundation
import Supabase

extension SupabaseDataSource {
    func deleteCalendarItem(id: String) async throws {
        try await client.from("calendar_items").delete().eq("id", value: id).execute()
    }

    func loadCalendarRows() async throws -> [CalendarItemRow] {
        try await client.from("calendar_items")
            .select(
                "id,title,note,place,remind_minutes,starts_on,at_time,weekdays,repeat_until,skip_holidays,"
                    + "assignee,assignee_person,cash_cents,alarm_minutes"
            )
            .execute().value
    }

    func loadHolidayRows() async throws -> [HolidayRow] {
        try await client.from("holidays")
            .select("id,name,starts_on,ends_on")
            .order("starts_on")
            .execute().value
    }
}
