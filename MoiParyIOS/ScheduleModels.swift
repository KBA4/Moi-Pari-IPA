import Foundation

struct Bell: Codable, Hashable { let n: Int; let start: String; let end: String }
struct Lesson: Codable, Hashable { let n: Int; let subject: String; let teacher: String?; let cab: String? }
struct ScheduleFile: Codable { let course: Int; let groups: [String: [String: [String: [Lesson]]]] }
struct ChangeEntry: Codable { let group: String; let course: Int?; let to: Int; let from: Int?; let subgroup: Int?; let old: String?; let old_text: String?; let action: String?; let teachers: [String]?; let teacher: String?; let cab: String?; let note: String? }
struct ChangeDay: Codable { let date: String; let weekday: String; let week: String?; let entries: [ChangeEntry]; let practice: [String: String?]?; let mode: String? }
struct ChangesFile: Codable { let days: [ChangeDay] }
struct BellsFile: Codable { let dayset: [String: String]; let sets: [String: [Bell]] }
struct MetaFile: Codable { let week_anchor: WeekAnchor? }
struct WeekAnchor: Codable { let monday: String; let week: String }

struct DisplayLesson: Identifiable, Hashable, Codable {
    let id: String; let n: Int; var subject: String; var teacher: String?; var cab: String?; var replaced: Bool = false; var cancelled = false
}
