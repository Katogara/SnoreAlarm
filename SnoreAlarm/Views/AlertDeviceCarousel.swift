import SwiftUI

/// 知らせる端末を、楕円の軌道を回る 3D のカルーセルで選ぶ。
/// 手前に来た端末が選んでいる端末で、大きく色付きで出す。奥の端末は小さく薄くぼかし、軌道に沿って傾けて出す。
/// 左右に 1 回なぞると隣の端末へ 1 つだけ回り、すばやくなぞったときだけ止まる位置をわずかに行き過ぎてから引き戻される。奥の端末を押すと、その端末が手前に回ってくる
struct AlertDeviceCarousel: View {
    @Binding var selection: AlertDevice
    /// 回転の位置 (端末 1 つ分が 1)。整数 n のとき、n 番目 (端末の数で割った余り) の端末が手前に来る
    @State private var rotation: Double
    /// なぞり始めたときの `rotation`。なぞっていないときは nil
    @State private var dragStart: Double?
    /// なぞり始めの向きが縦か。縦のときは回さず、リストのスクロールに任せる
    @State private var dragIsVertical = false
    /// なぞり終えた時刻。指を離したときに、指の下に来た端末のボタンが押されたことにならないようにする
    @State private var dragEndedAt = Date.distantPast

    private static let devices = AlertDevice.allCases
    private static let height: CGFloat = 150
    private static let spring = Animation.spring(response: 0.55, dampingFraction: 0.72)

    init(selection: Binding<AlertDevice>) {
        _selection = selection
        _rotation = State(initialValue: Double(Self.index(of: selection.wrappedValue)))
    }

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { proxy in
                let radiusX = proxy.size.width * 0.33
                let radiusY: CGFloat = 16
                let step = max(radiusX * 0.9, 1)
                ZStack {
                    // 軌道
                    Ellipse()
                        .stroke(Color.secondary.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [3, 5]))
                        .frame(width: radiusX * 2, height: radiusY * 2 + 20)
                        .offset(y: 34)
                    // 手前の端末の足元の光
                    Ellipse()
                        .fill(RadialGradient(colors: [Color.accentColor.opacity(0.45), Color.accentColor.opacity(0)],
                                             center: .center, startRadius: 0, endRadius: 60))
                        .frame(width: 130, height: 26)
                        .offset(y: radiusY + 42)
                        .blur(radius: 2)

                    ForEach(Array(Self.devices.enumerated()), id: \.element) { index, device in
                        Button {
                            // なぞったあと指を離しただけのときは、押したことにしない
                            guard dragStart == nil, Date().timeIntervalSince(dragEndedAt) > 0.35 else { return }
                            settle(at: nearestRotation(to: index))
                        } label: {
                            OrbitItem(device: device, index: index, count: Self.devices.count,
                                      rotation: rotation, radiusX: radiusX, radiusY: radiusY)
                        }
                        // List の行の中に複数のボタンを置くため、.plain にして行全体が押されないようにする
                        .buttonStyle(.plain)
                        .zIndex(OrbitItem.depth(index: index, count: Self.devices.count, rotation: rotation))
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .contentShape(Rectangle())
                // 左になぞると次の端末へ、右になぞると前の端末へ回す。
                // 上下になぞったときは回さず、リストのスクロールに任せる (利用者の指示、2026-12-06)。
                // そのため highPriorityGesture ではなく simultaneousGesture にして、スクロールを止めない
                .simultaneousGesture(
                    DragGesture(minimumDistance: 10)
                        .onChanged { value in
                            if dragStart == nil {
                                dragStart = rotation
                                dragIsVertical = abs(value.translation.height) > abs(value.translation.width)
                            }
                            if let start = dragStart, !dragIsVertical {
                                rotation = start + Self.resisted(-along(value.translation) / step)
                            }
                        }
                        .onEnded { value in
                            guard let start = dragStart else { return }
                            dragStart = nil
                            dragEndedAt = Date()
                            if dragIsVertical { return }
                            // 1 回なぞると、勢いにかかわらず隣の端末へ 1 つだけ進む。少しだけなら元に戻す
                            let moved = -along(value.predictedEndTranslation) / step
                            let direction: Double = moved > 0.3 ? 1 : (moved < -0.3 ? -1 : 0)
                            let target = start + direction
                            settle(at: target, animation: overshoot(toward: target, direction: direction,
                                                                     speed: abs(along(value.velocity)) / step))
                        }
                )
            }
            .frame(height: Self.height)

            Text(selection.label)
                .font(.headline)
                .foregroundStyle(Color.accentColor)
                .contentTransition(.opacity)
                .animation(.easeInOut(duration: 0.2), value: selection)

            HStack(spacing: 6) {
                ForEach(Self.devices) { device in
                    Capsule()
                        .fill(device == selection ? Color.accentColor : Color.secondary.opacity(0.3))
                        .frame(width: device == selection ? 18 : 6, height: 6)
                }
            }
            .animation(Self.spring, value: selection)
        }
        .padding(.vertical, 4)
        .sensoryFeedback(.selection, trigger: selection)
        .onChange(of: selection) {
            // ほかの画面で端末を変えたときも、選んだ端末を手前に回す
            if dragStart == nil && device(at: rotation.rounded()) != selection {
                settle(at: nearestRotation(to: Self.index(of: selection)))
            }
        }
        .accessibilityElement()
        .accessibilityLabel("知らせる端末")
        .accessibilityValue(selection.label)
        .accessibilityHint("上下にスワイプして切り替えます")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: settle(at: rotation.rounded() + 1)
            case .decrement: settle(at: rotation.rounded() - 1)
            @unknown default: break
            }
        }
    }

    /// なぞり始めの向き (横か縦) に沿った動きの量
    private func along(_ size: CGSize) -> CGFloat {
        dragIsVertical ? size.height : size.width
    }

    private static func index(of device: AlertDevice) -> Int {
        devices.firstIndex(of: device) ?? 0
    }

    private func device(at rotation: Double) -> AlertDevice {
        let count = Self.devices.count
        let index = (Int(rotation) % count + count) % count
        return Self.devices[index]
    }

    /// `index` 番目の端末を手前に出す回転の位置のうち、いまの位置からいちばん近いもの (回る量がいちばん少ない向き)
    private func nearestRotation(to index: Int) -> Double {
        (rotation + OrbitItem.wrapped(Double(index) - rotation, count: Self.devices.count)).rounded()
    }

    /// なぞっている量 (端末 1 つ分が 1)。1 つ分を超えた先は重くして、隣の端末より先へは回りにくくする
    private static func resisted(_ moved: Double) -> Double {
        let size = abs(moved)
        guard size > 1 else { return moved }
        return (1 + (size - 1) * 0.25) * (moved < 0 ? -1 : 1)
    }

    /// 指を離したあとの動き。ゆっくり離したときは行き過ぎずにそのまま止める。
    /// すばやくなぞったときだけ、勢いを残して止まる位置をわずかに行き過ぎ、ばねで引き戻す
    private func overshoot(toward target: Double, direction: Double, speed: Double) -> Animation {
        let remaining = (target - rotation) * direction
        let settleOnly = Animation.interpolatingSpring(duration: 0.4, bounce: 0)
        // 速さは端末いくつ分 / 秒。ゆっくりのときや、もう止まる位置に来ているときは行き過ぎさせない
        guard direction != 0, remaining > 0.05, speed > 1.2 else { return settleOnly }
        // 行き過ぎが端末 1 つ分の 1 割に満たない程度で済むよう、勢いを抑える。
        // initialVelocity は残りの距離に対する割合で渡す
        let velocity = min(speed, 1.5)
        return .interpolatingSpring(duration: 0.45, bounce: 0.15, initialVelocity: min(velocity / remaining, 6))
    }

    /// 回転の位置を `target` まで回して止め、手前に来た端末を選ぶ
    private func settle(at target: Double, animation: Animation = Self.spring) {
        withAnimation(animation) {
            rotation = target
        }
        let device = device(at: target)
        if device != selection {
            selection = device
        }
    }
}

