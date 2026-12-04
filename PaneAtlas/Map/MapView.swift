import SwiftUI

/// 지도에서 한 위치·크기 이동 기록. 앱이 켜져 있는 동안 메모리에만 둔다. 한 단계 = 옮긴 창들과 옮기기 전 프레임.
/// 다른 Space로 옮긴 것은 기록하지 않는다.
@MainActor
enum MoveHistory {
    static var steps: [[(window: Windows.Window, frame: CGRect)]] = []
}

/// 지도 패널의 내용: 머리줄과 모니터 지도
struct MapView: View {
    let displays: [Displays.Display]
    /// 앞에서부터 쌓임 순서. 창을 옮기면 다시 읽는다
    @State var windows: [Windows.Window]
    let spaces: [Spaces.Space]
    /// 끌고 있는 창과 끈 거리·마우스 위치(지도 좌표)
    @State private var drag: (id: CGWindowID, translation: CGSize, location: CGPoint)?
    /// 앱 줄에서 끌고 있는 앱과 마우스 위치(지도 좌표)
    @State private var appDrag: (pid: pid_t, location: CGPoint)?
    @State private var query = ""
    /// ⇧+클릭으로 고른 창. 고른 창 하나를 끌어 놓으면 함께 옮긴다
    @State private var selection = Set<CGWindowID>()
    /// 앱이 크기 변경을 거부해 실제 위치가 목표와 다를 때, 그 창이 있는 모니터의 UUID(2초 동안 표시)
    @State private var refusedDisplay: String?
    /// 표시할 때마다 올려, 앞선 타이머가 뒤 표시를 일찍 지우지 않게 한다
    @State private var refusedCount = 0
    /// 지도 아래 앱 줄의 높이
    private let appRowHeight: CGFloat = 44

    /// 현재 Space에 창이 있는 앱. 앞 창의 앱부터
    private var apps: [Windows.Window] {
        var seen = Set<pid_t>()
        return windows.filter { seen.insert($0.pid).inserted }
    }
    @FocusState private var searchFocused: Bool

