import SwiftUI

/// Unified Liquid Glass segmented control matching the bottom tab bar.
struct GlassSegmentedControl<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String

    @Namespace private var pillNamespace

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.self) { option in
                segment(option)
            }
        }
        .padding(5)
        .liquidGlassCapsule()
    }

    private func segment(_ option: Option) -> some View {
        let isSelected = option == selection
        return Button {
            guard option != selection else { return }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                selection = option
            }
        } label: {
            Text(title(option))
                .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.75))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(Color.black.opacity(0.38))
                            .matchedGeometryEffect(id: "GLASS_SEGMENT_PILL", in: pillNamespace)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(SpringPressButtonStyle(scale: 0.94))
    }
}