/// 軌道の上の端末 1 つ。回転の位置 (`rotation`) をアニメーションさせ、楕円に沿って動かす
/// (位置だけをアニメーションさせると、手前と奥のあいだを直線で動いてしまうため)
private struct OrbitItem: View, Animatable {
    let device: AlertDevice
    let index: Int
    let count: Int
    var rotation: Double
    let radiusX: CGFloat
    let radiusY: CGFloat

    var animatableData: Double {
        get { rotation }
        set { rotation = newValue }
    }

    /// -count/2 〜 count/2 に収める
    static func wrapped(_ value: Double, count: Int) -> Double {
        let n = Double(count)
        return value - n * (value / n).rounded()
    }

    static func angle(index: Int, count: Int, rotation: Double) -> Double {
        wrapped(Double(index) - rotation, count: count) * 2 * .pi / Double(count)
    }

    /// 手前が 1、奥が -1
    static func depth(index: Int, count: Int, rotation: Double) -> Double {
        cos(angle(index: index, count: count, rotation: rotation))
    }

    var body: some View {
        let angle = Self.angle(index: index, count: count, rotation: rotation)
        let near = (cos(angle) + 1) / 2 // 手前が 1、奥が 0
        DeviceOrb(device: device, near: near)
            .scaleEffect(0.5 + 0.5 * near)
            .opacity(0.35 + 0.65 * near)
            .blur(radius: (1 - near) * 1.5)
            .rotation3DEffect(.radians(-sin(angle) * 0.7), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .offset(x: sin(angle) * radiusX, y: cos(angle) * radiusY)
    }
}

/// 端末のアイコンを入れたガラスの玉。手前に来るほど色と影を濃くする
private struct DeviceOrb: View {
    let device: AlertDevice
    let near: Double

    var body: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
            Circle()
                .fill(LinearGradient(colors: [Color.accentColor.opacity(0.28 * near), Color.accentColor.opacity(0.04 * near)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle()
                .strokeBorder(LinearGradient(colors: [Color.white.opacity(0.7), Color.white.opacity(0.05)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing),
                              lineWidth: 1)
            AlertDeviceIcon(device: device)
                .foregroundStyle(near > 0.5
                                 ? AnyShapeStyle(LinearGradient(colors: [Color.accentColor, Color.accentColor.opacity(0.65)],
                                                                startPoint: .top, endPoint: .bottom))
                                 : AnyShapeStyle(Color.secondary))
        }
        .frame(width: 92, height: 92)
        .shadow(color: Color.accentColor.opacity(0.35 * near * near), radius: 14 * near, y: 8 * near)
    }
}

/// 知らせる端末のアイコン。両方は iPhone と Watch を並べる
private struct AlertDeviceIcon: View {
    let device: AlertDevice

    var body: some View {
        switch device {
        case .iPhone:
            Image(systemName: "iphone")
                .font(.system(size: 40))
        case .watch:
            Image(systemName: "applewatch")
                .font(.system(size: 40))
        case .both:
            HStack(alignment: .bottom, spacing: 1) {
                Image(systemName: "iphone")
                    .font(.system(size: 34))
                Image(systemName: "applewatch")
                    .font(.system(size: 24))
            }
        }
    }
}
