import SwiftUI

/// The brand mark (DESIGN.md 1): a gold ring with a centred dot, one per hadith.
/// The open ring, without the dot, marks a placeholder only. Hidden from VoiceOver.
struct DaraMark: View {
    enum Size { case medium, small }
    var size: Size = .medium
    var isOpen = false

    var body: some View {
        let diameter = size == .medium ? MDHSize.daraMd : MDHSize.daraSm
        ZStack {
            Circle().strokeBorder(MDHColor.gold, lineWidth: size == .medium ? 2 : 1.5)
            if !isOpen {
                Circle().fill(MDHColor.gold).frame(width: diameter * 0.3, height: diameter * 0.3)
            }
        }
        .frame(width: diameter, height: diameter)
        .accessibilityHidden(true)
    }
}
