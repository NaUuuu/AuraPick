import SwiftUI
import UIKit

enum Haptics {
    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func medium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func rigid() {
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
    }

    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

struct AmbientAuroraBackground: View {
    let theme: SchemeTheme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            if colorScheme == .dark {
                Color(red: 0.045, green: 0.055, blue: 0.095)
            } else {
                Color(red: 0.945, green: 0.960, blue: 0.988)
            }

            if #available(iOS 18.0, *) {
                meshLayer
            } else {
                fallbackOrbsLayer
            }
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.65), value: theme)
    }

    @available(iOS 18.0, *)
    private var meshLayer: some View {
        let isDark = colorScheme == .dark
        let baseA = isDark ? Color(red: 0.05, green: 0.06, blue: 0.11) : Color(red: 0.96, green: 0.97, blue: 0.995)
        let baseB = isDark ? Color(red: 0.07, green: 0.08, blue: 0.15) : Color(red: 0.92, green: 0.95, blue: 0.99)
        let tint1 = theme.primary.opacity(isDark ? 0.34 : 0.22)
        let tint2 = theme.secondary.opacity(isDark ? 0.26 : 0.20)
        let tint3 = theme.tertiary.opacity(isDark ? 0.24 : 0.18)

        return MeshGradient(
            width: 3,
            height: 3,
            points: [
                .init(0.0, 0.0), .init(0.5, 0.0), .init(1.0, 0.0),
                .init(0.0, 0.5), .init(0.52, 0.45), .init(1.0, 0.5),
                .init(0.0, 1.0), .init(0.5, 1.0), .init(1.0, 1.0)
            ],
            colors: [
                tint1, baseA, tint2,
                baseB, tint3, baseA,
                tint2, baseB, tint1
            ]
        )
        .opacity(isDark ? 0.92 : 0.88)
    }

    private var fallbackOrbsLayer: some View {
        let isDark = colorScheme == .dark
        return GeometryReader { geo in
            ZStack {
                Circle()
                    .fill(theme.primary.opacity(isDark ? 0.30 : 0.20))
                    .frame(width: geo.size.width * 0.95, height: geo.size.width * 0.95)
                    .blur(radius: 90)
                    .offset(x: -geo.size.width * 0.30, y: -geo.size.height * 0.28)

                Circle()
                    .fill(theme.secondary.opacity(isDark ? 0.24 : 0.18))
                    .frame(width: geo.size.width * 0.85, height: geo.size.width * 0.85)
                    .blur(radius: 95)
                    .offset(x: geo.size.width * 0.34, y: -geo.size.height * 0.05)

                Circle()
                    .fill(theme.tertiary.opacity(isDark ? 0.22 : 0.16))
                    .frame(width: geo.size.width * 0.90, height: geo.size.width * 0.90)
                    .blur(radius: 100)
                    .offset(x: 0, y: geo.size.height * 0.38)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct LiquidGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 26
    var tint: Color = .clear
    var interactive: Bool = false
    @Environment(\.colorScheme) private var colorScheme

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if interactive {
                content
                    .glassEffect(
                        .regular.tint(tint).interactive(),
                        in: .rect(cornerRadius: cornerRadius)
                    )
            } else {
                content
                    .glassEffect(
                        .regular.tint(tint),
                        in: .rect(cornerRadius: cornerRadius)
                    )
            }
        } else {
            fallbackGlass(content)
        }
        #else
        fallbackGlass(content)
        #endif
    }

    private func fallbackGlass(_ content: Content) -> some View {
        let isDark = colorScheme == .dark
        let topBorder: Color = isDark ? .white.opacity(0.28) : .white.opacity(0.92)
        let bottomBorder: Color = isDark ? .white.opacity(0.06) : .black.opacity(0.06)
        let shadowColor: Color = isDark ? .black.opacity(0.36) : Color(red: 0.12, green: 0.18, blue: 0.30).opacity(0.08)

        return content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(isDark ? .ultraThinMaterial : .regularMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        isDark ? Color.white.opacity(0.09) : Color.white.opacity(0.58),
                                        isDark ? Color.white.opacity(0.02) : Color.white.opacity(0.22)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(tint)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [topBorder, bottomBorder],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
            )
            .shadow(color: shadowColor, radius: 18, x: 0, y: 8)
    }
}

