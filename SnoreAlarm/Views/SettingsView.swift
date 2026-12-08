import SwiftUI

struct SettingsView: View {
    @Environment(SnoreMonitor.self) private var monitor
    @Environment(\.dismiss) private var dismiss

    @AppStorage(AlarmSettings.Key.sensitivity) private var sensitivity = AlarmSettings.Default.sensitivity
    @AppStorage(AlarmSettings.Key.requiredSnores) private var requiredSnores = AlarmSettings.Default.requiredSnores
    @AppStorage(AlarmSettings.Key.windowSeconds) private var windowSeconds = AlarmSettings.Default.windowSeconds
    @AppStorage(AlarmSettings.Key.vibrationSeconds) private var vibrationSeconds = AlarmSettings.Default.vibrationSeconds
    @AppStorage(AlarmSettings.Key.startDelayMinutes) private var startDelayMinutes = AlarmSettings.Default.startDelayMinutes
    @AppStorage(AlarmSettings.Key.recordSnores) private var recordSnores = AlarmSettings.Default.recordSnores
    @AppStorage(AlarmSettings.Key.dayBoundaryMinutes) private var dayBoundaryMinutes = AlarmSettings.Default.dayBoundaryMinutes
    @AppStorage(AlarmSettings.Key.watchFallback) private var watchFallback = AlarmSettings.Default.watchFallback
    @AppStorage(AlarmSettings.Key.autoStopEnabled) private var autoStopEnabled = AlarmSettings.Default.autoStopEnabled
    @AppStorage(AlarmSettings.Key.scheduleEndMinutes) private var scheduleEndMinutes = AlarmSettings.Default.scheduleEndMinutes
    @State private var showingPaywall = false
    @State private var showingManage = false

