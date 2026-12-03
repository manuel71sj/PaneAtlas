import SwiftUI

/// 지도 패널의 내용: 머리줄과 모니터 지도
struct MapView: View {
    let displays: [Displays.Display]
    /// 앞에서부터 쌓임 순서. 창을 옮기면 다시 읽는다
    @State var windows: [Windows.Window]
    let spaces: [Spaces.Space]
    /// 끌고 있는 창과 끈 거리·마우스 위치(지도 좌표)
    @State private var drag: (id: CGWindowID, translation: CGSize, location: CGPoint)?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("PaneAtlas").bold()
                Spacer()
                Text("Esc 닫기")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(.quaternary, in: Capsule())
            }
            .padding(.horizontal, 16)
            .frame(height: 40)
            Divider()
            GeometryReader { proxy in
                let transform = MapTransform(screens: displays.map(\.frame), in: proxy.size, padding: 32)
                ZStack(alignment: .topLeading) {
                    ForEach(displays, id: \.number) { display in
                        let rect = transform.map(display.frame)
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(.secondary, lineWidth: 1)
                            .frame(width: rect.width, height: rect.height)
                            .offset(x: rect.minX, y: rect.minY)
                    }
                    // 뒤에 있는 창부터 그려 앞 창이 위에 오게 한다. 끄는 창은 맨 위에 둔다
                    ForEach(windows.reversed()) { window in
                        let rect = transform.map(window.frame)
                        let moved = drag?.id == window.id ? drag!.translation : .zero
                        WindowBox(window: window)
                            .frame(width: rect.width, height: rect.height)
                            .offset(x: rect.minX + moved.width, y: rect.minY + moved.height)
                            .zIndex(drag?.id == window.id ? 1 : 0)
                            .gesture(
                                DragGesture(minimumDistance: 3, coordinateSpace: .named("map"))
                                    .onChanged { drag = (window.id, $0.translation, $0.location) }
                                    .onEnded { value in
                                        if let frame = target(window, value.translation, value.location, transform),
                                           let moved = Windows.move(window, to: frame),
                                           let index = windows.firstIndex(where: { $0.id == window.id }) {
                                            windows[index] = window.with(frame: moved)
                                        }
                                        drag = nil
                                    }
                            )
                    }
                    // 놓을 자리 미리보기
                    if let drag, let window = windows.first(where: { $0.id == drag.id }),
                       let frame = target(window, drag.translation, drag.location, transform) {
                        let rect = transform.map(frame)
                        RoundedRectangle(cornerRadius: 3)
                            .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                            .frame(width: rect.width, height: rect.height)
                            .offset(x: rect.minX, y: rect.minY)
                            .zIndex(2)
                            .allowsHitTesting(false)
                    }
                    // 이름표와 타일은 다른 모니터의 창 상자에 가리지 않게 맨 나중에 그린다
                    ForEach(displays, id: \.number) { display in
                        let rect = transform.map(display.frame)
                        Text("모니터 \(display.number) · \(display.name)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .offset(x: rect.minX, y: rect.minY - 18)
                        SpaceTiles(spaces: spaces.filter { $0.displayUUID == display.uuid })
                            .offset(x: rect.minX, y: rect.maxY + 6)
                    }
                }
                .coordinateSpace(name: "map")
            }
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    /// 마우스가 놓인 모니터와 띠로 정한 놓을 자리(전역 좌표). 모니터 밖이면 nil
    private func target(_ window: Windows.Window, _ translation: CGSize, _ location: CGPoint,
                        _ transform: MapTransform) -> CGRect? {
        guard let display = displays.first(where: { transform.map($0.frame).contains(location) }) else { return nil }
        let zone = Geometry.zone(of: location, in: transform.map(display.frame))
        let dropped = window.frame.offsetBy(dx: translation.width / transform.scale, dy: translation.height / transform.scale)
        return Geometry.dropFrame(zone: zone, window: dropped, visible: display.visibleFrame)
    }
}

/// 창 상자: 앱 아이콘 + 앱 이름, 창 제목(길면 말줄임)
struct WindowBox: View {
    let window: Windows.Window

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                if let icon = window.icon {
                    Image(nsImage: icon).resizable().frame(width: 14, height: 14)
                }
                Text(window.appName).font(.caption).bold()
            }
            Text(window.title).font(.caption2).foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .padding(4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.background.opacity(0.9), in: RoundedRectangle(cornerRadius: 3))
        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(.tertiary))
        .clipped()
    }
}

/// 모니터 아래의 Space 타일 줄. 누르면 지도를 닫고 그 Space로 전환한다.
struct SpaceTiles: View {
    let spaces: [Spaces.Space]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(spaces.enumerated()), id: \.element.id) { index, space in
                Button {
                    MapPanel.shared.close()
                    Spaces.switchTo(space)
                } label: {
                    tile(space, number: spaces[...index].filter { !$0.isFullScreen }.count)
                }
                .buttonStyle(.plain)
                .help(space.isFullScreen
                      ? space.fullScreenPID.flatMap { NSRunningApplication(processIdentifier: $0)?.localizedName } ?? ""
                      : "")
            }
        }
    }

    /// 현재 데스크탑은 채우고, 다른 데스크탑은 테두리만, 전체 화면은 보라색
    @ViewBuilder
    private func tile(_ space: Spaces.Space, number: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: 4)
        if space.isFullScreen {
            Text("전체 화면")
                .font(.caption)
                .frame(width: 64, height: 20)
                .background(Color.purple.opacity(space.isCurrent ? 0.5 : 0.15), in: shape)
                .overlay(shape.strokeBorder(.purple))
        } else if space.isCurrent {
            Text("\(number)")
                .font(.caption)
                .foregroundStyle(.background)
                .frame(width: 40, height: 20)
                .background(.primary, in: shape)
        } else {
            Text("\(number)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 40, height: 20)
                .overlay(shape.strokeBorder(.secondary))
        }
    }
}
