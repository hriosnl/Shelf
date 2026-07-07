import AppKit

final class ShelfViewController: NSViewController, NSDraggingSource {
    weak var controller: ShelfController? {
        didSet { scrollView.controller = controller }
    }

    private let visualEffectView = NSVisualEffectView()
    private let headerDragView = WindowDragView()
    private let footerDragView = WindowDragView()
    private let titleLabel = PassThroughLabel(labelWithString: "Shelf")
    private let countLabel = NSTextField(labelWithString: "Drop files here")
    private let scrollView = ShelfScrollView()
    private let itemsContainer = ShelfItemsContainer()
    private let shareButton = NSButton()
    private let clearButton = NSButton()
    private let closeButton = NSButton()
    private let transferModeToggle = TransferModeToggle()
    private var itemViews: [ShelfItemView] = []
    private var draggedItems: [ShelfItem] = []
    private var itemsWidthConstraint: NSLayoutConstraint?

    var shareAnchorView: NSView { shareButton }

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 300, height: 188))
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        configureChrome()
        configureItemsArea()
        configureFooter()
        reload(items: [])
    }

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            controller?.hide()
            return
        }
        super.keyDown(with: event)
    }

    func reload(items: [ShelfItem]) {
        for rowView in itemsContainer.arrangedSubviews {
            itemsContainer.removeArrangedSubview(rowView)
            rowView.removeFromSuperview()
        }
        itemViews.removeAll()

        for item in items {
            let rowView = ShelfItemRowView(item: item)
            rowView.onRemove = { [weak self] removedItem in
                self?.controller?.remove(item: removedItem)
            }
            rowView.onBeginDrag = { [weak self] view, event in
                self?.beginDraggingAllItems(from: view, event: event)
            }
            itemsContainer.addArrangedSubview(rowView)
            itemViews.append(rowView.cardView)
        }

        updateItemsContainerWidth(for: items.count)

        let count = items.count
        if count == 0 {
            countLabel.stringValue = "Drop files, folders, or web images"
        } else if count == 1 {
            countLabel.stringValue = "1 item"
        } else {
            countLabel.stringValue = "\(count) items"
        }

        shareButton.isEnabled = !items.isEmpty
        clearButton.isEnabled = !items.isEmpty
    }

    private func updateItemsContainerWidth(for count: Int) {
        let itemWidth: CGFloat = ShelfItemRowView.rowWidth
        let spacing: CGFloat = 10
        let padding: CGFloat = 8
        let contentWidth = CGFloat(count) * itemWidth + CGFloat(max(0, count - 1)) * spacing + padding
        let width = max(contentWidth, 1)

        if let itemsWidthConstraint {
            itemsWidthConstraint.constant = width
        } else {
            let constraint = itemsContainer.widthAnchor.constraint(equalToConstant: width)
            constraint.isActive = true
            itemsWidthConstraint = constraint
        }
    }

    private func configureChrome() {
        visualEffectView.material = .hudWindow
        visualEffectView.state = .active
        visualEffectView.blendingMode = .behindWindow
        visualEffectView.wantsLayer = true
        visualEffectView.layer?.cornerRadius = 14
        visualEffectView.layer?.masksToBounds = true
        visualEffectView.translatesAutoresizingMaskIntoConstraints = false

        headerDragView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLabel.textColor = .labelColor
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        closeButton.bezelStyle = .inline
        closeButton.isBordered = false
        closeButton.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: "Close")
        closeButton.contentTintColor = .secondaryLabelColor
        closeButton.target = self
        closeButton.action = #selector(closeShelf)
        closeButton.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(visualEffectView)
        view.addSubview(headerDragView)
        view.addSubview(titleLabel)
        view.addSubview(closeButton)

        NSLayoutConstraint.activate([
            visualEffectView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            visualEffectView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            visualEffectView.topAnchor.constraint(equalTo: view.topAnchor),
            visualEffectView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            headerDragView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerDragView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            headerDragView.topAnchor.constraint(equalTo: view.topAnchor),
            headerDragView.heightAnchor.constraint(equalToConstant: 36),

            closeButton.topAnchor.constraint(equalTo: view.topAnchor, constant: 10),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -10),
            closeButton.widthAnchor.constraint(equalToConstant: 20),
            closeButton.heightAnchor.constraint(equalToConstant: 20),

            titleLabel.centerYAnchor.constraint(equalTo: closeButton.centerYAnchor),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14)
        ])
    }

    private func configureItemsArea() {
        scrollView.drawsBackground = false
        scrollView.hasHorizontalScroller = false
        scrollView.hasVerticalScroller = false
        scrollView.borderType = .noBorder
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        itemsContainer.orientation = .horizontal
        itemsContainer.alignment = .centerY
        itemsContainer.spacing = 10
        itemsContainer.edgeInsets = NSEdgeInsets(top: 6, left: 4, bottom: 0, right: 4)
        itemsContainer.clipsToBounds = false
        itemsContainer.translatesAutoresizingMaskIntoConstraints = false

        scrollView.documentView = itemsContainer
        scrollView.contentView.clipsToBounds = false

        view.addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            scrollView.topAnchor.constraint(equalTo: headerDragView.bottomAnchor, constant: 6),
            scrollView.heightAnchor.constraint(equalToConstant: 78),

            itemsContainer.heightAnchor.constraint(equalTo: scrollView.heightAnchor)
        ])
    }

    private func configureFooter() {
        footerDragView.translatesAutoresizingMaskIntoConstraints = false

        countLabel.font = .systemFont(ofSize: 11)
        countLabel.textColor = .secondaryLabelColor
        countLabel.lineBreakMode = .byTruncatingTail
        countLabel.translatesAutoresizingMaskIntoConstraints = false

        transferModeToggle.translatesAutoresizingMaskIntoConstraints = false

        configureFooterButton(shareButton, title: "Share", symbol: "square.and.arrow.up", action: #selector(shareItems))
        configureFooterButton(clearButton, title: "Clear", symbol: "trash", action: #selector(clearShelf))

        view.addSubview(countLabel)
        view.addSubview(footerDragView)
        view.addSubview(transferModeToggle)
        view.addSubview(shareButton)
        view.addSubview(clearButton)

        NSLayoutConstraint.activate([
            countLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            countLabel.topAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: 8),

            footerDragView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            footerDragView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            footerDragView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            footerDragView.heightAnchor.constraint(equalToConstant: 40),

            transferModeToggle.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            transferModeToggle.centerYAnchor.constraint(equalTo: footerDragView.centerYAnchor),

            clearButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            clearButton.centerYAnchor.constraint(equalTo: footerDragView.centerYAnchor),

            shareButton.trailingAnchor.constraint(equalTo: clearButton.leadingAnchor, constant: -8),
            shareButton.centerYAnchor.constraint(equalTo: footerDragView.centerYAnchor),

            countLabel.trailingAnchor.constraint(lessThanOrEqualTo: shareButton.leadingAnchor, constant: -8)
        ])
    }

    private func beginDraggingAllItems(from sourceView: ShelfItemView, event: NSEvent) {
        guard let controller, !controller.items.isEmpty, sourceView.window != nil else { return }

        draggedItems = controller.items
        let urls = draggedItems.map(\.url)

        let dragFrame = dragFrame(for: sourceView, event: event, in: view)
        let dragImage = sourceView.dragImage

        let draggingItems: [NSDraggingItem] = urls.enumerated().map { index, url in
            let draggingItem = NSDraggingItem(pasteboardWriter: url as NSURL)
            draggingItem.setDraggingFrame(dragFrame, contents: index == 0 ? dragImage : nil)
            return draggingItem
        }

        setDragVisualState(active: true, sourceView: sourceView)
        NSCursor.closedHand.push()

        view.beginDraggingSession(with: draggingItems, event: event, source: self)
    }

    private func dragFrame(for sourceView: ShelfItemView, event: NSEvent, in hostView: NSView) -> NSRect {
        let thumbnailView = sourceView.thumbnailView
        let size = thumbnailView.bounds.size
        let mouseInHost = hostView.convert(event.locationInWindow, from: nil)

        guard size.width > 0, size.height > 0 else {
            return NSRect(
                x: mouseInHost.x - 22,
                y: mouseInHost.y - 22,
                width: 44,
                height: 44
            )
        }

        let thumbInHost = thumbnailView.convert(thumbnailView.bounds, to: hostView)
        let grabOffset = NSPoint(
            x: mouseInHost.x - thumbInHost.origin.x,
            y: mouseInHost.y - thumbInHost.origin.y
        )

        return NSRect(
            x: mouseInHost.x - grabOffset.x,
            y: mouseInHost.y - grabOffset.y,
            width: size.width,
            height: size.height
        )
    }

    private func setDragVisualState(active: Bool, sourceView: ShelfItemView? = nil) {
        for itemView in itemViews {
            itemView.setDraggingHighlight(active, isSource: itemView === sourceView)
        }
    }

    func draggingSession(_ session: NSDraggingSession, willBeginAt screenPoint: NSPoint) {
        setDragVisualState(active: true)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        switch ShelfSettings.transferMode {
        case .move:
            return [.move, .copy]
        case .copy:
            return .copy
        }
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        defer {
            setDragVisualState(active: false)
            NSCursor.pop()
            draggedItems.removeAll()
        }

        guard operation != [], !draggedItems.isEmpty else { return }

        if ShelfSettings.transferMode == .move, operation == .move {
            controller?.remove(items: draggedItems, hideWhenEmpty: false)
        }
    }

    private func configureFooterButton(_ button: NSButton, title: String, symbol: String, action: Selector) {
        button.bezelStyle = .accessoryBarAction
        button.title = title
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        button.imagePosition = .imageLeading
        button.target = self
        button.action = action
        button.translatesAutoresizingMaskIntoConstraints = false
    }

    @objc private func closeShelf() {
        controller?.hide()
    }

    @objc private func clearShelf() {
        controller?.clear()
    }

    @objc private func shareItems(_ sender: NSButton) {
        guard let controller else { return }
        let urls = controller.items.map(\.url)
        guard !urls.isEmpty else { return }

        let picker = NSSharingServicePicker(items: urls)
        picker.delegate = self
        picker.show(relativeTo: sender.bounds, of: sender, preferredEdge: .maxY)
    }
}

