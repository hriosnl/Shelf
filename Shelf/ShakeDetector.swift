import AppKit

final class ShakeDetector {
    private struct Sample {
        let time: CFTimeInterval
        let point: NSPoint
    }

    var onShake: (() -> Void)?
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
    private var isButtonDown = false

    private let windowDuration: CFTimeInterval = 0.55
    private let cooldown: CFTimeInterval = 0.45
    private let minReversals = 2
    private let minDistance: CGFloat = 28

    func start() {
        guard isEnabled, dragMonitor == nil else { return }

        dragMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) { [weak self] event in
            self?.handle(event: event)
        }
    }

    func stop() {
        if let dragMonitor {
            NSEvent.removeMonitor(dragMonitor)
        }
        dragMonitor = nil
        resetTracking()
    }

    private func handle(event: NSEvent) {
        guard isEnabled else { return }

        switch event.type {
        case .leftMouseDown:
            isButtonDown = true
            samples.removeAll()
        case .leftMouseDragged:
            guard isButtonDown else { return }
            guard isDraggingFilesOnPasteboard() else {
                resetTracking()
                return
            }
            trackShake(at: NSEvent.mouseLocation)
        case .leftMouseUp:
            resetTracking()
        default:
            break
        }
    }

    private func trackShake(at screenPoint: NSPoint) {
        let now = CACurrentMediaTime()
        samples.append(Sample(time: now, point: screenPoint))
        samples.removeAll { now - $0.time > windowDuration }

        guard samples.count >= 3 else { return }
        guard now - lastShakeAt > cooldown else { return }

        if detectShake() {
            lastShakeAt = now
            samples.removeAll()
            DispatchQueue.main.async { [weak self] in
                guard let self, self.isEnabled else { return }
                self.onShake?()
            }
        }
    }

    private func resetTracking() {
        isButtonDown = false
        samples.removeAll()
    }

    private func isDraggingFilesOnPasteboard() -> Bool {
        let names: [NSPasteboard.Name] = [
            .drag,
            NSPasteboard.Name("Apple CFPasteboard drag"),
            NSPasteboard.Name("com.apple.finder.copydrag"),
            NSPasteboard.Name("com.apple.finder.move")
        ]

        for name in names {
            let pasteboard = NSPasteboard(name: name)
            guard let types = pasteboard.types, !types.isEmpty else { continue }

            if types.contains(where: isFileType) {
                return true
            }

            if let urls = pasteboard.readObjects(
                forClasses: [NSURL.self],
                options: [.urlReadingFileURLsOnly: true]
            ) as? [URL], !urls.isEmpty {
                return true
            }

            if let filenames = pasteboard.propertyList(forType: NSPasteboard.PasteboardType("NSFilenamesPboardType")) as? [String],
               !filenames.isEmpty {
                return true
            }
        }

        return false
    }

    private func isFileType(_ type: NSPasteboard.PasteboardType) -> Bool {
        let fileTypes: Set<String> = [
            NSPasteboard.PasteboardType.fileURL.rawValue,
            "NSFilenamesPboardType",
            "public.file-url",
            "public.url"
        ]
        return fileTypes.contains(type.rawValue)
    }

    private func detectShake() -> Bool {
        var reversals = 0
        var totalDistance: CGFloat = 0

        for index in 1..<samples.count {
            let previous = samples[index - 1]
            let current = samples[index]
            let delta = NSPoint(
                x: current.point.x - previous.point.x,
                y: current.point.y - previous.point.y
            )
            totalDistance += hypot(delta.x, delta.y)

            guard index >= 2 else { continue }

            let older = samples[index - 2]
            let priorDelta = NSPoint(
                x: previous.point.x - older.point.x,
                y: previous.point.y - older.point.y
            )

            if abs(priorDelta.x) > 1.5, abs(delta.x) > 1.5, (priorDelta.x * delta.x) < 0 {
                reversals += 1
            }

            if abs(priorDelta.y) > 1.5, abs(delta.y) > 1.5, (priorDelta.y * delta.y) < 0 {
                reversals += 1
            }
        }

        return reversals >= minReversals && totalDistance >= minDistance
    }
}
