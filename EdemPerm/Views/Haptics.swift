import UIKit

enum Haptics {
    private static let selectionGen = UISelectionFeedbackGenerator()
    private static let softGen = UIImpactFeedbackGenerator(style: .soft)

    static func selection() {
        selectionGen.selectionChanged()
    }

    static func soft(_ intensity: CGFloat = 0.35) {
        softGen.impactOccurred(intensity: intensity)
    }
}