extension ShelfViewController: NSSharingServicePickerDelegate {
    func sharingServicePicker(_ sharingServicePicker: NSSharingServicePicker, delegateFor sharingService: NSSharingService) -> NSSharingServiceDelegate? {
        nil
    }
}

final class ShelfItemsContainer: NSStackView {
    override func hitTest(_ point: NSPoint) -> NSView? {
        for subview in arrangedSubviews.reversed() {
            let pointInSubview = convert(point, to: subview)
            if let hit = subview.hitTest(pointInSubview) {
                return hit
            }
        }
        return nil
    }
}

final class ShelfScrollView: NSScrollView {
    weak var controller: ShelfController?
    private weak var activeItemView: ShelfItemView?
    private var isForwardingMouseEvent = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes([.fileURL, .URL, .png, .tiff])
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        registerForDraggedTypes([.fileURL, .URL, .png, .tiff])
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard bounds.contains(point), let documentView else { return super.hitTest(point) }
        let pointInClip = contentView.convert(point, from: self)
        guard contentView.bounds.contains(pointInClip) else { return super.hitTest(point) }
        let pointInDoc = documentView.convert(pointInClip, from: contentView)
        if let hit = documentView.hitTest(pointInDoc) {
            return hit
        }
        return super.hitTest(point)
    }

    override func mouseDown(with event: NSEvent) {
        guard !isForwardingMouseEvent else { return }

        let point = convert(event.locationInWindow, from: nil)

        if let removeButton = removeButton(at: point) {
            isForwardingMouseEvent = true
            removeButton.performClick(nil)
            isForwardingMouseEvent = false
            return
        }

        guard let itemView = itemView(at: point) else {
            activeItemView = nil
            super.mouseDown(with: event)
            return
        }

        activeItemView = itemView
        isForwardingMouseEvent = true
        itemView.mouseDown(with: event)
        isForwardingMouseEvent = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard !isForwardingMouseEvent, let itemView = activeItemView else {
            super.mouseDragged(with: event)
            return
        }

        isForwardingMouseEvent = true
        itemView.mouseDragged(with: event)
        isForwardingMouseEvent = false
    }

    override func mouseUp(with event: NSEvent) {
        guard !isForwardingMouseEvent, let itemView = activeItemView else {
            super.mouseUp(with: event)
            return
        }

        isForwardingMouseEvent = true
        itemView.mouseUp(with: event)
        isForwardingMouseEvent = false
        activeItemView = nil
    }

    private func hitView(at point: NSPoint) -> NSView? {
        guard let documentView else { return nil }
        let pointInClip = contentView.convert(point, from: self)
        guard contentView.bounds.contains(pointInClip) else { return nil }
        let pointInDoc = documentView.convert(pointInClip, from: contentView)
        return documentView.hitTest(pointInDoc)
    }

    private func removeButton(at point: NSPoint) -> ShelfRemoveButton? {
        var view: NSView? = hitView(at: point)
        while let current = view {
            if let button = current as? ShelfRemoveButton {
                return button
            }
            if current === documentView {
                break
            }
            view = current.superview
        }
        return nil
    }

    private func itemView(at point: NSPoint) -> ShelfItemView? {
        var view: NSView? = hitView(at: point)
        while let current = view {
            if let itemView = current as? ShelfItemView {
                return itemView
            }
            if let rowView = current as? ShelfItemRowView {
                return rowView.cardView
            }
            if current === documentView {
                break
            }
            view = current.superview
        }
        return nil
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        highlight(true)
        return PasteboardReader.acceptedDragOperations(for: sender.draggingPasteboard)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        PasteboardReader.acceptedDragOperations(for: sender.draggingPasteboard)
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        highlight(false)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        highlight(false)
        let urls = PasteboardReader.urls(from: sender.draggingPasteboard)
        controller?.add(urls: urls)
        return !urls.isEmpty
    }

    private func highlight(_ on: Bool) {
        contentView.wantsLayer = true
        contentView.layer?.cornerRadius = 10
        contentView.layer?.backgroundColor = on
            ? NSColor.selectedContentBackgroundColor.withAlphaComponent(0.18).cgColor
            : nil
    }
}

