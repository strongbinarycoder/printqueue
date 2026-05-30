import SwiftUI

/// Constrains content to a comfortable maximum width and centers it, so cards and forms don't
/// stretch edge-to-edge on a wide Mac or iPad window. No effect on a narrow iPhone (the content
/// is already narrower than the cap).
private struct ReadableWidth: ViewModifier {
    var max: CGFloat = 760

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: max)
            .frame(maxWidth: .infinity)  // center the capped content in the available space
    }
}

extension View {
    /// Caps content width for readable layout on large windows. See `ReadableWidth`.
    func readableWidth(_ max: CGFloat = 760) -> some View {
        modifier(ReadableWidth(max: max))
    }
}