    /// 앱 이름·창 제목에 검색어가 들어간 창. 앞에서부터 쌓임 순서
    private var matches: [Windows.Window] {
        guard !query.isEmpty else { return [] }
        return windows.filter { $0.appName.localizedCaseInsensitiveContains(query) || $0.title.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("PaneAtlas").bold()
                Spacer()
                TextField("창 검색 (입력하면 바로 찾기)", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 260)
                    .focused($searchFocused)
                    .onSubmit {
                        // Enter: 맞는 창 가운데 맨 앞 창을 앞으로 가져오고 지도를 닫는다
                        guard let window = matches.first else { return }
                        MapPanel.shared.close()
                        Windows.raise(window)
                    }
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
                let transform = MapTransform(screens: displays.map(\.frame),
                                             in: CGSize(width: proxy.size.width, height: proxy.size.height - appRowHeight),
                                             padding: 32)
                ZStack(alignment: .topLeading) {
                    ForEach(displays, id: \.number) { display in
                        let rect = transform.map(display.frame)
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(.secondary, lineWidth: 1)
                            .frame(width: rect.width, height: rect.height)
                            .contentShape(Rectangle())
                            .contextMenu {
                                Button("이 모니터의 창을 격자로 정리") { tile(display) }
                            }
                            .offset(x: rect.minX, y: rect.minY)
                    }
                    // 뒤에 있는 창부터 그려 앞 창이 위에 오게 한다. 끄는 창은 맨 위에 둔다
                    ForEach(windows.reversed()) { window in
                        let rect = transform.map(window.frame)
                        let moved = drag?.id == window.id ? drag!.translation : .zero
                        WindowBox(window: window,
                                  highlight: window.id == matches.first?.id ? .target
                                      : matches.contains { $0.id == window.id } ? .match : .none,
                                  selected: selection.contains(window.id))
                            .frame(width: rect.width, height: rect.height)
                            .offset(x: rect.minX + moved.width, y: rect.minY + moved.height)
                            .zIndex(drag?.id == window.id ? 1 : 0)
                            .contextMenu {
                                Button("이 자리를 \(window.appName) 규칙으로") { RuleStore.shared.set(from: window) }
                            }
                            .onTapGesture {
                                // ⇧+클릭은 고르기·풀기, 그냥 클릭은 선택을 비운다
                                if NSEvent.modifierFlags.contains(.shift) {
                                    if selection.remove(window.id) == nil { selection.insert(window.id) }
                                } else {
                                    selection.removeAll()
                                }
                            }
                            .gesture(
                                DragGesture(minimumDistance: 3, coordinateSpace: .named("map"))
                                    .onChanged { drag = (window.id, $0.translation, $0.location) }
                                    .onEnded { value in
                                        if let (display, space) = tileTarget(value.location, transform) {
                                            dropOnTile(window, display: display, space: space)
                                        } else if let frame = target(window, value.translation, value.location, transform),
                                           let moved = Windows.move(window, to: frame),
                                           let index = windows.firstIndex(where: { $0.id == window.id }) {
                                            var step: [(window: Windows.Window, frame: CGRect)] = []
                                            if moved != window.frame { step.append((window, window.frame)) }
                                            windows[index] = window.with(frame: moved)
                                            noteIfRefused(target: frame, actual: moved)
                                            // 고른 창을 끌었으면 나머지 고른 창도 놓은 모니터로(모니터 안 상대 위치 유지)
                                            if selection.contains(window.id),
                                               let display = displays.first(where: { transform.map($0.frame).contains(value.location) }) {
                                                step += carrySelection(except: window.id, to: display)
                                            }
                                            if !step.isEmpty { MoveHistory.steps.append(step) }
                                        }
                                        drag = nil
                                    }
                            )
                    }
                    // 놓을 자리 미리보기. 데스크탑 타일 위에서는 타일을 강조한다
                    if let drag, tileTarget(drag.location, transform) == nil,
                       let window = windows.first(where: { $0.id == drag.id }),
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
                        if refusedDisplay == display.uuid {
                            Text("크기 변경 거부됨 · 실제 위치 반영")
                                .font(.caption)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(.orange.opacity(0.9), in: Capsule())
                                .frame(width: rect.width)
                                .offset(x: rect.minX, y: rect.minY + 8)
                                .zIndex(5)
                        }
                        SpaceTiles(spaces: spaces.filter { $0.displayUUID == display.uuid },
                                   dropTarget: drag.flatMap { tileTarget($0.location, transform)?.space.id })
                            .offset(x: rect.minX, y: rect.maxY + 6)
                    }
                    // 앱 줄: 앱을 끌어 모니터에 놓으면 그 앱의 창을 그 모니터로 모은다
                    HStack(spacing: 10) {
                        Text("실행 중인 앱").font(.caption).foregroundStyle(.secondary)
                        ForEach(apps) { app in
                            HStack(spacing: 4) {
                                if let icon = app.icon {
                                    Image(nsImage: icon).resizable().frame(width: 20, height: 20)
                                }
                                Text(app.appName).font(.caption)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
                            .gesture(
                                DragGesture(minimumDistance: 3, coordinateSpace: .named("map"))
                                    .onChanged { appDrag = (app.pid, $0.location) }
                                    .onEnded { value in
                                        if let display = displays.first(where: { transform.map($0.frame).contains(value.location) }) {
                                            gather(pid: app.pid, to: display)
                                        }
                                        appDrag = nil
                                    }
                            )
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(width: proxy.size.width, height: appRowHeight, alignment: .leading)
                    .offset(y: proxy.size.height - appRowHeight)
                    // 앱을 끄는 동안: 놓을 모니터 강조와 끄는 앱 아이콘
                    if let appDrag, let app = apps.first(where: { $0.pid == appDrag.pid }) {
                        if let display = displays.first(where: { transform.map($0.frame).contains(appDrag.location) }) {
                            let rect = transform.map(display.frame)
                            RoundedRectangle(cornerRadius: 4)
                                .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                                .overlay(Text("\(app.appName) 창을 여기로 모음").font(.caption).bold())
                                .frame(width: rect.width, height: rect.height)
                                .offset(x: rect.minX, y: rect.minY)
                                .zIndex(3)
                                .allowsHitTesting(false)
                        }
                        if let icon = app.icon {
                            Image(nsImage: icon).resizable().frame(width: 28, height: 28)
                                .offset(x: appDrag.location.x - 14, y: appDrag.location.y - 14)
                                .zIndex(4)
                                .allowsHitTesting(false)
                        }
                    }
                }
                .coordinateSpace(name: "map")
            }
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .onAppear {
            searchFocused = true
            MapPanel.shared.focusSearch = { searchFocused = true }
            MapPanel.shared.undo = undo
        }
    }

    /// 그 앱의 현재 Space 창 가운데 다른 모니터에 있는 창을 이 모니터로 모은다. 모니터 안 상대 위치를 유지한다
    private func gather(pid: pid_t, to display: Displays.Display) {
        var step: [(window: Windows.Window, frame: CGRect)] = []
        defer { if !step.isEmpty { MoveHistory.steps.append(step) } }
        for window in windows where window.pid == pid {
            let center = CGPoint(x: window.frame.midX, y: window.frame.midY)
            guard !display.frame.contains(center) else { continue }
            let source = displays.first { $0.frame.contains(center) }
            let frame = Geometry.gatherFrame(window.frame, sourceOrigin: source?.visibleFrame.origin ?? window.frame.origin,
                                             visible: display.visibleFrame)
            if let moved = Windows.move(window, to: frame), let index = windows.firstIndex(where: { $0.id == window.id }) {
                if moved != window.frame { step.append((window, window.frame)) }
                windows[index] = window.with(frame: moved)
                noteIfRefused(target: frame, actual: moved)
            }
        }
    }

    /// 옮긴 뒤 실제 프레임이 목표와 1pt 넘게 다르면(앱이 크기 변경을 거부) 그 모니터에 2초 동안 표시한다
    private func noteIfRefused(target: CGRect, actual: CGRect) {
        let differs = abs(target.minX - actual.minX) > 1 || abs(target.minY - actual.minY) > 1
            || abs(target.width - actual.width) > 1 || abs(target.height - actual.height) > 1
        guard differs, let display = displays.first(where: { $0.frame.contains(CGPoint(x: actual.midX, y: actual.midY)) }) else { return }
        refusedDisplay = display.uuid
        refusedCount += 1
        let count = refusedCount
        Task {
            try? await Task.sleep(for: .seconds(2))
            if refusedCount == count { refusedDisplay = nil }
        }
    }

    /// 고른 창 가운데 except가 아닌 창을 이 모니터로 옮긴다. 이미 그 모니터에 있으면 그대로. 되돌리기 기록을 돌려준다
    private func carrySelection(except id: CGWindowID, to display: Displays.Display) -> [(window: Windows.Window, frame: CGRect)] {
        var step: [(window: Windows.Window, frame: CGRect)] = []
        for window in windows where selection.contains(window.id) && window.id != id {
            let center = CGPoint(x: window.frame.midX, y: window.frame.midY)
            guard !display.frame.contains(center) else { continue }
            let source = displays.first { $0.frame.contains(center) }
            let frame = Geometry.gatherFrame(window.frame, sourceOrigin: source?.visibleFrame.origin ?? window.frame.origin,
                                             visible: display.visibleFrame)
            if let moved = Windows.move(window, to: frame), let index = windows.firstIndex(where: { $0.id == window.id }) {
                if moved != window.frame { step.append((window, window.frame)) }
                windows[index] = window.with(frame: moved)
                noteIfRefused(target: frame, actual: moved)
            }
        }
        return step
    }

    /// 이 모니터의 창을 격자로 정리하고 ⌘Z 한 단계로 기록한다. 옮긴 직후 CGWindowList는 늦으므로 AX 프레임으로 지도를 고친다
    private func tile(_ display: Displays.Display) {
        let result = Tiling.tile(display)
        guard !result.isEmpty else { return }
        MoveHistory.steps.append(result.map { ($0.window, $0.window.frame) })
        for (window, moved) in result {
            if let index = windows.firstIndex(where: { $0.id == window.id }) {
                windows[index] = window.with(frame: moved)
            }
        }
    }

    /// ⌘Z: 마지막 이동 단계를 옮기기 전 프레임으로 되돌린다. 검색 칸에 글자가 있으면 글자 되돌리기에 맡긴다(false)
    private func undo() -> Bool {
        guard query.isEmpty else { return false }
        guard let step = MoveHistory.steps.popLast() else { return true }
        for (window, frame) in step {
            if let moved = Windows.move(window, to: frame), let index = windows.firstIndex(where: { $0.id == window.id }) {
                windows[index] = windows[index].with(frame: moved)
                noteIfRefused(target: frame, actual: moved)
            }
        }
        return true
    }

    /// 마우스 아래의 데스크탑 타일(전체 화면 타일은 놓을 곳이 아님)
    private func tileTarget(_ location: CGPoint, _ transform: MapTransform) -> (display: Displays.Display, space: Spaces.Space)? {
        for display in displays {
            let displaySpaces = spaces.filter { $0.displayUUID == display.uuid }
            let frames = Geometry.tileFrames(below: transform.map(display.frame), fullScreen: displaySpaces.map(\.isFullScreen))
            if let index = frames.firstIndex(where: { $0.contains(location) }), !displaySpaces[index].isFullScreen {
                return (display, displaySpaces[index])
            }
        }
        return nil
    }

    /// 데스크탑 타일에 놓기: 다른 모니터의 창이면 AX로 그 모니터에 먼저 옮기고, 지도를 닫은 뒤
    /// 목표가 그 모니터의 현재 데스크탑이 아니면 창을 앞으로 올리고 제목 막대를 붙잡은 채 전환한다.
    private func dropOnTile(_ window: Windows.Window, display: Displays.Display, space: Spaces.Space) {
        MapPanel.shared.close()
        Task {
            var frame = window.frame
            if !display.frame.contains(CGPoint(x: frame.midX, y: frame.midY)) {
                let onDisplay = Geometry.dropFrame(zone: .free, window: CGRect(origin: display.visibleFrame.origin, size: frame.size),
                                                   visible: display.visibleFrame)
                guard let moved = Windows.move(window, to: onDisplay) else { return }
                // 그 모니터의 현재 데스크탑이면 위치 이동이므로 되돌리기 기록에 넣는다
                if space.isCurrent && moved != window.frame { MoveHistory.steps.append([(window, window.frame)]) }
                frame = moved
                try? await Task.sleep(for: .milliseconds(300))
            }
            if !space.isCurrent {
                // 제목 막대가 다른 창에 가려져 있으면 그 창이 잡히므로 먼저 앞으로 올린다
                Windows.raise(window)
                try? await Task.sleep(for: .milliseconds(300))
                await Spaces.carry(windowFrame: frame, to: space)
            }
        }
    }

    /// 마우스가 놓인 모니터와 띠로 정한 놓을 자리(전역 좌표). 모니터 밖이면 nil
    private func target(_ window: Windows.Window, _ translation: CGSize, _ location: CGPoint,
                        _ transform: MapTransform) -> CGRect? {
        guard let display = displays.first(where: { transform.map($0.frame).contains(location) }) else { return nil }
        let monitor = transform.map(display.frame)
        let zone = Geometry.zone(of: location, in: monitor)
        // 띠 안쪽은 격자가 설정된 모니터면 마우스 아래 칸
        let grid = Grid.of(display.uuid)
        if zone == .free && (grid.columns > 1 || grid.rows > 1) {
            return Geometry.gridCell(at: location, in: monitor, columns: grid.columns, rows: grid.rows, visible: display.visibleFrame)
        }
        // 좌·우 띠: ⇧ 누른 채면 2/3, ⌥면 1/3
        let modifiers = NSEvent.modifierFlags
        let fraction: CGFloat = modifiers.contains(.shift) ? 2 / 3 : modifiers.contains(.option) ? 1 / 3 : 1 / 2
        let dropped = window.frame.offsetBy(dx: translation.width / transform.scale, dy: translation.height / transform.scale)
        return Geometry.dropFrame(zone: zone, sideFraction: fraction, window: dropped, visible: display.visibleFrame)
    }
}

/// 창 상자: 앱 아이콘 + 앱 이름, 창 제목(길면 말줄임)
struct WindowBox: View {
    enum Highlight { case none, match, target }

    let window: Windows.Window
    /// 검색에 맞으면 강조 고리, Enter로 가져올 창은 더 진하게
    let highlight: Highlight
    /// ⇧+클릭으로 고른 창
    let selected: Bool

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
        .overlay {
            if selected {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.accentColor.opacity(0.15))
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor).padding(3)
                    }
            }
        }
        .overlay {
            if highlight != .none {
                RoundedRectangle(cornerRadius: 3)
                    .strokeBorder(Color.accentColor.opacity(highlight == .target ? 1 : 0.5), lineWidth: highlight == .target ? 3 : 2)
            }
        }
        .clipped()
    }
}