final class ShelfRemoveButton: NSButton {
    override func hitTest(_ point: NSPoint) -> NSView? {
        bounds.insetBy(dx: -6, dy: -6).contains(point) ? self : nil
    }
}

final class ShelfItemRowView: NSView {
    static let cardWidth: CGFloat = 72
    static let rowWidth: CGFloat = 72

    let cardView: ShelfItemView
    private let removeButton = ShelfRemoveButton()

    var onRemove: ((ShelfItem) -> Void)?
    var onBeginDrag: ((ShelfItemView, NSEvent) -> Void)?

    init(item: ShelfItem) {
        cardView = ShelfItemView(item: item)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        configure()
    }

    required init?(coder: NSCoder) {
        nil
    }

    private func configure() {
        clipsToBounds = false

        removeButton.bezelStyle = .inline
        removeButton.isBordered = false
        removeButton.image = NSImage(systemSymbolName: "minus.circle.fill", accessibilityDescription: "Remove")
        removeButton.contentTintColor = .secondaryLabelColor
        removeButton.target = self
        removeButton.action = #selector(handleRemove(_:))
        removeButton.translatesAutoresizingMaskIntoConstraints = false
        removeButton.wantsLayer = true
        removeButton.layer?.zPosition = 10

        cardView.onBeginDrag = { [weak self] view, event in
            self?.onBeginDrag?(view, event)
        }

        addSubview(cardView)
        addSubview(removeButton)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: Self.rowWidth),

