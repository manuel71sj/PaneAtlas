import SwiftUI

/// 지도 패널의 내용. 이번 단계는 머리줄만 있다.
struct MapView: View {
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
            Spacer()
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}
