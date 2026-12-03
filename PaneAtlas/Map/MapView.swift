import SwiftUI

/// 지도 패널의 내용: 머리줄과 모니터 지도
struct MapView: View {
    let displays: [Displays.Display]
    /// 앞에서부터 쌓임 순서
    let windows: [Windows.Window]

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
                        Text("모니터 \(display.number) · \(display.name)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .offset(x: rect.minX, y: rect.minY - 18)
                    }
                    // 뒤에 있는 창부터 그려 앞 창이 위에 오게 한다
                    ForEach(windows.reversed()) { window in
                        let rect = transform.map(window.frame)
                        WindowBox(window: window)
                            .frame(width: rect.width, height: rect.height)
                            .offset(x: rect.minX, y: rect.minY)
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
