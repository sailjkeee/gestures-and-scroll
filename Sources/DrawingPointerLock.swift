import CoreGraphics
import Foundation

private let drawingPointerCallback: CGEventTapCallBack = { _, type, event, context in
    guard let context else { return Unmanaged.passUnretained(event) }
    let pointer = Unmanaged<DrawingPointerLock>.fromOpaque(context).takeUnretainedValue()
    return pointer.shouldSuppress(type, event) ? nil : Unmanaged.passUnretained(event)
}

final class DrawingPointerLock {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var anchor: CGPoint?
    private var suppressedButtons: Set<Int64> = []
    private let moveCursor: (CGPoint) -> Void

    var activation: DrawingActivation = .noKey {
        didSet {
            if oldValue != activation { anchor = nil }
        }
    }

    init(moveCursor: @escaping (CGPoint) -> Void = { _ = CGWarpMouseCursorPosition($0) }) {
        self.moveCursor = moveCursor
    }

    func start() -> Bool {
        if let tap, CFMachPortIsValid(tap) {
            if !CGEvent.tapIsEnabled(tap: tap) { CGEvent.tapEnable(tap: tap, enable: true) }
            return CGEvent.tapIsEnabled(tap: tap)
        }
        stop()
        let events: [CGEventType] = [
            .flagsChanged, .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
            .leftMouseDown, .rightMouseDown, .otherMouseDown, .leftMouseUp, .rightMouseUp, .otherMouseUp
        ]
        let mask = events.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: drawingPointerCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()),
              let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else { return false }
        self.tap = tap
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return CGEvent.tapIsEnabled(tap: tap)
    }

    func stop() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        tap = nil
        source = nil
        anchor = nil
        suppressedButtons.removeAll()
    }

    func shouldSuppress(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            anchor = nil
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        if activation.usesChord && activation.matches(event.flags) {
            if anchor == nil { anchor = event.location }
        } else {
            anchor = nil
        }
        if type == .flagsChanged { return false }

        // A session tap may receive movement after WindowServer has moved the cursor.
        if let anchor, event.location != anchor { moveCursor(anchor) }

        switch type {
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            guard anchor != nil else { return false }
            suppressedButtons.insert(event.getIntegerValueField(.mouseEventButtonNumber))
            return true
        case .leftMouseUp, .rightMouseUp, .otherMouseUp:
            let button = event.getIntegerValueField(.mouseEventButtonNumber)
            // Forward releases for buttons the app received before the chord began.
            if suppressedButtons.remove(button) != nil { return true }
            if let anchor { event.location = anchor }
            return false
        default:
            return anchor != nil
        }
    }
}
