import Foundation
import Supabase

enum DataSourceError: Error {
    case noFamily
    /// No person of the household is marked as having a pickup.
    case noChild
    /// The data source cannot do this (test fakes).
    case unsupported
}

/// Reads and writes the family's data. Row-level security in the database decides what is allowed.
actor SupabaseDataSource: FamilyDataSource {
    let client: SupabaseClient
    private var cachedFamilyId: UUID?
    /// True once the tasks were read with their note, i.e. the database has that column. Until then the note is
    /// neither read nor written, so that tasks keep working before the database change was run.
    private var taskNotesAvailable = false

    init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: Tasks

    func loadTasks() async throws -> TaskBoard {
        let rows = try await loadTaskRows()
        let names = try await peopleNames()
        let sources = await loadSources(table: "tasks")
        return TaskBoard(tasks: rows.map {
            var item = $0.makeItem(names: names)
            item.source = sources[item.id]
            return item
        })
    }

    private func loadTaskRows() async throws -> [TaskRow] {
        if let rows: [TaskRow] = try? await client.from("tasks")
            .select(TaskRow.columnsWithNote).order("created_at").execute().value {
            taskNotesAvailable = true
            return rows
        }
        taskNotesAvailable = false
        return try await client.from("tasks").select(TaskRow.columns).order("created_at").execute().value
    }

    func setTaskStatus(id: String, status: TaskStatus) async throws {
        guard let uuid = UUID(uuidString: id) else { return }
        try await client.rpc("set_task_status", params: [
            "task_id": uuid.uuidString,
            "new_status": status.databaseValue
        ]).execute()
    }

    func saveTask(_ draft: TaskDraft) async throws {
        if let id = draft.id {
            let columns = AssigneeColumns(memberId: draft.assigneeId)
            let write = TaskWrite(
                familyId: nil, title: draft.title, assignee: columns.member, assigneePerson: columns.person,
                dueOn: draft.dueOn, dueTime: draft.dueTime, cashCents: draft.cashCents,
                alarmMinutes: draft.alarmMinutes, note: taskNotesAvailable ? draft.note : nil
            )
            try await client.from("tasks").update(write).eq("id", value: id).execute()
        } else {
            let columns = AssigneeColumns(memberId: draft.assigneeId)
            let write = TaskWrite(
                familyId: try await familyId(), title: draft.title,
                assignee: columns.member, assigneePerson: columns.person,
                dueOn: draft.dueOn, dueTime: draft.dueTime, cashCents: draft.cashCents,
                alarmMinutes: draft.alarmMinutes, source: draft.source, note: taskNotesAvailable ? draft.note : nil
            )
            try await client.from("tasks").insert(write).execute()
        }
    }

    func deleteTask(id: String) async throws {
        try await client.from("tasks").delete().eq("id", value: id).execute()
    }

    // MARK: Mail suggestions and push

    func loadSuggestions() async throws -> [InboxSuggestion] {
        let rows: [InboxRow] = try await client.from("inbox_items")
            .select("id,sender,subject,link,suggestion")
            .eq("status", value: "new")
            .order("received_at", ascending: false)
            .execute().value
        return rows.compactMap { $0.makeSuggestion() }
    }

    func decideSuggestion(id: String, decision: SuggestionDecision) async throws {
        try await client.from("inbox_items")
            .update(["status": decision.databaseValue])
            .eq("id", value: id)
            .execute()
    }

    func registerDevice(token: String) async throws {
        try await client.rpc("register_device", params: ["device_token": token]).execute()
    }

    // MARK: Shopping

    func loadShoppingList() async throws -> ShoppingList {
        let rows: [ShoppingItemRow] = try await client.from("shopping_items")
            .select("id,name,quantity,category,in_basket,label")
            .order("created_at")
            .execute().value
        return ShoppingList(items: rows.map { $0.makeItem() })
    }

    func addShoppingItem(name: String) async throws -> ShoppingItem {
        let familyId = try await familyId()
        let row: ShoppingItemRow = try await client.from("shopping_items")
            .insert(NewShoppingRow(familyId: familyId, name: name))
            .select("id,name,quantity,category,in_basket,label")
            .single()
            .execute().value
        return row.makeItem()
    }

    func setInBasket(id: String, inBasket: Bool) async throws {
        try await client.from("shopping_items")
            .update(["in_basket": inBasket])
            .eq("id", value: id)
            .execute()
    }

    // MARK: Calendar

    func loadCalendar() async throws -> [CalendarData] {
        // These requests do not depend on each other, so they run at the same time instead of one after the other.
        // That is what makes the home screen fill quickly after the app is opened.
        async let rowsRequest = loadCalendarRows()
        async let holidaysRequest = loadHolidayRows()
        async let namesRequest = peopleNames()
        async let sourcesRequest = loadSources(table: "calendar_items")
        // Tasks with a date are shown in the week. If they cannot be loaded, the week still works.
        async let tasksRequest = try? await loadTasks().tasks.filter { $0.dueOn != nil }
        async let cashRequest = loadCashReady()
        async let cancelledRequest = loadCancelled()
        async let absencesRequest = loadAbsences()
        async let childrenRequest = loadPickupChildren()

        let rows = try await rowsRequest
        let holidayRows = try await holidaysRequest
        let names = try await namesRequest
        let sources = await sourcesRequest
        let shared = CalendarData(
            items: rows.compactMap { row in
                var item = row.makeItem(names: names)
                item?.source = sources[row.id.uuidString]
                return item
            },
            datedTasks: await tasksRequest ?? [],
            holidays: holidayRows.map { $0.makeHoliday() },
            cashReady: await cashRequest,
            cancelled: await cancelledRequest,
            absences: await absencesRequest
        )
        let children = await childrenRequest
        if children.isEmpty { return [shared] }
        var result: [CalendarData] = []
        for child in children {
            var data = shared
            await loadPickup(of: child, into: &data)
            result.append(data)
        }
        return result
    }

    func saveCalendarItem(_ draft: CalendarItemDraft) async throws {
        if let id = draft.id {
            try await client.from("calendar_items")
                .update(CalendarItemWrite(familyId: nil, draft: draft))
                .eq("id", value: id)
                .execute()
        } else {
            try await client.from("calendar_items")
                .insert(CalendarItemWrite(familyId: try await familyId(), draft: draft))
                .execute()
        }
    }

    func setPickupTimes(_ times: [Weekday: TimeOfDay], child: String?) async throws {
        let familyId = try await familyId()
        let person = try await pickupChildId(child)
        let rows = times.map {
            PickupWrite(
                familyId: familyId, personId: person, weekday: $0.key.rawValue, pickupTime: $0.value.databaseValue
            )
        }
        if !rows.isEmpty {
            try await client.from("pickup_times")
                .upsert(rows, onConflict: "family_id,person_id,weekday").execute()
        }
        for day in Weekday.allCases where times[day] == nil {
            try await client.from("pickup_times").delete()
                .eq("person_id", value: person.uuidString).eq("weekday", value: day.rawValue).execute()
        }
    }

    func setPickupDriver(day: String, memberId: String?, child: String?) async throws {
        let person = try await pickupChildId(child)
        guard let memberId else {
            try await client.from("pickup_drivers").delete()
                .eq("person_id", value: person.uuidString).eq("day", value: day).execute()
            return
        }
        guard let driver = UUID(uuidString: memberId) else { return }
        let write = PickupDriverWrite(
            familyId: try await familyId(), personId: person, day: day, driver: driver.uuidString.lowercased()
        )
        try await client.from("pickup_drivers").upsert(write, onConflict: "family_id,person_id,day").execute()
    }

    func setPickupOverride(day: String, override: PickupOverride?, child: String?) async throws {
        let person = try await pickupChildId(child)
        guard let override else {
            try await client.from("pickup_overrides").delete()
                .eq("person_id", value: person.uuidString).eq("day", value: day).execute()
            return
        }
        var time: String?
        if case let .time(value) = override { time = value.databaseValue }
        let write = PickupOverrideWrite(familyId: try await familyId(), personId: person, day: day, pickupTime: time)
        try await client.from("pickup_overrides").upsert(write, onConflict: "family_id,person_id,day").execute()
    }

    func setPickupNotes(_ notes: [PickupNote], child: String?) async throws {
        let family = try await familyId()
        let person = try await pickupChildId(child)
        let writes = notes.map {
            PickupNoteWrite(
                familyId: family, personId: person, weekday: $0.weekday.rawValue, validFrom: $0.validFrom,
                note: $0.note
            )
        }
        try await client.from("pickup_notes")
            .upsert(writes, onConflict: "family_id,person_id,weekday,valid_from").execute()
    }

    func setPickupNoteOverride(day: String, note: String?, child: String?) async throws {
        let person = try await pickupChildId(child)
        guard let note else {
            try await client.from("pickup_note_overrides").delete()
                .eq("person_id", value: person.uuidString).eq("day", value: day).execute()
            return
        }
        let write = PickupNoteOverrideWrite(familyId: try await familyId(), personId: person, day: day, note: note)
        try await client.from("pickup_note_overrides").upsert(write, onConflict: "family_id,person_id,day").execute()
    }

    func setPickupReminder(minutes: Int, child: String?) async throws {
        let person = try await pickupChildId(child)
        try await client.from("pickup_times")
            .update(["remind_minutes": minutes])
            .eq("person_id", value: person.uuidString)
            .execute()
    }

    func addHoliday(name: String, startsOn: String, endsOn: String) async throws {
        let write = HolidayWrite(familyId: try await familyId(), name: name, startsOn: startsOn, endsOn: endsOn)
        try await client.from("holidays").insert(write).execute()
    }

    func deleteHoliday(id: String) async throws {
        try await client.from("holidays").delete().eq("id", value: id).execute()
    }

    // MARK: People

    func loadMembers() async throws -> [Member] {
        let names = try await peopleNames()
        let accounts = names.members.map { Member(id: $0.key.uuidString, name: $0.value) }
        let people = names.people.map { Member(id: Member.personPrefix + $0.key.uuidString, name: $0.value) }
        return (accounts + people).sorted { $0.name < $1.name }
    }

    func currentMemberName() async throws -> String? {
        let userId = try await client.auth.session.user.id
        return try await memberNames()[userId]
    }

    // MARK: Helpers

    private func peopleNames() async throws -> PeopleNames {
        let rows: [PersonRow] = try await client.from("household_people")
            .select("id,display_name")
            .execute().value
        return PeopleNames(
            members: try await memberNames(),
            people: Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0.displayName) })
        )
    }

    private func memberNames() async throws -> [UUID: String] {
        let members: [MemberRow] = try await client.from("family_members")
            .select("family_id,user_id,display_name")
            .execute().value
        return Dictionary(uniqueKeysWithValues: members.map { ($0.userId, $0.displayName) })
    }

    func familyId() async throws -> UUID {
        if let cachedFamilyId { return cachedFamilyId }
        let members: [MemberRow] = try await client.from("family_members")
            .select("family_id,user_id,display_name")
            .limit(1)
            .execute().value
        guard let first = members.first else { throw DataSourceError.noFamily }
        cachedFamilyId = first.familyId
        return first.familyId
    }
}
