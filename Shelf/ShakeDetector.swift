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
    private var isButtonDown = false

    private let windowDuration: CFTimeInterval = 0.7
    private let cooldown: CFTimeInterval = 0.45
    private let minReversals = 2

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
                // Finder may populate the drag pasteboard after the first mouse movement.
                samples.removeAll()
                return
            }
            if trackShake(at: NSEvent.mouseLocation, time: CACurrentMediaTime()) {
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.isEnabled else { return }
                    self.onShake?()
                }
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
