import SwiftUI

struct TriPeaksTopRowView: View {
    /// Event wiring only; never read in body.
    let session: SolitaireViewModel
    let board: TopRowSnapshot
    let selection: SelectionSnapshot
    let cardSize: CGSize
    let columnSpacing: CGFloat
    let activeTarget: DropTarget?
    let hintedTarget: DropTarget?
    let isStockHinted: Bool
    let isWasteHinted: Bool
    let hintHighlightOpacity: Double
    let isCardTiltEnabled: Bool
    @Binding var cardTilts: [UUID: Double]
    let hiddenCardIDs: Set<UUID>
    let hintedCardIDs: Set<UUID>
    let hintWiggleToken: UUID
    let drawingCardIDs: Set<UUID>
    let fanProgress: [UUID: Double]
    let dragGesture: (DragOrigin) -> AnyGesture<DragGesture.Value>

    var body: some View {
        // The clear columns fill the ten-column board width so the stock and
        // waste align with the outermost peak columns.
        StockEdgeRow(
            cardSize: cardSize,
            columnSpacing: columnSpacing,
            clearColumnCount: TriPeaksGeometry.baseRowLength - 2
        ) {
            StockView(
                session: session,
                stockCount: board.stockCount,
                canInteract: board.canInteractWithStock,
                recyclesRemaining: board.stockRecyclesRemaining,
                cardSize: cardSize,
                isHintTargeted: isStockHinted,
                hintHighlightOpacity: hintHighlightOpacity,
                hintWiggleToken: hintWiggleToken
            )
            .frame(width: cardSize.width, alignment: .leading)
        } innerPile: {
            WasteView(
                session: session,
                cards: board.visibleWasteCards,
                selection: selection,
                cardSize: cardSize,
                fanSpacing: 0,
                isTargeted: activeTarget == .waste,
                isTapEnabled: false,
                isHintTargeted: hintedTarget == .waste || isWasteHinted,
                isCardTiltEnabled: isCardTiltEnabled,
                cardTilts: $cardTilts,
                hiddenCardIDs: hiddenCardIDs,
                hintedCardIDs: hintedCardIDs,
                hintWiggleToken: hintWiggleToken,
                drawingCardIDs: drawingCardIDs,
                fanProgress: fanProgress,
                dragGesture: dragGesture
            )
            .background(
                GeometryReader { proxy in
                    let frame = proxy.frame(in: .named("board"))
                    let hitFrame = frame.expanded(
                        horizontal: DropTargetHitArea.foundationHorizontalGrace,
                        top: DropTargetHitArea.foundationTopGrace,
                        bottom: DropTargetHitArea.foundationBottomGrace
                    )
                    Color.clear
                        .preference(
                            key: DropTargetFrameKey.self,
                            value: [
                                .waste: DropTargetGeometry(snapFrame: frame, hitFrame: hitFrame)
                            ]
                        )
                }
            )
        } farPiles: {
            EmptyView()
        }
    }
}
