import CoreGraphics

/// 좌표 계산. 지도는 전역 왼쪽 위 원점(y가 아래로 커짐) 좌표로 그린다. AX와 CGWindowList가 이 좌표를 쓴다.
enum Geometry {
    /// NSScreen 좌표(주 모니터 왼쪽 아래 원점, y가 위로 커짐) ↔ 전역 왼쪽 위 원점 좌표. 같은 식이 양방향으로 쓰인다.
    static func flip(_ rect: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}

/// 모든 모니터를 지도 영역 안에 비율대로 맞추는 축척과 위치
struct MapTransform {
    let bounds: CGRect
    let scale: CGFloat
    let offset: CGPoint

    /// screens: 전역 왼쪽 위 원점 좌표의 모니터 프레임. size: 지도 영역 크기. padding: 가장자리 여백
    init(screens: [CGRect], in size: CGSize, padding: CGFloat) {
        bounds = screens.dropFirst().reduce(screens[0]) { $0.union($1) }
        scale = min((size.width - padding * 2) / bounds.width, (size.height - padding * 2) / bounds.height)
        offset = CGPoint(x: (size.width - bounds.width * scale) / 2, y: (size.height - bounds.height * scale) / 2)
    }

    /// 전역 좌표의 사각형을 지도 영역 좌표로
    func map(_ rect: CGRect) -> CGRect {
        CGRect(x: offset.x + (rect.minX - bounds.minX) * scale,
               y: offset.y + (rect.minY - bounds.minY) * scale,
               width: rect.width * scale,
               height: rect.height * scale)
    }
}
