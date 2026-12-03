import SwiftUI

/// 지도 패널의 내용: 머리줄과 모니터 지도
struct MapView: View {
    let displays: [Displays.Display]
    /// 앞에서부터 쌓임 순서
    let windows: [Windows.Window]
    let spaces: [Spaces.Space]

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
                    // 뒤에 있는 창부터 그려 앞 창이 위에 오게 한다
                    ForEach(windows.reversed()) { window in
                        let rect = transform.map(window.frame)
                        WindowBox(window: window)
                            .frame(width: rect.width, height: rect.height)
                            .offset(x: rect.minX, y: rect.minY)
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
            }
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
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
