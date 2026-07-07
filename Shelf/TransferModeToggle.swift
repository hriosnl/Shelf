import AppKit

final class TransferModeToggle: NSView {
    var onChange: ((TransferMode) -> Void)?

    private let backgroundView = NSView()
    private let sliderView = NSView()
    private let moveButton = NSButton()
    private let copyButton = NSButton()
    private var sliderLeadingConstraint: NSLayoutConstraint?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configure()
        syncSelection(animated: false)
    }

    required init?(coder: NSCoder) {
        nil
    }

    private func configure() {
        wantsLayer = true
        translatesAutoresizingMaskIntoConstraints = false

        backgroundView.wantsLayer = true
        backgroundView.layer?.cornerRadius = 6
        backgroundView.layer?.backgroundColor = NSColor.quaternaryLabelColor.withAlphaComponent(0.12).cgColor
        backgroundView.translatesAutoresizingMaskIntoConstraints = false

        sliderView.wantsLayer = true
        sliderView.layer?.cornerRadius = 5
        sliderView.layer?.backgroundColor = NSColor.controlAccentColor.cgColor
        sliderView.translatesAutoresizingMaskIntoConstraints = false

        configureSegmentButton(moveButton, title: "Move", tag: 0)
        configureSegmentButton(copyButton, title: "Copy", tag: 1)

        addSubview(backgroundView)
        backgroundView.addSubview(sliderView)
        addSubview(moveButton)
        addSubview(copyButton)

        sliderLeadingConstraint = sliderView.leadingAnchor.constraint(equalTo: backgroundView.leadingAnchor, constant: 1)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 104),
            heightAnchor.constraint(equalToConstant: 22),

            backgroundView.leadingAnchor.constraint(equalTo: leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: trailingAnchor),
            backgroundView.topAnchor.constraint(equalTo: topAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: bottomAnchor),

            sliderLeadingConstraint!,
            sliderView.topAnchor.constraint(equalTo: backgroundView.topAnchor, constant: 1),
            sliderView.bottomAnchor.constraint(equalTo: backgroundView.bottomAnchor, constant: -1),
            sliderView.widthAnchor.constraint(equalTo: backgroundView.widthAnchor, multiplier: 0.5, constant: -1),

            moveButton.leadingAnchor.constraint(equalTo: leadingAnchor),
            moveButton.topAnchor.constraint(equalTo: topAnchor),
            moveButton.bottomAnchor.constraint(equalTo: bottomAnchor),
            moveButton.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.5),

            copyButton.trailingAnchor.constraint(equalTo: trailingAnchor),
            copyButton.topAnchor.constraint(equalTo: topAnchor),
            copyButton.bottomAnchor.constraint(equalTo: bottomAnchor),
            copyButton.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.5)
        ])

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(externalModeChanged),
            name: .shelfTransferModeDidChange,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func configureSegmentButton(_ button: NSButton, title: String, tag: Int) {
        button.bezelStyle = .inline
        button.isBordered = false
        button.title = title
        button.font = .systemFont(ofSize: 11, weight: .medium)
        button.tag = tag
        button.target = self
        button.action = #selector(segmentTapped(_:))
        button.translatesAutoresizingMaskIntoConstraints = false
        button.contentTintColor = .labelColor
    }

    @objc private func segmentTapped(_ sender: NSButton) {
        let mode: TransferMode = sender.tag == 0 ? .move : .copy
        guard ShelfSettings.transferMode != mode else { return }
        ShelfSettings.transferMode = mode
        syncSelection(animated: true)
        onChange?(mode)
    }

    @objc private func externalModeChanged() {
        syncSelection(animated: true)
    }

    private func syncSelection(animated: Bool) {
        let isMove = ShelfSettings.transferMode == .move

        moveButton.contentTintColor = isMove ? .white : .labelColor
        copyButton.contentTintColor = isMove ? .labelColor : .white

        let targetOffset: CGFloat = isMove ? 1 : (bounds.width / 2)

        guard animated else {
            sliderLeadingConstraint?.constant = targetOffset
            layoutSubtreeIfNeeded()
            return
        }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            context.allowsImplicitAnimation = true
            self.sliderLeadingConstraint?.animator().constant = targetOffset
            self.layoutSubtreeIfNeeded()
        }
    }
}