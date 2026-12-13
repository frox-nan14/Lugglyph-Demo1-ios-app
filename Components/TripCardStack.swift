import SwiftUI

/// Layered card stack for Trips home.
///
/// One front card and up to three cards peeking above it. The stack is circular:
/// "next" sends the front card off to the left and tucks it in at the back,
/// "previous" brings the back card in from the left. Switching is never
/// gesture-only: swipe, tap a peeking card, or use the pager below the stack.
struct TripCardStack: View {
    let trips: [Trip]
    @Binding var index: Int
    let transitionNamespace: Namespace.ID
    var onOpen: (Trip) -> Void

    @State private var dragX: CGFloat = 0
    @State private var leavingID: UUID?
    @State private var hintShown = false
    @State private var arrowHint = false
    @Environment(\.lugglyphReduceMotion) private var reduceMotion

    private let peek: CGFloat = 19
    private let maxRear = 3
    private let scaleStep: CGFloat = 0.052

    private var rearCount: Int { min(maxRear, max(0, trips.count - 1)) }

    private struct IndexedTrip: Identifiable {
        let offset: Int
        let trip: Trip
        var id: UUID { trip.id }
    }

    var body: some View {
        VStack(spacing: Lugglyph.Spacing.sm) {
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .top) {
                    ForEach(trips.enumerated().map { IndexedTrip(offset: $0.offset, trip: $0.element) }) { item in
                        let (offset, trip) = (item.offset, item.trip)
                        let depth = (offset - index + trips.count) % trips.count
                        let isLeaving = leavingID == trip.id
                        if depth <= maxRear || isLeaving {
                            card(trip, depth: depth, isLeaving: isLeaving, width: width)
                                .zIndex(isLeaving ? 60 : Double(40 - depth))
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .aspectRatio(TripCard.plateAspect, contentMode: .fit)
            .padding(.top, CGFloat(rearCount) * peek)

        }
        .accessibilityElement(children: .contain)
        .task(id: index) {
            guard !hintShown, !reduceMotion else { return }
            do {
                try await Task.sleep(for: .seconds(3))
                while dragX != 0 { try await Task.sleep(for: .seconds(1)) }
                hintShown = true
                withAnimation(.easeOut(duration: 0.2)) { arrowHint = true }
                try await Task.sleep(for: .milliseconds(240))
            } catch {}
            withAnimation(.easeIn(duration: 0.2)) { arrowHint = false }
        }
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: go(1)
            case .decrement: go(-1)
            @unknown default: break
            }
        }
    }

    @ViewBuilder
    private func card(_ trip: Trip, depth: Int, isLeaving: Bool, width: CGFloat) -> some View {
        let d = CGFloat(depth)
        let isFront = depth == 0 && !isLeaving
        let card = TripCard(trip: trip, depth: isLeaving ? 0 : depth,
                            onArrow: isFront ? { onOpen(trip) } : nil,
                            arrowHint: isFront && arrowHint && dragX == 0)
        transitionSource(card, trip: trip)
            .shadow(color: .black.opacity(0.28), radius: 14, y: 10)
            .scaleEffect(isLeaving ? 1 : 1 - d * scaleStep, anchor: .top)
            .offset(x: isLeaving ? -width * 1.15 : (isFront ? dragX : 0),
                    y: isLeaving ? 0 : -d * peek)
            .rotationEffect(.degrees(isLeaving ? -7 : (isFront ? Double(dragX) / 40 : 0)), anchor: .bottom)
            .onTapGesture {
                if isFront { onOpen(trip) } else { show(trip) }
            }
            .gesture(isFront && trips.count > 1 && !reduceMotion ? pagingDrag : nil)
            .accessibilityAction(named: Text("Open trip")) { if isFront { onOpen(trip) } }
            .accessibilityHidden(!isFront)
    }

    @ViewBuilder
    private func transitionSource(_ card: TripCard, trip: Trip) -> some View {
        if #available(iOS 18, *), !reduceMotion {
            card.matchedTransitionSource(id: trip.id, in: transitionNamespace)
        } else {
            card
        }
    }

    private var pagingDrag: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { dragX = $0.translation.width * 0.65 }
            .onEnded { value in
                let x = value.translation.width
                let velocity = value.velocity.width
                if x < -70 || velocity < -500 { go(1) }
                else if x > 70 || velocity > 500 { go(-1) }
                withAnimation(Lugglyph.Motion.card) { dragX = 0 }
            }
    }

    private func go(_ direction: Int) {
        let count = trips.count
        guard count > 1 else { return }
        let next = (index + direction + count) % count
        guard !reduceMotion else {
            withAnimation(.easeOut(duration: 0.18)) { index = next }
            return
        }
        if direction == 1 {
            let id = trips[index].id
            withAnimation(Lugglyph.Motion.card) {
                leavingID = id
                index = next
            }
            // The card finishes its exit above the stack, then tucks in at the back.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) {
                guard leavingID == id else { return }
                withAnimation(Lugglyph.Motion.card) { leavingID = nil }
            }
        } else {
            withAnimation(Lugglyph.Motion.card) { index = next }
        }
    }

    private func show(_ trip: Trip) {
        guard let target = trips.firstIndex(where: { $0.id == trip.id }) else { return }
        withAnimation(reduceMotion ? .easeOut(duration: 0.18) : Lugglyph.Motion.card) { index = target }
    }
}
