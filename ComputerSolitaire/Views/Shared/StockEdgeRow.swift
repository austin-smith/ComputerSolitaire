import SwiftUI

/// The player's choice of board side for the stock, from the Stock Position
/// setting.
enum StockPosition: String, CaseIterable, Identifiable {
    case left
    case right

    static let defaultValue: StockPosition = .left

    var id: String { rawValue }

    var title: String {
        switch self {
        case .left: "Left"
        case .right: "Right"
        }
    }

    var edge: HorizontalEdge {
        switch self {
        case .left: .leading
        case .right: .trailing
        }
    }
}

extension EnvironmentValues {
    /// The side of the board the stock sits on, from the Stock
    /// Position setting. An environment value like `cardStyle`: it self-invalidates the
    /// views that read it, so it needs no place in their `==`.
    @Entry var stockEdge: HorizontalEdge = .leading
}

nonisolated extension HorizontalEdge {
    var alignment: HorizontalAlignment {
        switch self {
        case .leading: .leading
        case .trailing: .trailing
        }
    }
}

/// A board row laid out from the stock's edge inward: the pile at the edge,
/// the pile beside it, a run of clear columns, then the far piles. Moving the
/// stock to the other edge swaps the groups but keeps the far piles in reading
/// order, so foundations stay numbered left to right on either side.
struct StockEdgeRow<EdgePile: View, InnerPile: View, FarPiles: View>: View {
    let cardSize: CGSize
    let columnSpacing: CGFloat
    let clearColumnCount: Int
    @ViewBuilder let edgePile: EdgePile
    @ViewBuilder let innerPile: InnerPile
    @ViewBuilder let farPiles: FarPiles

    @Environment(\.stockEdge) private var stockEdge

    var body: some View {
        HStack(alignment: .top, spacing: columnSpacing) {
            switch stockEdge {
            case .leading:
                edgePile
                innerPile
                clearColumns
                farPiles
            case .trailing:
                farPiles
                clearColumns
                innerPile
                edgePile
            }
        }
#if os(iOS)
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: stockEdge.alignment, vertical: .center))
#endif
    }

    private var clearColumns: some View {
        ForEach(0..<clearColumnCount, id: \.self) { _ in
            Color.clear
                .frame(width: cardSize.width, height: cardSize.height)
                .accessibilityHidden(true)
        }
    }
}

/// Where the waste's fanned cards sit. The fan always spreads away from the
/// stock with its newest card on the right, where it leaves the older cards'
/// ranks showing. Beside a leading stock that anchors the oldest card to the
/// waste's column; beside a trailing stock it anchors the newest.
nonisolated enum WasteFan {
    /// A card's horizontal offset from the waste's column.
    static func xOffset(
        forCardAt index: Int,
        of cardCount: Int,
        spacing: CGFloat,
        stockEdge: HorizontalEdge
    ) -> CGFloat {
        switch stockEdge {
        case .leading:
            CGFloat(index) * spacing
        case .trailing:
            CGFloat(index - (cardCount - 1)) * spacing
        }
    }

    /// The left edge of the waste's column within the fan's full frame. The
    /// anchored edge is the one that holds still as the fan's width changes,
    /// so this stays correct for a frame measured before the latest draw.
    static func columnMinX(in wasteFrame: CGRect, cardWidth: CGFloat, stockEdge: HorizontalEdge) -> CGFloat {
        switch stockEdge {
        case .leading:
            wasteFrame.minX
        case .trailing:
            wasteFrame.maxX - cardWidth
        }
    }
}
