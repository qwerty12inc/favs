import SwiftUI

/// On iPad the app runs in a window whose close / minimise buttons float over the top left corner.
/// The system bar moves its items out of their way; screens that hide the bar have to do it themselves.
/// The space is read from the window's own layout, so it is zero on iPhone.
extension View {
    /// Reports how far below the safe area the window buttons reach; 0 where there are none.
    func onWindowControlsHeight(_ action: @escaping (CGFloat) -> Void) -> some View {
        background {
            if #available(iOS 26.0, *) {
                Color.clear.onGeometryChange(for: CGFloat.self) { proxy in
                    // The corner is measured from the top of the window, the safe area is already kept free.
                    max(proxy.containerCornerInsets.topLeading.height - proxy.safeAreaInsets.top, 0)
                } action: { action($0) }
            }
        }
    }

    /// For a scroll view: its content starts below the window buttons and still scrolls under them.
    func scrollContentClearsWindowControls() -> some View { modifier(ScrollContentClearance()) }

    /// For a floating header: keeps it below the window buttons.
    func clearsWindowControls() -> some View { modifier(HeaderClearance()) }
}

private struct ScrollContentClearance: ViewModifier {
    @State private var height: CGFloat = 0

    func body(content: Content) -> some View {
        content.safeAreaPadding(.top, height).onWindowControlsHeight { height = $0 }
    }
}

private struct HeaderClearance: ViewModifier {
    @State private var height: CGFloat = 0

    func body(content: Content) -> some View {
        content.padding(.top, height).onWindowControlsHeight { height = $0 }
    }
}
