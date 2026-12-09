import SwiftUI
import UIKit

/// The card swipe as a UIKit pan. A SwiftUI DragGesture on every card took
/// part in each vertical scroll of the library as well and made it stutter;
/// this pan declines to begin unless the finger moves sideways, and the
/// library's scroll view only waits for that answer, so a vertical scroll
/// never reaches the cards at all.
struct HorizontalSwipeGesture: UIGestureRecognizerRepresentable {
    let changed: (CGFloat) -> Void
    let ended: (_ translation: CGFloat, _ velocity: CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        let translation = pan.translation(in: pan.view).x
        switch pan.state {
        case .began, .changed:
            changed(translation)
        case .ended:
            ended(translation, pan.velocity(in: pan.view).x)
        case .cancelled, .failed:
            ended(0, 0)
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            let translation = pan.translation(in: pan.view)
            let dx = abs(velocity.x) + abs(translation.x)
            let dy = abs(velocity.y) + abs(translation.y)
            return dx > dy * 1.2
        }

        /// The scroll view's own pan starts once this one has declined, which
        /// happens on the same touch for any vertical movement.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            guard let scrollView = other.view as? UIScrollView else { return false }
            return other === scrollView.panGestureRecognizer
        }
    }
}
