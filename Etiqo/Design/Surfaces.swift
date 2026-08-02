import SwiftUI

// Every iOS 26-only API the app uses lives behind a wrapper in this file, so no screen
// ever contains an `#available` check and the app still runs on iOS 18.

// MARK: - Glass

/// Floating controls above content — the only place Liquid Glass belongs.
/// Degrades to a material with a specular stroke on older systems.
struct GlassSurface: ViewModifier {
    var cornerRadius: CGFloat = CU.R.pill
    var tint: Color? = nil

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(glass, in: .rect(cornerRadius: cornerRadius))
        } else {
            content
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(
                            LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.06)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            lineWidth: 0.8
                        )
                )
                .shadow(color: .black.opacity(0.10), radius: 20, y: 10)
        }
    }

    @available(iOS 26.0, *)
    private var glass: Glass {
        if let tint { return Glass.regular.tint(tint.opacity(0.18)).interactive() }
        return Glass.regular.interactive()
    }
}

extension View {
    func cuGlass(cornerRadius: CGFloat = CU.R.pill, tint: Color? = nil) -> some View {
        modifier(GlassSurface(cornerRadius: cornerRadius, tint: tint))
    }

    /// Tab bar behaviour that only exists on iOS 26.
    @ViewBuilder
    func cuMinimizingTabBar() -> some View {
        if #available(iOS 26.0, *) {
            self.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }

    /// Zoom navigation transition, no-op on older systems.
    @ViewBuilder
    func cuZoomSource(id: String, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            self.matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }

    @ViewBuilder
    func cuZoomDestination(id: String, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            self.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            self
        }
    }

    /// Honours Reduce Motion without every call site having to read the environment.
    func cuAnimation<V: Equatable>(_ animation: Animation?, value: V) -> some View {
        modifier(MotionAwareAnimation(animation: animation, value: value))
    }
}

private struct MotionAwareAnimation<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let animation: Animation?
    let value: V

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? .easeInOut(duration: 0.15) : animation, value: value)
    }
}

// MARK: - Scroll-driven card entrance

/// Cards ease in as they scroll into view. Subtle by design — this should be felt, not noticed.
struct ScrollRevealModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.scrollTransition(.interactive, axis: .vertical) { view, phase in
                view
                    .opacity(phase.isIdentity ? 1 : 0.55)
                    .scaleEffect(phase.isIdentity ? 1 : 0.965)
            }
        }
    }
}

extension View {
    func cuScrollReveal() -> some View { modifier(ScrollRevealModifier()) }
}