struct LiquidGlassCapsuleModifier: ViewModifier {
    var tint: Color = .clear
    var interactive: Bool = true
    @Environment(\.colorScheme) private var colorScheme

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if interactive {
                content
                    .glassEffect(.regular.tint(tint).interactive(), in: Capsule())
            } else {
                content
                    .glassEffect(.regular.tint(tint), in: Capsule())
            }
        } else {
            fallbackCapsule(content)
        }
        #else
        fallbackCapsule(content)
        #endif
    }

    private func fallbackCapsule(_ content: Content) -> some View {
        let isDark = colorScheme == .dark
        let topBorder: Color = isDark ? .white.opacity(0.30) : .white.opacity(0.95)
        let bottomBorder: Color = isDark ? .white.opacity(0.08) : .black.opacity(0.07)
        let ambientShadow: Color = isDark
            ? Color.black.opacity(0.20)
            : Color(red: 0.10, green: 0.16, blue: 0.28).opacity(0.055)
        let contactShadow: Color = isDark
            ? Color.black.opacity(0.12)
            : Color(red: 0.10, green: 0.16, blue: 0.28).opacity(0.025)

        return content
            .background(
                Capsule()
                    .fill(isDark ? .ultraThinMaterial : .regularMaterial)
                    .overlay(
                        Capsule()
                            .fill(isDark ? Color.white.opacity(0.06) : Color.white.opacity(0.45))
                    )
                    .overlay(
                        Capsule().fill(tint)
                    )
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: [topBorder, bottomBorder],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.85
                    )
            )
            .shadow(color: ambientShadow, radius: 8, x: 0, y: 3)
            .shadow(color: contactShadow, radius: 2, x: 0, y: 1)
    }
}

struct InnerGlassWellModifier: ViewModifier {
    var cornerRadius: CGFloat = 18
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let isDark = colorScheme == .dark
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(isDark ? Color.white.opacity(0.06) : Color.white.opacity(0.55))
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.05),
                        lineWidth: 0.75
                    )
            )
    }
}

struct TactileScaleButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.965

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

extension View {
    func liquidGlassCard(
        cornerRadius: CGFloat = 26,
        tint: Color = .clear,
        interactive: Bool = false
    ) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, tint: tint, interactive: interactive))
    }

    func liquidGlassCapsule(
        tint: Color = .clear,
        interactive: Bool = true
    ) -> some View {
        modifier(LiquidGlassCapsuleModifier(tint: tint, interactive: interactive))
    }

    func innerGlassWell(cornerRadius: CGFloat = 18) -> some View {
        modifier(InnerGlassWellModifier(cornerRadius: cornerRadius))
    }

    @ViewBuilder
    func adaptiveSheetRadius(_ radius: CGFloat = 32) -> some View {
        if #available(iOS 16.4, *) {
            self.presentationCornerRadius(radius)
        } else {
            self
        }
    }
}

struct AdaptiveGlassContainer<Content: View>: View {
    let spacing: CGFloat
    let content: () -> Content

    init(spacing: CGFloat = 8, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    @ViewBuilder
    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
        #else
        content()
        #endif
    }
}

@MainActor
struct SchemeReorderDropDelegate: DropDelegate {
    let targetID: UUID
    let store: PresetStore
    @Binding var draggingID: UUID?

    func dropEntered(info: DropInfo) {
        guard let sourceID = draggingID, sourceID != targetID else { return }
        Haptics.selection()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
            store.movePreset(fromID: sourceID, toID: targetID)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingID = nil
        return true
    }
}