            cardView.leadingAnchor.constraint(equalTo: leadingAnchor),
            cardView.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            cardView.bottomAnchor.constraint(equalTo: bottomAnchor),
            cardView.trailingAnchor.constraint(equalTo: trailingAnchor),

            removeButton.widthAnchor.constraint(equalToConstant: 18),
            removeButton.heightAnchor.constraint(equalToConstant: 18),
            removeButton.centerXAnchor.constraint(equalTo: cardView.trailingAnchor, constant: 1),
            removeButton.centerYAnchor.constraint(equalTo: cardView.topAnchor)
        ])
    }

    @objc private func handleRemove(_ sender: NSButton) {
        onRemove?(cardView.item)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let pointInButton = convert(point, to: removeButton)
        if removeButton.hitTest(pointInButton) != nil {
            return removeButton
        }

        let pointInCard = convert(point, to: cardView)
        if let hit = cardView.hitTest(pointInCard) {
            return hit
        }

        return nil
    }
}

final class ShelfItemView: NSView {
    let item: ShelfItem
    var onBeginDrag: ((ShelfItemView, NSEvent) -> Void)?

    let thumbnailView = NSImageView()

    init(item: ShelfItem) {
        self.item = item
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        toolTip = item.displayName
        configure()
        loadThumbnail()
    }