/// 모니터 아래의 Space 타일 줄. 누르면 지도를 닫고 그 Space로 전환한다.
struct SpaceTiles: View {
    let spaces: [Spaces.Space]
    /// 창을 끌어 이 타일 위에 있으면 그 Space id
    let dropTarget: Int?

    var body: some View {
        HStack(spacing: Geometry.tileSpacing) {
            ForEach(Array(spaces.enumerated()), id: \.element.id) { index, space in
                Button {
                    MapPanel.shared.close()
                    Spaces.switchTo(space)
                } label: {
                    tile(space, number: spaces[...index].filter { !$0.isFullScreen }.count)
                        .overlay {
                            if dropTarget == space.id {
                                RoundedRectangle(cornerRadius: 4)
                                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                                    .padding(-3)
                            }
                        }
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
                .frame(width: Geometry.tileWidth(fullScreen: true), height: 20)
                .background(Color.purple.opacity(space.isCurrent ? 0.5 : 0.15), in: shape)
                .overlay(shape.strokeBorder(.purple))
        } else if space.isCurrent {
            Text("\(number)")
                .font(.caption)
                .foregroundStyle(.background)
                .frame(width: Geometry.tileWidth(fullScreen: false), height: 20)
                .background(.primary, in: shape)
        } else {
            Text("\(number)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: Geometry.tileWidth(fullScreen: false), height: 20)
                .overlay(shape.strokeBorder(.secondary))
        }
    }
}
