import SwiftUI

/// Development-only specimens of the frame's design system and blocks, split to stay below ImageRenderer's maximum image height.
struct ComponentGalleryContent: View {
    /// `designSystem` is the Tokens + base specimen (RB-S1), on its own so its shot sits beside the mock's page; `frameBlocks`
    /// and `frameOverlays` are the blocks in every state (RB-S4).
    enum Part { case all, designSystem, frameBlocks, frameOverlays }
    var part: Part = .all

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if part == .all || part == .designSystem {
                section("Tokens + base") { DesignSystemSpecimen() }
            }
            if part == .all || part == .frameBlocks { section("Blocks") { FrameBlockSpecimens() } }
            if part == .all || part == .frameOverlays { section("Feedback and overlays") { FrameOverlaySpecimens() } }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: SpaceRole.step12) {
            Text(title)
                .typeRole(.pageTitle)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, SpaceRole.step24)
            content()
        }
        .padding(.horizontal, SpaceRole.step24)
    }
}

/// The gallery as a window (`SPACEVIBE_GALLERY=1`): the same specimens, scrolling, in the frame's look.
struct ComponentGalleryWindow: View {
    var body: some View {
        ScrollView { ComponentGalleryContent() }
            .frameLookRoot()
            .ignoresSafeArea()
    }
}
