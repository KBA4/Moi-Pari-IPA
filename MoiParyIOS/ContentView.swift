import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: ScheduleStore
    var body: some View {
        TabView(selection: $store.tab) {
            ScheduleView(full: true).tabItem { Label("Полное", systemImage: "calendar") }.tag(0)
            ScheduleView(full: false).tabItem { Label("Основное", systemImage: "list.bullet") }.tag(1)
            BellsView().tabItem { Label("Звонки", systemImage: "bell") }.tag(2)
            TeachersView().tabItem { Label("Преподаватели", systemImage: "person.2") }.tag(3)
            SettingsView().tabItem { Label("Настройки", systemImage: "gearshape") }.tag(4)
        }.tint(.indigo)
    }
}

struct ScheduleView: View {
    @EnvironmentObject var store: ScheduleStore
    let full: Bool
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Button { store.shift(-1) } label: { Image(systemName: "chevron.left") }
                    Spacer(); VStack { Text(store.date, format: .dateTime.day().month(.wide).weekday(.wide)).font(.headline); Text(store.weekTitle).font(.caption).foregroundStyle(.secondary) }; Spacer()
                    Button { store.shift(1) } label: { Image(systemName: "chevron.right") }
                }.padding(.horizontal).padding(.vertical, 10)
                Picker("Группа", selection: $store.activeGroup) { ForEach(store.groups, id: \.self) { Text($0).tag($0) } }.pickerStyle(.menu)
                if store.loading { ProgressView().padding() }
                List(store.visibleLessons) { lesson in
                    HStack(alignment: .top, spacing: 14) {
                        Text(lesson.n == 0 ? "РОВ" : "\(lesson.n)").font(.title3.bold()).frame(width: 42, alignment: .leading)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(lesson.subject).font(.headline)
                            if let teacher = lesson.teacher { Text(teacher).foregroundStyle(.secondary) }
                            if let cab = lesson.cab { Text("Каб. \(cab)").font(.caption).foregroundStyle(.secondary) }
                        }
                    }.padding(.vertical, 5)
                }.listStyle(.insetGrouped)
            }.navigationTitle(full ? "Полное расписание" : "Расписание")
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { Task { await store.refresh() } } label: { Image(systemName: "arrow.clockwise") } } }
        }
    }
}

struct BellsView: View {
    @EnvironmentObject var store: ScheduleStore
    var body: some View { NavigationStack { List { ForEach(store.bells.sets.keys.sorted(), id: \.self) { key in Section(key == "tue" ? "Вторник" : "Обычные звонки") { ForEach(store.bells.sets[key] ?? [], id: \.n) { b in HStack { Text(b.n == 0 ? "РОВ" : "\(b.n) пара"); Spacer(); Text("\(b.start) – \(b.end)") } } } } }.navigationTitle("Звонки") } }
}

struct TeachersView: View {
    @EnvironmentObject var store: ScheduleStore
    @State private var query = ""
    var body: some View { NavigationStack { List(store.teachers.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }, id: \.self) { Text($0) }.searchable(text: $query).navigationTitle("Преподаватели") } }
}

struct SettingsView: View {
    @EnvironmentObject var store: ScheduleStore
    var body: some View { NavigationStack { Form {
        Section("Данные") {
            Button("Обновить расписание") { Task { await store.refresh() } }
            Toggle("Уведомлять о новых заменах", isOn: $store.notificationsEnabled)
            Button("Разрешить уведомления") { Task { await store.requestNotifications() } }
        }
        Section("Недели") { Toggle("Поменять белую и зелёную недели", isOn: $store.flipWeek); Text("Сейчас: \(store.weekTitle). Используйте переключатель, если сайт показывает недели наоборот.").font(.footnote).foregroundStyle(.secondary) }
        Section("Группа") { Picker("Активная группа", selection: $store.activeGroup) { ForEach(store.groups, id: \.self) { Text($0).tag($0) } } }
        Section("О приложении") { Text("Мои пары для iPhone") }
    }.navigationTitle("Настройки") } }
}
