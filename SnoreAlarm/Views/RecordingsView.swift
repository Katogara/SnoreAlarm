import SwiftUI

/// 録音したいびきの一覧 (直近1週間)。アプリを終了してログが消えたあとも聞き直せる。
struct RecordingsView: View {
    @Environment(SnoreMonitor.self) private var monitor
    @Environment(SnorePlayer.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var recordings: [RecordingStore.Recording] = []

    var body: some View {
        NavigationStack {
            List {
                if monitor.isActive {
                    // 録音が多いとフッターは見えないため、先頭に出す
                    Section {
                        Label {
                            PhraseText("監視中は録音を再生できません。")
                        } icon: {
                            Image(systemName: "speaker.slash")
                        }
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Section {
                    if recordings.isEmpty {
                        Text("録音したいびきはまだありません")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(recordings) { recording in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(recording.date.formatted(date: .abbreviated, time: .standard))
                                        .font(.subheadline.monospacedDigit())
                                    Text(verbatim: recording.kindLabel + String(localized: "\(String(format: "%.1f", recording.duration))秒"))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                PlayButton(url: recording.url)
                                    .disabled(monitor.isActive)
                            }
                            PlaybackWaveform(url: recording.url)
                        }
                    }
                    .onDelete(perform: delete)
                }
                // 「物音」「休止中」などの説明は「詳しい説明」に移した (2026-12-08、デザインの見直し)
                Section {
                    HelpLink(topics: [.init(title: nil, text: PhraseText("再生中は波形を表示します (横が時間、上下が録音したままの音の大きさ)。「物音」は、いびきに似ているものの途切れ途切れの音 (画面のタップの連続など) だったため、いびきに数えなかった音です。「休止中」は、iPhone を手に持って使っていたため、いびきに数えなかった音です。いびきを聞き逃していないかを確かめられるよう、どちらも録音しています。録音は1週間で自動的に削除されます。左にスワイプすると削除できます。"))])
                } footer: {
                    PhraseText("録音は1週間で自動的に削除されます。左にスワイプすると削除できます。")
                }
            }
            .navigationTitle("録音したいびき")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完了") { dismiss() }
                }
            }
            .task {
                recordings = RecordingStore.list().filter { Date().timeIntervalSince($0.date) <= RecordingStore.retention }
            }
            .onDisappear {
                player.stop()
            }
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            if player.playingURL == recordings[index].url {
                player.stop()
            }
            RecordingStore.delete(recordings[index])
        }
        recordings.remove(atOffsets: offsets)
    }
}

/// 録音の再生・停止ボタン
struct PlayButton: View {
    @Environment(SnorePlayer.self) private var player
    let url: URL

    var body: some View {
        let isPlaying = player.playingURL == url
        Button {
            player.toggle(url)
        } label: {
            Image(systemName: isPlaying ? "stop.circle.fill" : "play.circle.fill")
                .font(.title2)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(isPlaying ? String(localized: "停止") : String(localized: "再生"))
    }
}
