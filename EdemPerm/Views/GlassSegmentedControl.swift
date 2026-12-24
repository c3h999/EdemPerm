import SwiftUI

/// Unified iOS 26 Liquid Glass capsule bar with magnified sliding glass lens on tap & drag.
struct LiquidGlassPillBar<Item: Hashable, ItemLabel: View>: View {
    let items: [Item]
    @Binding var selection: Item
    var height: CGFloat = 50
    var onSelect: ((Item) -> Void)? = nil
    @ViewBuilder let label: (Item, Bool) -> ItemLabel

    @State private var lensX: CGFloat? = nil
    @State private var isLensActive: Bool = false
    @State private var isDragging: Bool = false
    @State private var lastDragIndex: Int? = nil
    @State private var settleWorkItem: DispatchWorkItem? = nil

    private let inset: CGFloat = 5

    var body: some View {
        GeometryReader { proxy in
            let totalWidth = max(proxy.size.width, 1)
            let count = max(items.count, 1)
            let innerWidth = max(totalWidth - inset * 2, 1)
            let segmentWidth = innerWidth / CGFloat(count)
            let pillHeight = max(height - inset * 2, 10)
            let selectedIndex = items.firstIndex(of: selection) ?? 0
            let defaultCenterX = inset + segmentWidth * (CGFloat(selectedIndex) + 0.5)
            let currentCenterX = lensX ?? defaultCenterX

            ZStack(alignment: .leading) {
                // Sliding translucent pill that magnifies into a clear Liquid Glass lens during transitions/drag
                lensPill
                    .frame(width: segmentWidth, height: pillHeight)
                    .scaleEffect(x: isLensActive ? 1.14 : 1.0, y: isLensActive ? 1.32 : 1.0)
                    .position(x: currentCenterX, y: height / 2)
                    .animation(.spring(response: 0.38, dampingFraction: 0.74), value: selectedIndex)
                    .animation(.spring(response: 0.30, dampingFraction: 0.68), value: isLensActive)
                    .allowsHitTesting(false)

                HStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                        let isSelected = (idx == selectedIndex)
                        label(item, isSelected)
                            .frame(width: segmentWidth, height: pillHeight)
                            .contentShape(Rectangle())
                            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
                            .accessibilityAction {
                                selectIndex(idx, emitHaptic: true)
                            }
                    }
                }
                .padding(.horizontal, inset)
                .frame(width: totalWidth, height: height)
                .allowsHitTesting(false)
            }
            .frame(width: totalWidth, height: height)
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        settleWorkItem?.cancel()
                        settleWorkItem = nil

                        if !isLensActive {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.68)) {
                                isLensActive = true
                            }
                        }

                        let dist = hypot(value.translation.width, value.translation.height)
                        if dist > 6 || isDragging {
                            isDragging = true
                            let clamped = clampedCenterX(value.location.x, segmentWidth: segmentWidth, totalWidth: totalWidth)
                            withAnimation(.interactiveSpring(response: 0.18, dampingFraction: 0.86)) {
                                lensX = clamped
                            }
                            let idx = segmentIndex(for: clamped, segmentWidth: segmentWidth)
                            if idx != lastDragIndex {
                                lastDragIndex = idx
                                Haptics.selection()
                            }
                        }
                    }
                    .onEnded { value in
                        let wasDragging = isDragging
                        let targetIdx: Int
                        if wasDragging, let lx = lensX {
                            targetIdx = segmentIndex(for: lx, segmentWidth: segmentWidth)
                        } else {
                            targetIdx = segmentIndex(for: value.startLocation.x, segmentWidth: segmentWidth)
                        }

                        let alreadyTickedThisIndex = wasDragging && (lastDragIndex == targetIdx)
                        isDragging = false
                        lastDragIndex = nil

                        selectIndex(targetIdx, emitHaptic: !alreadyTickedThisIndex)

                        let work = DispatchWorkItem {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.68)) {
                                isLensActive = false
                            }
                        }
                        settleWorkItem = work
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22, execute: work)
                    }
            )
        }
        .frame(height: height)
        .liquidGlassCapsule()
        .accessibilityElement(children: .contain)
    }

    private var lensPill: some View {
        Capsule()
            .fill(Color.white.opacity(isLensActive ? 0.07 : 0.16))
            .background {
                if isLensActive {
                    if #available(iOS 26.0, *) {
                        Capsule()
                            .fill(.clear)
                            .glassEffect(.clear, in: .capsule)
                            .allowsHitTesting(false)
                    }
                }
            }
            .overlay(
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                .white.opacity(isLensActive ? 0.55 : 0.10),
                                .white.opacity(0.04)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: isLensActive ? 1.1 : 0.6
                    )
            )
            .shadow(color: .black.opacity(isLensActive ? 0.35 : 0.0), radius: 10, y: 4)
    }

    private func clampedCenterX(_ x: CGFloat, segmentWidth: CGFloat, totalWidth: CGFloat) -> CGFloat {
        let minX = inset + segmentWidth * 0.5
        let maxX = max(minX, totalWidth - inset - segmentWidth * 0.5)
        return min(max(x, minX), maxX)
    }

    private func segmentIndex(for x: CGFloat, segmentWidth: CGFloat) -> Int {
        guard !items.isEmpty else { return 0 }
        let raw = Int(floor((x - inset) / max(segmentWidth, 1)))
        return min(max(raw, 0), items.count - 1)
    }

    private func selectIndex(_ idx: Int, emitHaptic: Bool) {
        guard items.indices.contains(idx) else { return }
        let targetItem = items[idx]
        let changed = (targetItem != selection)
        if changed && emitHaptic {
            Haptics.selection()
        }
        withAnimation(.spring(response: 0.38, dampingFraction: 0.74)) {
            if changed {
                selection = targetItem
            }
            lensX = nil
        }
        if changed {
            onSelect?(targetItem)
        }
    }
}

/// Thin segmented control wrapper powered by LiquidGlassPillBar.
struct GlassSegmentedControl<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String

    var body: some View {
        LiquidGlassPillBar(
            items: options,
            selection: $selection,
            height: 40
        ) { option, isSelected in
            Text(title(option))
                .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium, design: .rounded))
                .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.78))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 4)
        }
    }
}
