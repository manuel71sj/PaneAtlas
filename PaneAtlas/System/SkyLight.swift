import ApplicationServices

// 비공개 함수는 이 파일에만 선언한다. macOS 업데이트로 깨지면 이 파일만 본다.

/// AX 창 요소에 대응하는 CGWindowID를 얻는다.
@_silgen_name("_AXUIElementGetWindow")
func _AXUIElementGetWindow(_ element: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError
