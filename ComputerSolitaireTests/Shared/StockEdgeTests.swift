import SwiftUI
import XCTest
@testable import Computer_Solitaire

/// Covers the Stock Position setting: where each pile renders on either side,
/// how the waste fans, and that draw and undo flights land on the slots the
/// waste renders.
@MainActor
final class StockEdgeTests: XCTestCase {
    private let cardSize = CGSize(width: 50, height: 72.5)
    private let columnSpacing: CGFloat = 8
    private let fanSpacing: CGFloat = 10

    // MARK: - Pile positions

    func testStockTakesTheOutermostColumnOnItsEdgeInEveryStockVariant() throws {
        for variant in GameVariant.allCases where Self.stockVariants.contains(variant) {
            let session = SolitaireViewModel(variant: variant)
            let lastColumn = variant.boardColumnCount - 1

            let leading = try render(session, stockEdge: .leading)
            XCTAssertEqual(leading.stockFrame.minX, columnMinX(0), accuracy: 0.5, "\(variant)")

            let trailing = try render(session, stockEdge: .trailing)
            XCTAssertEqual(trailing.stockFrame.minX, columnMinX(lastColumn), accuracy: 0.5, "\(variant)")
        }
    }

    func testWasteSitsBesideTheStockOnEitherEdge() throws {
        for variant in [GameVariant.klondike, .canfield, .fortyThieves, .pyramid, .tripeaks, .golf] {
            let session = SolitaireViewModel(variant: variant)
            let lastColumn = variant.boardColumnCount - 1
            let waste = [TestCards.make(.clubs, .jack)]

            let leading = try render(session, waste: waste, stockEdge: .leading)
            XCTAssertEqual(leading.wasteFrame.minX, columnMinX(1), accuracy: 0.5, "\(variant)")

            let trailing = try render(session, waste: waste, stockEdge: .trailing)
            XCTAssertEqual(trailing.wasteFrame.minX, columnMinX(lastColumn - 1), accuracy: 0.5, "\(variant)")
        }
    }

    func testFoundationsStayNumberedLeftToRightOnEitherEdge() throws {
        for (variant, count) in [(GameVariant.klondike, 4), (.canfield, 4), (.fortyThieves, 8)] {
            let session = SolitaireViewModel(variant: variant)
            let leading = try render(session, stockEdge: .leading)
            let trailing = try render(session, stockEdge: .trailing)

            for index in 0..<count {
                let leadingColumn = variant.boardColumnCount - count + index
                let leadingFrame = try XCTUnwrap(leading.dropFrames[.foundation(index)]?.snapFrame)
                XCTAssertEqual(leadingFrame.minX, columnMinX(leadingColumn), accuracy: 0.5, "\(variant)")

                let trailingFrame = try XCTUnwrap(trailing.dropFrames[.foundation(index)]?.snapFrame)
                XCTAssertEqual(trailingFrame.minX, columnMinX(index), accuracy: 0.5, "\(variant)")
            }
        }
    }

    func testPyramidDiscardTakesTheColumnFarthestFromTheStock() throws {
        let session = SolitaireViewModel(variant: .pyramid)

        let leading = try render(session, stockEdge: .leading)
        XCTAssertEqual(try XCTUnwrap(leading.dropFrames[.discard]).snapFrame.minX, columnMinX(6), accuracy: 0.5)

        let trailing = try render(session, stockEdge: .trailing)
        XCTAssertEqual(try XCTUnwrap(trailing.dropFrames[.discard]).snapFrame.minX, columnMinX(0), accuracy: 0.5)
    }

    func testCanfieldReserveStaysUnderTheStockAndTableauUnderTheFoundations() throws {
        let session = SolitaireViewModel(variant: .canfield)
        let reserveTop = try XCTUnwrap(session.state.reserve.last)

        for stockEdge in [HorizontalEdge.leading, .trailing] {
            let topRow = try render(session, stockEdge: stockEdge)
            let boardRow = try renderCanfieldBoardRow(session, stockEdge: stockEdge)

            let reserveFrame = try XCTUnwrap(boardRow.cardFrames[reserveTop.id])
            XCTAssertEqual(reserveFrame.minX, topRow.stockFrame.minX, accuracy: 0.5)

            for index in 0..<4 {
                let pile = try XCTUnwrap(boardRow.dropFrames[.tableau(index)]).snapFrame
                let foundation = try XCTUnwrap(topRow.dropFrames[.foundation(index)]).snapFrame
                XCTAssertEqual(pile.minX, foundation.minX, accuracy: 0.5)
            }
        }
    }

    // MARK: - Waste fan

    func testFanAnchorsOldestCardBesideLeadingStockAndNewestBesideTrailingStock() throws {
        let session = SolitaireViewModel(variant: .klondike)
        let waste = Self.fannedWaste

        let leading = try render(session, waste: waste, stockEdge: .leading)
        XCTAssertEqual(try minXs(of: waste, in: leading), [0, 10, 20].map { columnMinX(1) + $0 })

        let trailing = try render(session, waste: waste, stockEdge: .trailing)
        XCTAssertEqual(try minXs(of: waste, in: trailing), [-20, -10, 0].map { columnMinX(5) + $0 })
    }

    // The board commits a move with animations disabled, so any card that
    // shifted at that moment would visibly jump.
    func testPlayingTheTopCardNeverShiftsTheRestAtCommit() throws {
        let session = SolitaireViewModel(variant: .klondike)
        let waste = Self.fannedWaste
        let rest = Array(waste.dropLast())
        let dragging = SelectionSnapshot(
            selection: Selection(source: .waste, cards: [waste[2]]),
            isDragging: true
        )

        for stockEdge in [HorizontalEdge.leading, .trailing] {
            let resting = try render(session, waste: waste, stockEdge: stockEdge)
            let dragged = try render(session, waste: waste, selection: dragging, stockEdge: stockEdge)
            let committed = try render(session, waste: rest, stockEdge: stockEdge)

            XCTAssertEqual(try minXs(of: rest, in: dragged), try minXs(of: rest, in: committed))
            // The drag overlay flies from, and returns to, the top card's slot.
            XCTAssertEqual(
                try minXs(of: [waste[2]], in: dragged),
                try minXs(of: [waste[2]], in: resting)
            )
        }
    }

    // Undoing a waste play hides only the returning card; undoing a recycle
    // hides the whole pile, whose flights need the full fan's slots.
    func testUndoFlightsLandOnTheirRestingSlots() throws {
        let session = SolitaireViewModel(variant: .klondike)
        let waste = Self.fannedWaste

        for stockEdge in [HorizontalEdge.leading, .trailing] {
            let resting = try render(session, waste: waste, stockEdge: stockEdge)

            let topReturning = try render(
                session, waste: waste, hiddenCardIDs: [waste[2].id], stockEdge: stockEdge
            )
            XCTAssertEqual(
                try minXs(of: [waste[2]], in: topReturning),
                try minXs(of: [waste[2]], in: resting)
            )

            let pileReturning = try render(
                session, waste: waste, hiddenCardIDs: Set(waste.map(\.id)), stockEdge: stockEdge
            )
            XCTAssertEqual(try minXs(of: waste, in: pileReturning), try minXs(of: waste, in: resting))
        }
    }

    // MARK: - Flights

    // The draw plan is built from the waste frame measured before the draw, so
    // it must land correctly from an empty waste as well as a full fan.
    func testDrawFlightLandsOnRenderedFanSlotsFromAnyPriorWaste() throws {
        let session = SolitaireViewModel(variant: .klondike)
        let drawn = Self.fannedWaste

        for stockEdge in [HorizontalEdge.leading, .trailing] {
            let landed = try render(session, waste: drawn, stockEdge: stockEdge)
            for priorWaste in [[], Self.fannedWaste] {
                let before = try render(session, waste: priorWaste, stockEdge: stockEdge)
                let plan = try XCTUnwrap(
                    DrawAnimationCoordinator.makeDrawPlan(
                        newCards: drawn,
                        cardSize: cardSize,
                        stockFrame: before.stockFrame,
                        wasteFrame: before.wasteFrame,
                        fanSpacing: fanSpacing,
                        stockEdge: stockEdge
                    )
                )
                XCTAssertEqual(
                    plan.cards.map { $0.end.x - cardSize.width / 2 },
                    try minXs(of: drawn, in: landed)
                )
            }
        }
    }

    // Undoing a draw falls back to these anchors for cards whose frames have
    // not been published, so they must match the slots the waste renders.
    func testUndoWasteAnchorsMatchRenderedFanSlots() throws {
        let session = SolitaireViewModel(variant: .klondike)

        for stockEdge in [HorizontalEdge.leading, .trailing] {
            for drawCount in 1...3 {
                let drawn = Array(Self.fannedWaste.prefix(drawCount))
                let rendered = try render(session, waste: drawn, stockEdge: stockEdge)

                for (index, card) in drawn.enumerated() {
                    let anchor = try XCTUnwrap(
                        UndoAnimationCoordinator.wasteAnchorFrame(
                            for: index,
                            totalCards: drawCount,
                            stockFrame: rendered.stockFrame,
                            wasteFrame: rendered.wasteFrame
                        )
                    )
                    let slot = try XCTUnwrap(rendered.cardFrames[card.id])
                    XCTAssertTrue(
                        UndoAnimationCoordinator.framesApproximatelyEqual(anchor, slot),
                        "\(stockEdge) card \(index) of \(drawCount): \(anchor) vs \(slot)"
                    )
                }
            }
        }
    }

