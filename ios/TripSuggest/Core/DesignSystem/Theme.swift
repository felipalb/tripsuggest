import SwiftUI

/// Design tokens — single source for spacing, radii, and semantic colors.
/// Views never hard-code raw values (harness rule: design through tokens).
enum Theme {
    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
    }

    enum Radius {
        static let card: CGFloat = 16
        static let chip: CGFloat = 20
        static let badge: CGFloat = 8
    }

    enum Colors {
        static let accent = Color.accentColor
        static let cardBackground = Color(.secondarySystemGroupedBackground)
        static let screenBackground = Color(.systemGroupedBackground)
        static let subtleText = Color.secondary
        static let onDeviceBadge = Color.green
        static let cloudBadge = Color.blue
    }
}
