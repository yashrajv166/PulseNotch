import SwiftUI

/// Authentic pure-black Dynamic Island / MacBook notch silhouette.
/// When `topCornerRadius > 0`, top corners flare outward smoothly into the
/// menu bar edge (concave ears) like Apple's physical notch. When `usesPillCorners`
/// is true (non-notched displays when collapsed), it draws a capsule pill.
struct NotchShape: Shape {
    var topCornerRadius: CGFloat
    var bottomCornerRadius: CGFloat
    var usesPillCorners: Bool

    init(
        topCornerRadius: CGFloat = 10,
        bottomCornerRadius: CGFloat = 18,
        usesPillCorners: Bool = false
    ) {
        self.topCornerRadius = topCornerRadius
        self.bottomCornerRadius = bottomCornerRadius
        self.usesPillCorners = usesPillCorners
    }

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topCornerRadius, bottomCornerRadius) }
        set {
            topCornerRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        if usesPillCorners {
            let radius = min(bottomCornerRadius, min(rect.width, rect.height) / 2)
            return RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: rect)
        }

        let topR = max(0, min(topCornerRadius, rect.width / 4, rect.height / 2))
        let botR = max(0, min(bottomCornerRadius, (rect.width - 2 * topR) / 2, rect.height - topR))

        var path = Path()

        // Start at far top-left (outer edge of concave ear)
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))

        // Concave curve curving down into the left vertical wall
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + topR, y: rect.minY + topR),
            control: CGPoint(x: rect.minX + topR, y: rect.minY)
        )

        // Left vertical edge down to bottom-left curve
        path.addLine(to: CGPoint(x: rect.minX + topR, y: rect.maxY - botR))

        // Smooth bottom-left convex corner
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + topR + botR, y: rect.maxY),
            control: CGPoint(x: rect.minX + topR, y: rect.maxY)
        )

        // Bottom horizontal edge
        path.addLine(to: CGPoint(x: rect.maxX - topR - botR, y: rect.maxY))

        // Smooth bottom-right convex corner
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - topR, y: rect.maxY - botR),
            control: CGPoint(x: rect.maxX - topR, y: rect.maxY)
        )

        // Right vertical edge up to concave ear
        path.addLine(to: CGPoint(x: rect.maxX - topR, y: rect.minY + topR))

        // Concave curve flaring out to far top-right
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.maxX - topR, y: rect.minY)
        )

        // Close across the top edge
        path.closeSubpath()
        return path
    }
}
