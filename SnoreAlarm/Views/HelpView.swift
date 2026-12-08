import SwiftUI

/// 「詳しい説明」の画面。設定の画面などには 1 文だけ置き、長い説明はここで読めるようにする
/// (おやすみコールの画面と同じ形。2026-12-08、デザインの見直し)。
/// 文は前に各画面の下に出していたものと同じにして、訳もそのまま使う
struct HelpView: View {
    struct Topic: Identifiable {
        let id = UUID()
        /// 見出し。なければ出さない
        var title: String?
        var text: Text
    }

    let topics: [Topic]

    var body: some View {
        Form {
            ForEach(topics) { topic in
                if let title = topic.title {
                    Section(title) {
                        row(topic.text)
                    }
                } else {
                    Section {
                        row(topic.text)
                    }
                }
            }
        }
        .navigationTitle("詳しい説明")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ text: Text) -> some View {
        text
            .padding(.vertical, 4)
    }
}

/// 「詳しい説明」を開く行
struct HelpLink: View {
    let topics: [HelpView.Topic]

    var body: some View {
        NavigationLink("詳しい説明") {
            HelpView(topics: topics)
        }
    }
}
