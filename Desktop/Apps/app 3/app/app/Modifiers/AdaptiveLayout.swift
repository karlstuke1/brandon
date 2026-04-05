import SwiftUI

struct AdaptivePadding: ViewModifier {
    @Environment(\.horizontalSizeClass) private var hSize

    func body(content: Content) -> some View {
        // Extra horizontal breathing room on iPad
        let inset = hSize == .regular ? 80.0 : 16.0
        content
            .padding(.horizontal, inset)
    }
}

extension View {
    /// Adds wider horizontal insets on iPad/regular width, compact on phones.
    /// Renamed to avoid overload ambiguity with DesignSystemV2.adaptivePadding(_:,_:).
    func responsiveInsets() -> some View { modifier(AdaptivePadding()) }
} 