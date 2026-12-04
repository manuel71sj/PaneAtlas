import CoreGraphics

/// 좌표 계산. 지도는 전역 왼쪽 위 원점(y가 아래로 커짐) 좌표로 그린다. AX와 CGWindowList가 이 좌표를 쓴다.
enum Geometry {
    /// NSScreen 좌표(주 모니터 왼쪽 아래 원점, y가 위로 커짐) ↔ 전역 왼쪽 위 원점 좌표. 같은 식이 양방향으로 쓰인다.
    static func flip(_ rect: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    /// 격자 칸. point가 지도 모니터(monitor) 안에서 놓인 칸을 visible(전역 좌표)에서 같은 칸으로 돌려준다
    static func gridCell(at point: CGPoint, in monitor: CGRect, columns: Int, rows: Int, visible: CGRect) -> CGRect {
        let column = min(max(Int((point.x - monitor.minX) / monitor.width * CGFloat(columns)), 0), columns - 1)
        let row = min(max(Int((point.y - monitor.minY) / monitor.height * CGFloat(rows)), 0), rows - 1)
        let width = visible.width / CGFloat(columns)
        let height = visible.height / CGFloat(rows)
        return CGRect(x: visible.minX + CGFloat(column) * width, y: visible.minY + CGFloat(row) * height,
                      width: width, height: height)
    }

    /// 타일링 격자. 창 개수로 열·행을 정해(2개 2×1, 3~4개 2×2, 5~6개 3×2 …) 위→아래, 왼→오른쪽 칸을 돌려준다
    static func tilingFrames(count: Int, visible: CGRect) -> [CGRect] {
        guard count > 0 else { return [] }
        let columns = Int(ceil(sqrt(Double(count))))
        let rows = Int(ceil(Double(count) / Double(columns)))
        let width = visible.width / CGFloat(columns)
        let height = visible.height / CGFloat(rows)
        return (0..<count).map { index in
            CGRect(x: visible.minX + CGFloat(index % columns) * width, y: visible.minY + CGFloat(index / columns) * height,
                   width: width, height: height)
        }
    }

    /// Space 타일 크기와 간격(그림 2). 데스크탑 40×20, 전체 화면 64×20, 간격 6, 모니터 아래 6pt
    static let tileSpacing: CGFloat = 6
    static func tileWidth(fullScreen: Bool) -> CGFloat { fullScreen ? 64 : 40 }

    /// 지도 모니터 아래 Space 타일들의 사각형. 그리기(SpaceTiles)와 놓기 판정이 같은 값을 쓴다
    static func tileFrames(below monitor: CGRect, fullScreen: [Bool]) -> [CGRect] {
        var x = monitor.minX
        return fullScreen.map { isFullScreen in
            let frame = CGRect(x: x, y: monitor.maxY + 6, width: tileWidth(fullScreen: isFullScreen), height: 20)
            x = frame.maxX + tileSpacing
            return frame
        }
    }

    /// 앱 창 가져오기: 원래 모니터(sourceOrigin=그 visibleFrame 왼쪽 위)에서 떨어진 만큼 새 모니터에서도 떨어뜨린다.
    /// 모니터보다 크거나 밖으로 나가면 모니터 안으로 맞춘다. 모두 전역 왼쪽 위 원점 좌표
    static func gatherFrame(_ window: CGRect, sourceOrigin: CGPoint, visible: CGRect) -> CGRect {
        let width = min(window.width, visible.width)
        let height = min(window.height, visible.height)
        let x = min(visible.minX + (window.minX - sourceOrigin.x), visible.maxX - width)
        let y = min(visible.minY + (window.minY - sourceOrigin.y), visible.maxY - height)
        return CGRect(x: max(x, visible.minX), y: max(y, visible.minY), width: width, height: height)
    }

    /// 창을 놓은 곳이 지도 모니터의 어느 띠인지. 띠 폭은 지도에서 12pt(써 보고 정함).
    /// 좌·우 띠의 위·아래 1/4 구간은 그 모서리다.
    enum DropZone { case left, right, top, topLeft, topRight, bottomLeft, bottomRight, free }

    static func zone(of point: CGPoint, in monitor: CGRect) -> DropZone {
        let band: CGFloat = 12
        let isLeft = point.x < monitor.minX + band
        if isLeft || point.x > monitor.maxX - band {
            if point.y < monitor.minY + monitor.height / 4 { return isLeft ? .topLeft : .topRight }
            if point.y > monitor.maxY - monitor.height / 4 { return isLeft ? .bottomLeft : .bottomRight }
            return isLeft ? .left : .right
        }
        if point.y < monitor.minY + band { return .top }
        return .free
    }

    /// 놓을 자리. visible: 모니터의 visibleFrame, window: 놓은 자리의 창 프레임(둘 다 전역 왼쪽 위 원점)
    /// 왼쪽·오른쪽 띠는 visible 폭의 sideFraction(1/2·1/3·2/3), 모서리는 1/4, 위쪽 띠는 전체,
    /// 그 밖은 놓은 자리이고 창이 더 크면 모니터에 맞춘다.
    static func dropFrame(zone: DropZone, sideFraction: CGFloat = 0.5, window: CGRect, visible: CGRect) -> CGRect {
        let halfWidth = visible.width / 2
        let halfHeight = visible.height / 2
        switch zone {
        case .left:
            return CGRect(x: visible.minX, y: visible.minY, width: visible.width * sideFraction, height: visible.height)
        case .right:
            return CGRect(x: visible.maxX - visible.width * sideFraction, y: visible.minY,
                          width: visible.width * sideFraction, height: visible.height)
        case .topLeft:
            return CGRect(x: visible.minX, y: visible.minY, width: halfWidth, height: halfHeight)
        case .topRight:
            return CGRect(x: visible.midX, y: visible.minY, width: halfWidth, height: halfHeight)
        case .bottomLeft:
            return CGRect(x: visible.minX, y: visible.midY, width: halfWidth, height: halfHeight)
        case .bottomRight:
            return CGRect(x: visible.midX, y: visible.midY, width: halfWidth, height: halfHeight)
        case .top:
            return visible
        case .free:
            var frame = window
            if frame.width > visible.width {
                frame.origin.x = visible.minX
                frame.size.width = visible.width
            }
            if frame.height > visible.height {
                frame.origin.y = visible.minY
                frame.size.height = visible.height
            }
            return frame
        }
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