    var body: some View {
        NavigationStack {
            Form {
                if monitor.isActive {
                    Section {
                        PhraseText("検知・振動・録音の変更は次に監視を開始したときに反映されます。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    Picker("感度", selection: $sensitivity) {
                        ForEach(Sensitivity.allCases) { level in
                            Text(level.label).tag(level)
                        }
                    }
                    Stepper("いびき \(requiredSnores) 回", value: $requiredSnores, in: 2...10)
                    Picker("検知する時間", selection: $windowSeconds) {
                        Text("30秒以内").tag(30)
                        Text("1分以内").tag(60)
                        Text("2分以内").tag(120)
                        Text("3分以内").tag(180)
                    }
                    HelpLink(topics: detectHelp)
                } header: {
                    Text("検知")
                } footer: {
                    // 説明は 1 文にし、残りは「詳しい説明」に移した (2026-12-08、デザインの見直し)
                    PhraseText("指定した時間内に指定回数のいびきを検知すると振動します。")
                }

                Section("振動") {
                    Stepper("振動の長さ \(vibrationSeconds) 秒", value: $vibrationSeconds, in: 3...60)
                    Button("振動をテスト") {
                        monitor.testVibration()
                    }
                }

                Section {
                    Toggle(isOn: $watchFallback) {
                        PhraseText("Watch で止まらないときは iPhone も振動")
                    }
                    NavigationLink("Apple Watch で使うための準備") {
                        ScrollView {
                            WatchSetupGuide()
                                .padding()
                        }
                        .navigationTitle("Apple Watch")
                        .navigationBarTitleDisplayMode(.inline)
                    }
                    HelpLink(topics: watchHelp)
                } header: {
                    Text("Apple Watch")
                } footer: {
                    PhraseText("Watch に通知してから\(Int(WatchAlert.fallbackWindow / 60))分以内にまた振動の条件に達したら、iPhone も振動させます。")
                }

                Section {
                    Picker("開始までの待ち時間", selection: $startDelayMinutes) {
                        Text("なし").tag(0)
                        Text("10分").tag(10)
                        Text("20分").tag(20)
                        Text("30分").tag(30)
                        Text("60分").tag(60)
                    }
                } header: {
                    Text("開始")
                } footer: {
                    PhraseText("寝付くまでの間は検知しないようにできます。")
                }

                // 自動終了は監視そのものの設定なので、おやすみコールの画面から移した (2026-12-06、利用者の指摘とチームの検討)
                Section {
                    Toggle("朝に自動で終了する", isOn: $autoStopEnabled)
                    DatePicker("終了の時刻", selection: timeBinding($scheduleEndMinutes), displayedComponents: .hourAndMinute)
                } header: {
                    Text("終了")
                } footer: {
                    PhraseText("監視を止め忘れても、この時刻に自動で終了します。おやすみコールもこの時刻までを一晩とみなします。")
                }

                Section {
                    Toggle("いびきを録音する", isOn: $recordSnores)
                } header: {
                    Text("録音")
                } footer: {
                    PhraseText("いびきと判定した音と、いびきに似た音を数秒ずつ端末内に保存し、1週間で自動的に削除します。1回あたり約12KBです。")
                }

                Section {
                    DatePicker("1日の区切り", selection: timeBinding($dayBoundaryMinutes), displayedComponents: .hourAndMinute)
                    HelpLink(topics: dayHelp)
                } header: {
                    Text("一晩の記録")
                } footer: {
                    PhraseText("この時刻を区切りにして、監視を一晩ずつまとめます。")
                }

                SubscriptionSection(showingPaywall: $showingPaywall, showingManage: $showingManage)

                Section {
                    Button("はじめの説明を見る") {
                        dismiss()
                        // 設定の画面が閉じてから、メイン画面に説明を出す (画面を 2 つ同時には出せないため)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                            UserDefaults.standard.set(false, forKey: AlarmSettings.Key.hasCompletedOnboarding)
                        }
                    }
                    Link("プライバシーポリシー", destination: SubscriptionStore.privacyURL)
                } header: {
                    Text("このアプリについて")
                }

                #if DIAGNOSTICS
                DiagnosticsSection()
                #endif
            }
            .sheet(isPresented: $showingPaywall) {
                PaywallView()
            }
            .manageSubscriptionsSheet(isPresented: $showingManage)
            // 自動終了の設定を、監視中ならすぐ反映する (おやすみコールの予約もし直す)
            .onDisappear {
                monitor.applySchedule()
            }
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完了") { dismiss() }
                }
            }
        }
    }

    // 設定の「詳しい説明」。項目ごとに、その項目の説明だけを開く。
    // 文は前に設定の画面の下に出していたものと同じ (訳もそのまま使う)

    private var detectHelp: [HelpView.Topic] {
        [.init(title: String(localized: "検知"),
               text: PhraseText("指定した時間内に指定回数のいびきを検知すると振動します。誤検知が多い場合は感度を下げるか回数を増やしてください。"))]
    }

    private var watchHelp: [HelpView.Topic] {
        [.init(title: "Apple Watch",
               text: PhraseText("Apple Watch で知らせる設定のとき、Watch に通知を送ってから\(Int(WatchAlert.fallbackWindow / 60))分以内にまたいびきで振動の条件に達したら、Watch では起きなかったとみなして iPhone も振動させます。Watch に通知が届いたかどうかは iPhone から確かめられないためです。Watch などで「振動を止める」を押して止めたときは、起きたとみなして iPhone は振動させません。両方で知らせる設定のときは、はじめから iPhone も振動します。"))]
    }

    private var dayHelp: [HelpView.Topic] {
        [.init(title: String(localized: "一晩の記録"),
               text: PhraseText("この時刻から翌日のこの時刻の前までに始めた監視を一晩としてまとめ、最初の開始から最後の終了までをグラフにします (初期値 12:00)。昼に眠る場合は、起きている時間帯の時刻にしてください。"))]
    }

    /// 0 時からの分を DatePicker の時刻として扱う
    private func timeBinding(_ minutes: Binding<Int>) -> Binding<Date> {
        minutesBinding(minutes)
    }
}
