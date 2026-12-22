import SwiftUI
import UIKit

/// UIKit touch layer that reports exact grid coordinates to the keyboard engine.
/// A SwiftUI container gesture would compete with buttons and scrolling, so this
/// transparent view owns the whole key grid and handles press, slide, and hold.
struct TouchCaptureView: UIViewRepresentable {
    let onBegan: (CGPoint) -> Void
    let onMoved: (CGPoint) -> Void
    let onEnded: (CGPoint) -> Void
    let onCancelled: () -> Void
    let onLongPress: () -> Void

    func makeUIView(context: Context) -> TouchCaptureUIView {
        let view = TouchCaptureUIView()
        view.backgroundColor = .clear
        view.isOpaque = false
        view.isMultipleTouchEnabled = false
        apply(to: view)
        return view
    }

    func updateUIView(_ uiView: TouchCaptureUIView, context: Context) {
        apply(to: uiView)
    }

    private func apply(to view: TouchCaptureUIView) {
        view.onBegan = onBegan
        view.onMoved = onMoved
        view.onEnded = onEnded
        view.onCancelled = onCancelled
        view.onLongPress = onLongPress
    }
}

final class TouchCaptureUIView: UIView {
    var onBegan: ((CGPoint) -> Void)?
    var onMoved: ((CGPoint) -> Void)?
    var onEnded: ((CGPoint) -> Void)?
    var onCancelled: (() -> Void)?
    var onLongPress: (() -> Void)?

    private var longPressWorkItem: DispatchWorkItem?
    private var touchStart: CGPoint = .zero
    private var isTrackingTouch = false

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        isTrackingTouch = true
        touchStart = touch.location(in: self)
        scheduleLongPress()
        onBegan?(touchStart)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard isTrackingTouch, let touch = touches.first else { return }
        let point = touch.location(in: self)
        let dx = point.x - touchStart.x
        let dy = point.y - touchStart.y
        if dx * dx + dy * dy > 64 {
            cancelLongPress()
        }
        onMoved?(point)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard isTrackingTouch, let touch = touches.first else { return }
        isTrackingTouch = false
        cancelLongPress()
        onEnded?(touch.location(in: self))
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        isTrackingTouch = false
        cancelLongPress()
        onCancelled?()
    }

    private func scheduleLongPress() {
        cancelLongPress()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.isTrackingTouch else { return }
            self.onLongPress?()
        }
        longPressWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.42, execute: work)
    }

    private func cancelLongPress() {
        longPressWorkItem?.cancel()
        longPressWorkItem = nil
    }
}
