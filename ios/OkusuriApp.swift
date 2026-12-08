import SwiftUI
import UserNotifications

struct Dose: Codable, Identifiable {
 var id = UUID()
 var name: String
 var amount: String
 var morning: Bool
}
@main struct OkusuriApp: App {
 var body: some Scene { WindowGroup { ContentView() } }
}
struct ContentView: View {
 @AppStorage("doses") private var stored = Data()
 @AppStorage("records") private var history = Data()
 @State private var doses: [Dose] = []
 @State private var records: [String: Date] = [:]
 @State private var name = ""
 @State private var amount = ""
 @State private var morning = true
 @State private var status = ""
 @State private var day = Date()
 @Environment(\.scenePhase) private var phase
 private func key(_ d: Date, _ dose: Dose) -> String {
 let c = Calendar.current.dateComponents([.year,.month,.day], from:d)
 return "\(c.year!)-\(c.month!)-\(c.day!)-\(dose.id)"
 }
 var body: some View {
 NavigationStack {
 Form {
 DatePicker("日付", selection:$day, in: ...Date(), displayedComponents:.date)
 ForEach([true,false], id: \.self) { am in
 Section(am ? "朝 06:50" : "夜 21:00") {
 ForEach(doses.filter{$0.morning == am}) { dose in
 let k = key(day,dose)
 Button {
 if records[k] == nil {
 records[k] = Date()
 history = (try? JSONEncoder().encode(records)) ?? Data()
 Task { await schedule() }
 }
 } label: {
 VStack(alignment:.leading) {
 Text(dose.name + " " + dose.amount)
 if let date = records[k] { Text("服用済み " + date.formatted(date:.omitted,time:.shortened)).foregroundStyle(.green) }
 else { Text("飲んだ（記録する）") }
 }
 }.disabled(records[k] != nil || !Calendar.current.isDateInToday(day))
 }
 }
 }
 Section("薬の登録（端末内のみ）") {
 TextField("薬の名前",text:$name)
 TextField("用量",text:$amount)
 Toggle("朝（オフは夜）",isOn:$morning)
 Button("追加") {
 guard !name.isEmpty, !amount.isEmpty else { return }
 doses.append(Dose(name:name,amount:amount,morning:morning))
 stored = (try? JSONEncoder().encode(doses)) ?? Data()
 name = ""; amount = ""
 Task { await schedule() }
 }
 }
 Section("通知") {
 Button("通知を許可・更新") {
 Task {
 do {
 let allowed = try await UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound,.badge])
 status = allowed ? "通知許可済み" : "設定から通知を許可してください"
 if allowed { await schedule() }
 } catch { status = error.localizedDescription }
 }
 }
 Text(status)
 Text("通知は今後14日分を予約します。定期的にアプリを開いてください。未記録でも未服用とは限りません。")
 }
 }.navigationTitle("お薬チェック")
 }.task {
 doses = (try? JSONDecoder().decode([Dose].self,from:stored)) ?? []
 records = (try? JSONDecoder().decode([String:Date].self,from:history)) ?? [:]
 await schedule()
 }.onChange(of:phase) { _, p in if p == .active { Task { await schedule() } } }
 }
 @MainActor private func schedule() async {
 let center = UNUserNotificationCenter.current()
 let settings = await center.notificationSettings()
 guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
 let cal = Calendar.current
 let pending = await center.pendingNotificationRequests()
 center.removePendingNotificationRequests(withIdentifiers:pending.filter{$0.identifier.hasPrefix("okusuri-")}.map{$0.identifier})
 for offset in 0..<14 {
 guard let d = cal.date(byAdding:.day,value:offset,to:Date()) else { continue }
 for am in [true,false] {
 let group = doses.filter{$0.morning == am}
 guard !group.isEmpty, group.contains(where:{records[key(d,$0)] == nil}) else { continue }
 for retry in [false,true] {
 let hour = am ? (retry ? 7 : 6) : 21
 let minute = am ? (retry ? 20 : 50) : (retry ? 30 : 0)
 guard let target = cal.date(bySettingHour:hour,minute:minute,second:0,of:d), target > Date() else { continue }
 let content = UNMutableNotificationContent()
 content.title = "お薬チェック"
 content.body = retry ? "服用記録を確認してください。" : "服用予定の時間です。"
 content.sound = .default
 let trigger = UNCalendarNotificationTrigger(dateMatching:cal.dateComponents([.year,.month,.day,.hour,.minute],from:target),repeats:false)
 do { try await center.add(UNNotificationRequest(identifier:"okusuri-\(offset)-\(am)-\(retry)",content:content,trigger:trigger)) }
 catch { status = "通知予約エラー: " + error.localizedDescription }
 }
 }
 }
 }
}
