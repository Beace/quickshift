import AppKit
import SwiftUI

final class LauncherPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

private final class CardPassthroughContainerView: NSView {
    let cardView: NSView
    private let shadowLayer = CALayer()

    init(frame: NSRect, cardView: NSView) {
        self.cardView = cardView
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.masksToBounds = false

        // Crisp ambient elevation shadow updated synchronously in CATransaction
        // without triggering WindowServer setFrame/hasShadow resize flicker.
        shadowLayer.backgroundColor = NSColor.clear.cgColor
        shadowLayer.shadowColor = NSColor.black.cgColor
        shadowLayer.shadowOffset = CGSize(width: 0, height: -12)
        shadowLayer.shadowRadius = 22
        shadowLayer.shadowOpacity = 0.24
        layer?.addSublayer(shadowLayer)

        addSubview(cardView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func updateCardLayout(height: CGFloat, cornerRadius: CGFloat, isDark: Bool, shadowOpacity: Float) {
        let clampedHeight = min(height, LauncherLayout.maxCardHeight)
        let originY = bounds.height - LauncherLayout.shadowTopPadding - clampedHeight
        let cardFrame = NSRect(
            x: LauncherLayout.shadowHorizontalPadding,
            y: originY,
            width: LauncherLayout.width,
            height: clampedHeight
        )

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        cardView.frame = cardFrame
        let path = CGPath(
            roundedRect: cardFrame,
            cornerWidth: cornerRadius,
            cornerHeight: cornerRadius,
            transform: nil
        )
        shadowLayer.shadowPath = path
        shadowLayer.shadowOpacity = shadowOpacity
        shadowLayer.shadowRadius = isDark ? 26 : 20
        shadowLayer.shadowOffset = CGSize(width: 0, height: isDark ? -14 : -11)

        if #available(macOS 26.0, *), let glassView = cardView as? NSGlassEffectView {
            glassView.cornerRadius = cornerRadius
            glassView.contentView?.frame = glassView.bounds
        } else if let effectView = cardView as? NSVisualEffectView {
            effectView.layer?.cornerRadius = cornerRadius
            effectView.layer?.cornerCurve = .continuous
            effectView.maskImage = LauncherWindowController.makeRoundedMask(cornerRadius: cornerRadius)
            effectView.subviews.forEach { $0.frame = effectView.bounds }
        } else {
            cardView.layer?.cornerRadius = cornerRadius
            cardView.layer?.cornerCurve = .continuous
            cardView.subviews.forEach { $0.frame = cardView.bounds }
        }

        CATransaction.commit()
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        guard cardView.frame.contains(local) else {
            return nil
        }
        return super.hitTest(point)
    }
}

final class LauncherWindowController: NSObject, NSWindowDelegate {
    private let panel: LauncherPanel
    private let containerView: CardPassthroughContainerView
    private let cardSurfaceView: NSView
    private let hostingView: NSHostingView<LauncherView>
    private let viewModel: LauncherViewModel

    private static let savedPositionXKey = "customPanelRelativeCenterX"
    private static let savedPositionTopYKey = "customPanelRelativeTopY"

    private var previousApp: NSRunningApplication?
    private var isVisibleOnScreen: Bool = false
    private var isPositioningProgrammatically: Bool = false
    private var appearanceObservation: NSKeyValueObservation?
    private var reduceTransparencyObserver: NSObjectProtocol?