    // MARK: - Rendering

    private static let stockVariants: Set<GameVariant> = Set(GameVariant.allCases)
        .subtracting([.freecell, .yukon])

    private static let fannedWaste = [
        TestCards.make(.diamonds, .seven),
        TestCards.make(.hearts, .eight),
        TestCards.make(.clubs, .jack)
    ]

    @MainActor
    private final class RenderedFrames {
        var stockFrame = CGRect.zero
        var wasteFrame = CGRect.zero
        var cardFrames: [UUID: CGRect] = [:]
        var dropFrames: [DropTarget: DropTargetGeometry] = [:]
    }

    private func columnMinX(_ column: Int) -> CGFloat {
        CGFloat(column) * (cardSize.width + columnSpacing)
    }

    private func minXs(of cards: [Card], in frames: RenderedFrames) throws -> [CGFloat] {
        try cards.map { try XCTUnwrap(frames.cardFrames[$0.id]).minX }
    }

    private func render(
        _ session: SolitaireViewModel,
        waste: [Card] = [],
        selection: SelectionSnapshot = SelectionSnapshot(selection: nil, isDragging: false),
        hiddenCardIDs: Set<UUID> = [],
        stockEdge: HorizontalEdge
    ) throws -> RenderedFrames {
        let live = session.topRowSnapshot
        let board = TopRowSnapshot(
            variant: live.variant,
            foundations: live.foundations,
            foundationPlaceholder: live.foundationPlaceholder,
            freeCells: live.freeCells,
            stockCount: live.stockCount,
            canInteractWithStock: live.canInteractWithStock,
            stockRecyclesRemaining: live.stockRecyclesRemaining,
            visibleWasteCards: waste,
            discard: live.discard
        )
        return try frames(
            of: TopRowView(
                session: session,
                board: board,
                selection: selection,
                cardSize: cardSize,
                columnSpacing: columnSpacing,
                wasteFanSpacing: fanSpacing,
                activeTarget: nil,
                hintedTarget: nil,
                isStockHinted: false,
                isWasteHinted: false,
                hintHighlightOpacity: 0,
                isCardTiltEnabled: false,
                cardTilts: .constant([:]),
                hiddenCardIDs: hiddenCardIDs,
                hintedCardIDs: [],
                hintWiggleToken: UUID(),
                drawingCardIDs: [],
                fanProgress: [:],
                dragGesture: { _ in AnyGesture(DragGesture()) }
            ),
            columnCount: session.gameVariant.boardColumnCount,
            stockEdge: stockEdge
        )
    }

    private func renderCanfieldBoardRow(
        _ session: SolitaireViewModel,
        stockEdge: HorizontalEdge
    ) throws -> RenderedFrames {
        try frames(
            of: CanfieldBoardRowView(
                session: session,
                reserve: session.state.reserve,
                tableau: session.state.tableau,
                selection: session.selectionSnapshot,
                cardSize: cardSize,
                columnSpacing: columnSpacing,
                faceDownOffset: 8,
                faceUpOffset: 18,
                maxPileHeight: 400,
                activeTarget: nil,
                hintedTarget: nil,
                hintHighlightOpacity: 0,
                isCardTiltEnabled: false,
                cardTilts: .constant([:]),
                hiddenCardIDs: [],
                hintedCardIDs: [],
                hintWiggleToken: UUID(),
                dragGesture: { _ in AnyGesture(DragGesture()) }
            ),
            columnCount: GameVariant.canfield.boardColumnCount,
            stockEdge: stockEdge
        )
    }

    /// Lays the row out at the board's content width, as ContentView does, and
    /// collects the frames it publishes.
    private func frames(
        of row: some View,
        columnCount: Int,
        stockEdge: HorizontalEdge
    ) throws -> RenderedFrames {
        let frames = RenderedFrames()
        let boardWidth = columnMinX(columnCount) - columnSpacing
        let renderer = ImageRenderer(
            content: row
                .frame(width: boardWidth, alignment: .leading)
                .coordinateSpace(.named("board"))
                .environment(\.stockEdge, stockEdge)
                .onPreferenceChange(BoardFrameKey.self) { preferences in
                    MainActor.assumeIsolated {
                        frames.stockFrame = preferences.stockFrame
                        frames.cardFrames = preferences.cardFrames
                    }
                }
                .onPreferenceChange(WasteFrameKey.self) { frame in
                    MainActor.assumeIsolated { frames.wasteFrame = frame }
                }
                .onPreferenceChange(DropTargetFrameKey.self) { dropFrames in
                    MainActor.assumeIsolated { frames.dropFrames = dropFrames }
                }
        )
        _ = try XCTUnwrap(renderer.cgImage)
        return frames
    }
}