    required init?(coder: NSCoder) {
        nil
    }

    private func configure() {
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.backgroundColor = Self.normalBackground

        thumbnailView.imageScaling = .scaleProportionallyUpOrDown
        thumbnailView.translatesAutoresizingMaskIntoConstraints = false

        addSubview(thumbnailView)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: ShelfItemRowView.cardWidth),

            thumbnailView.centerXAnchor.constraint(equalTo: centerXAnchor),
            thumbnailView.centerYAnchor.constraint(equalTo: centerYAnchor),
            thumbnailView.widthAnchor.constraint(equalToConstant: 52),
            thumbnailView.heightAnchor.constraint(equalToConstant: 52)
        ])
    }

    private func loadThumbnail() {
        ThumbnailLoader.thumbnail(for: item.url, size: CGSize(width: 52, height: 52)) { [weak self] image in
            self?.thumbnailView.image = image
        }
    }

    var dragImage: NSImage? { thumbnailView.image }

    private static let normalBackground = NSColor.quaternaryLabelColor.withAlphaComponent(0.25).cgColor

    private var dragStartPoint: NSPoint?
    private var didBeginDrag = false

    func setDraggingHighlight(_ active: Bool, isSource: Bool = false) {
        wantsLayer = true
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            if active {
                layer?.borderWidth = 2
                layer?.borderColor = NSColor.controlAccentColor.cgColor
                layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(isSource ? 0.24 : 0.14).cgColor
                animator().alphaValue = isSource ? 1 : 0.82
            } else {
                layer?.borderWidth = 0
                layer?.borderColor = nil
                layer?.backgroundColor = Self.normalBackground
                animator().alphaValue = 1
            }
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        bounds.contains(point) ? self : nil
    }

    override func mouseDown(with event: NSEvent) {
        guard event.clickCount == 1 else { return }
        dragStartPoint = convert(event.locationInWindow, from: nil)
        didBeginDrag = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard !didBeginDrag, let start = dragStartPoint else { return }
        let current = convert(event.locationInWindow, from: nil)
        let distance = hypot(current.x - start.x, current.y - start.y)
        if distance > 2, distance <= 4 {
            setDraggingHighlight(true, isSource: true)
        }
        guard distance > 4 else { return }
        didBeginDrag = true
        onBeginDrag?(self, event)
    }

    override func mouseUp(with event: NSEvent) {
        if !didBeginDrag {
            setDraggingHighlight(false)
        }
        dragStartPoint = nil
        didBeginDrag = false
    }
}