    init(viewModel: LauncherViewModel) {
        self.viewModel = viewModel

        let initialRect = NSRect(
            x: 0,
            y: 0,
            width: LauncherLayout.windowWidth,
            height: LauncherLayout.windowHeight
        )
        let panel = LauncherPanel(
            contentRect: initialRect,
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .transient,
            .ignoresCycle,
        ]
        panel.animationBehavior = .none

        let hostingView = NSHostingView(rootView: LauncherView(viewModel: viewModel, onDismiss: {}))
        hostingView.sizingOptions = []
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        hostingView.autoresizingMask = [.width, .height]

        let surface = Self.makeCardSurface(hostingView: hostingView, cornerRadius: viewModel.theme.cornerRadius)
        let container = CardPassthroughContainerView(frame: initialRect, cardView: surface)

        self.panel = panel
        self.hostingView = hostingView
        self.cardSurfaceView = surface
        self.containerView = container
        super.init()

        self.hostingView.rootView = LauncherView(
            viewModel: viewModel,
            onDismiss: { [weak self] in
                self?.hide(restoreFocus: true)
            }
        )

        panel.contentView = container
        panel.delegate = self

        viewModel.onRequestDismiss = { [weak self] in
            self?.hide(restoreFocus: false)
        }
        viewModel.onLayoutChange = { [weak self] in
            self?.syncCardLayout()
        }

        appearanceObservation = panel.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.syncCardLayout()
            }
        }
        reduceTransparencyObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.syncCardLayout()
            }
        }

        syncCardLayout()
    }

    private static func makeCardSurface(hostingView: NSView, cornerRadius: CGFloat) -> NSView {
        if #available(macOS 26.0, *), !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency {
            // Genuine macOS 26 Liquid Glass (identical backing engine to native Spotlight).
            let glassView = NSGlassEffectView(frame: NSRect(x: 0, y: 0, width: LauncherLayout.width, height: LauncherLayout.searchBarHeight))
            glassView.style = .regular
            glassView.cornerRadius = cornerRadius
            glassView.tintColor = nil
            glassView.contentView = hostingView
            return glassView
        }

        let effectView = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: LauncherLayout.width, height: LauncherLayout.searchBarHeight))
        effectView.material = .hudWindow
        effectView.blendingMode = .behindWindow
        effectView.state = .active
        effectView.isEmphasized = true
        effectView.wantsLayer = true
        effectView.layer?.cornerRadius = cornerRadius
        effectView.layer?.cornerCurve = .continuous
        effectView.layer?.masksToBounds = true
        effectView.maskImage = makeRoundedMask(cornerRadius: cornerRadius)
        hostingView.frame = effectView.bounds
        effectView.addSubview(hostingView)
        return effectView
    }

    static func makeRoundedMask(cornerRadius: CGFloat) -> NSImage {
        let edge = cornerRadius * 2 + 2
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            let path = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)
            NSColor.black.setFill()
            path.fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: cornerRadius, left: cornerRadius, bottom: cornerRadius, right: cornerRadius)
        image.resizingMode = .stretch
        return image
    }

    var isShown: Bool {
        panel.isVisible && isVisibleOnScreen
    }

    var hasCustomPosition: Bool {
        let defaults = UserDefaults.standard
        return defaults.object(forKey: Self.savedPositionXKey) != nil
            && defaults.object(forKey: Self.savedPositionTopYKey) != nil
    }

    func resetPosition() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: Self.savedPositionXKey)
        defaults.removeObject(forKey: Self.savedPositionTopYKey)
        if isShown {
            positionPanelOnActiveScreen()
        }
    }

    func toggle() {
        if isShown {
            hide(restoreFocus: true)
        } else {
            show()
        }
    }

    func show() {
        if let frontmost = NSWorkspace.shared.frontmostApplication,
           frontmost.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            previousApp = frontmost
        }

        viewModel.prepareForPresentation()
        positionPanelOnActiveScreen()
        syncCardLayout()

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        panel.alphaValue = 0.0
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        isVisibleOnScreen = true

        NSAnimationContext.runAnimationGroup { context in
            context.duration = reduceMotion ? 0.06 : 0.09
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1.0
        }
    }

    func hide(restoreFocus: Bool) {
        guard panel.isVisible || isVisibleOnScreen else { return }
        isVisibleOnScreen = false
        panel.orderOut(nil)

        if restoreFocus, let previousApp, !previousApp.isTerminated {
            previousApp.activate()
        }
        previousApp = nil
    }

    func windowDidResignKey(_ notification: Notification) {
        if isVisibleOnScreen {
            hide(restoreFocus: false)
        }
    }

    func windowDidMove(_ notification: Notification) {
        guard !isPositioningProgrammatically, isVisibleOnScreen else { return }
        saveCurrentRelativePosition()
    }

    private func saveCurrentRelativePosition() {
        let frame = panel.frame
        let cardCenter = NSPoint(
            x: frame.midX,
            y: frame.maxY - LauncherLayout.shadowTopPadding - LauncherLayout.searchBarHeight / 2
        )
        let screen = NSScreen.screens.first(where: { $0.frame.contains(cardCenter) })
            ?? panel.screen
            ?? NSScreen.main
        guard let visibleFrame = screen?.visibleFrame, visibleFrame.width > 0, visibleFrame.height > 0 else {
            return
        }

        let cardTopY = frame.maxY - LauncherLayout.shadowTopPadding
        let relativeCenterX = (frame.midX - visibleFrame.minX) / visibleFrame.width
        let relativeTopY = (visibleFrame.maxY - cardTopY) / visibleFrame.height

        let defaults = UserDefaults.standard
        defaults.set(Double(relativeCenterX), forKey: Self.savedPositionXKey)
        defaults.set(Double(relativeTopY), forKey: Self.savedPositionTopYKey)
    }

    private func syncCardLayout() {
        let hasQuery = !viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let showEmptyState = hasQuery && viewModel.matches.isEmpty && !viewModel.isScanning
        let showFooter = viewModel.selectedMatch != nil
        let theme = viewModel.theme
        let height = LauncherLayout.desiredHeight(
            matchCount: viewModel.matches.count,
            showEmptyState: showEmptyState,
            showFooter: showFooter,
            theme: theme
        )
        let radius = theme.cornerRadius
        let isDark = panel.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua

        containerView.updateCardLayout(
            height: height,
            cornerRadius: radius,
            isDark: isDark,
            shadowOpacity: theme.shadowOpacity(isDark: isDark)
        )

        // Apply per-theme elevated Liquid Glass tint so every livery pops over dark apps.
        if #available(macOS 26.0, *), let glassView = cardSurfaceView as? NSGlassEffectView {
            let reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
            glassView.tintColor = reduceTransparency
                ? NSColor.windowBackgroundColor
                : theme.glassTintColor(isDark: isDark)
        }
    }

    private func positionPanelOnActiveScreen() {
        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(mouseLocation) })
            ?? NSScreen.main
            ?? NSScreen.screens.first

        guard let visibleFrame = screen?.visibleFrame else { return }

        let defaults = UserDefaults.standard
        let targetCenterX: CGFloat
        let targetCardTopY: CGFloat

        if let savedX = defaults.object(forKey: Self.savedPositionXKey) as? Double,
           let savedTopY = defaults.object(forKey: Self.savedPositionTopYKey) as? Double {
            targetCenterX = visibleFrame.minX + visibleFrame.width * CGFloat(savedX)
            targetCardTopY = visibleFrame.maxY - visibleFrame.height * CGFloat(savedTopY)
        } else {
            targetCenterX = visibleFrame.midX
            // Default position: search bar top edge pinned at ~22% down from the top of the screen.
            targetCardTopY = visibleFrame.maxY - visibleFrame.height * 0.22
        }

        // Clamp so the search bar stays completely accessible even after display changes.
        let minCardCenterX = visibleFrame.minX + LauncherLayout.width / 2
        let maxCardCenterX = visibleFrame.maxX - LauncherLayout.width / 2
        let clampedCenterX = min(max(targetCenterX, minCardCenterX), maxCardCenterX).rounded()

        let minCardTopY = visibleFrame.minY + LauncherLayout.searchBarHeight + 12
        let maxCardTopY = visibleFrame.maxY - 6
        let clampedCardTopY = min(max(targetCardTopY, minCardTopY), maxCardTopY).rounded()

        let originX = clampedCenterX - LauncherLayout.windowWidth / 2
        let windowTopY = clampedCardTopY + LauncherLayout.shadowTopPadding
        let originY = windowTopY - LauncherLayout.windowHeight

        isPositioningProgrammatically = true
        panel.setFrame(
            NSRect(x: originX, y: originY, width: LauncherLayout.windowWidth, height: LauncherLayout.windowHeight),
            display: true
        )
        isPositioningProgrammatically = false
    }
}
