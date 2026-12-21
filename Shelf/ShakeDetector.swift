import AppKit

final class ShakeDetector {
    private struct Sample {
        let time: CFTimeInterval
        let point: NSPoint
    }

    var onShake: (() -> Void)?
    var sensitivity = ShelfSettings.shakeSensitivity {
        didSet {
            ShelfSettings.shakeSensitivity = sensitivity
            samples.removeAll()
        }
    }

    var isEnabled = ShelfSettings.shakeToSummon {
        didSet {
            ShelfSettings.shakeToSummon = isEnabled
            if isEnabled {
                start()
            } else {
                stop()
            }
        }
    }

    private var dragMonitor: Any?
    private var samples: [Sample] = []
    private var lastShakeAt: CFTimeInterval = 0
    private var pasteboardCountAtMouseDown: Int?
    private var fileDragChangeCount: Int?

    private let windowDuration: CFTimeInterval = 0.7
    private let cooldown: CFTimeInterval = 0.45
    private let minReversals = 2

    func start() {
        guard isEnabled, dragMonitor == nil else { return }

        let pasteboard = NSPasteboard(name: .drag)
        dragMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) { [weak self] event in
            self?.handle(event.type, at: NSEvent.mouseLocation, time: CACurrentMediaTime(), pasteboard: pasteboard)
        }
    }

    func stop() {
        if let dragMonitor {
            NSEvent.removeMonitor(dragMonitor)
        }
        dragMonitor = nil
        resetTracking()
    }

    func handle(_ type: NSEvent.EventType, at point: NSPoint, time: CFTimeInterval, pasteboard: NSPasteboard) {
        guard isEnabled else { return }

        switch type {
        case .leftMouseDown:
            resetTracking()
            pasteboardCountAtMouseDown = pasteboard.changeCount
        case .leftMouseDragged:
            // The drag pasteboard can still contain a file from an earlier mouse press.
            guard let pasteboardCountAtMouseDown else { return }
            let count = pasteboard.changeCount
            guard count != pasteboardCountAtMouseDown else { return }
            if count != fileDragChangeCount {
                samples.removeAll()
                guard pasteboard.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) else { return }
                fileDragChangeCount = count
            }
            guard trackShake(at: point, time: time) else { return }
            let urls = PasteboardReader.fileURLs(from: pasteboard)
            if urls.contains(where: { $0.isFileURL && FileManager.default.fileExists(atPath: $0.path) }) {
                onShake?()
            }
        case .leftMouseUp:
            resetTracking()
        default:
            break
        }
    }

    func trackShake(at screenPoint: NSPoint, time now: CFTimeInterval) -> Bool {
        samples.append(Sample(time: now, point: screenPoint))
        samples.removeAll { now - $0.time > windowDuration }

        guard samples.count >= 4, now - lastShakeAt > cooldown,
              detectShake(along: \.x) || detectShake(along: \.y) else { return false }
        lastShakeAt = now
        samples.removeAll()
        return true
    }

    private func resetTracking() {
        pasteboardCountAtMouseDown = nil
        fileDragChangeCount = nil
        samples.removeAll()
    }

    private func detectShake(along axis: KeyPath<NSPoint, CGFloat>) -> Bool {
        var extreme = samples[0].point[keyPath: axis]
        var direction: CGFloat = 0
        var reversals = 0
        for sample in samples.dropFirst() {
            let position = sample.point[keyPath: axis]
            let delta = position - extreme
            if delta * direction > 0 {
                extreme = position
            } else if abs(delta) >= sensitivity.minStroke {
                if direction != 0 { reversals += 1 }
                if reversals >= minReversals { return true }
                direction = delta > 0 ? 1 : -1
                extreme = position
            }
        }
        return false
    }
}
