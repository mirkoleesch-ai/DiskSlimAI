import AppKit
import SwiftUI

@main
enum DiskSlimMain {
    static func main() {
        MainActor.assumeIsolated {
            let app = NSApplication.shared
            let delegate = DiskSlimAppDelegate()
            app.delegate = delegate
            withExtendedLifetime(delegate) {
                app.run()
            }
        }
    }
}

@MainActor
final class DiskSlimAppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private let popover = NSPopover()
    private var detachedWindow: NSWindow?
    private let viewModel = DiskSlimViewModel()
    private var eventMonitor: Any?
    private var forceIconOnlyForNotch = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if !MAC_APP_STORE
        CopyProtectionGuard.engageRuntimeAntiDebuggerIfPackaged()
        #endif
        NSApp.setActivationPolicy(.accessory)

        setupPopover()
        setupStatusItem()

        viewModel.onTopBarUpdate = { [weak self] tone, liveText, tooltip in
            self?.updateStatusButton(tone: tone, liveText: liveText, tooltip: tooltip)
        }
        viewModel.onOpenDetachedWindow = { [weak self] in
            self?.openDetachedDesktopWindow()
        }

        viewModel.startTopBarMonitoring()

        // Close popover cleanly when clicking outside (unless a modal file picker is open)
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self, self.popover.isShown, NSApp.modalWindow == nil else { return }
            self.popover.performClose(nil)
        }

        // Verify Notch visibility & give instant visual feedback right after launch
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.40) { [weak self] in
            guard let self else { return }
            self.verifyNotchVisibilityAndShowInitialUI()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if isStatusButtonVisibleInMenuBar() {
            showPopover()
        } else {
            openDetachedDesktopWindow()
        }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    private func setupPopover() {
        popover.contentSize = NSSize(width: 690, height: 700)
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(
            rootView: MainDashboardView(vm: viewModel, isPopoverMode: true)
                .frame(width: 690, height: 700)
        )
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "DiskSlimAITopBarItemV2"
        item.isVisible = true
        if let button = item.button {
            button.imagePosition = .imageLeading
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.toolTip = "DiskSlim AI — Apple Silicon & KI-Speicherplatz-Retter"
        }
        self.statusItem = item
        updateStatusButton(tone: .optimal, liveText: " …", tooltip: "DiskSlim AI")
    }

    /// Checks whether macOS WindowServer actually renders our `NSStatusItem` visibly to the right of any MacBook Camera Notch.
    private func isStatusButtonVisibleInMenuBar() -> Bool {
        guard let button = statusItem?.button,
              let win = button.window else { return false }
        if !win.occlusionState.contains(.visible) {
            return false
        }
        let frame = win.frame
        if frame.width <= 1 || frame.origin.x <= 0 {
            return false
        }
        if let screen = win.screen ?? NSScreen.main,
           screen.safeAreaInsets.top > 0,
           let rightArea = screen.auxiliaryTopRightArea {
            // Must sit strictly inside the visible right-of-notch menu bar region!
            if frame.minX < rightArea.minX - 2 {
                return false
            }
        }
        return true
    }

    private func verifyNotchVisibilityAndShowInitialUI() {
        if !isStatusButtonVisibleInMenuBar() && !forceIconOnlyForNotch {
            // Step 1: Compact text collided with MacBook Camera Notch -> auto-shrink to slim 22px icon so it fits in top bar!
            forceIconOnlyForNotch = true
            viewModel.notifyTopBar()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) { [weak self] in
                guard let self else { return }
                if self.isStatusButtonVisibleInMenuBar() {
                    self.showPopover()
                } else {
                    // Top bar is 100% full right up to the notch -> open Desktop Window so user sees DiskSlim AI immediately!
                    self.openDetachedDesktopWindow()
                }
            }
        } else if isStatusButtonVisibleInMenuBar() {
            showPopover()
        } else {
            openDetachedDesktopWindow()
        }
    }

    private func updateStatusButton(tone: TopBarHealthTone, liveText: String, tooltip: String) {
        guard let button = statusItem?.button else { return }
        button.toolTip = tooltip

        let nsColor: NSColor
        let symbolName: String
        switch tone {
        case .optimal:
            // Arctic Glacier Cyan (#0EA5E9) — clean, airy storage signature distinct from MacGuardian & DictateBar
            nsColor = NSColor(calibratedRed: 0x0E / 255.0, green: 0xA5 / 255.0, blue: 0xE9 / 255.0, alpha: 1.0)
            symbolName = "internaldrive.fill"
        case .attention:
            nsColor = .systemOrange
            symbolName = "externaldrive.fill.badge.plus"
        case .lowDisk:
            nsColor = .systemRed
            symbolName = "externaldrive.fill.trianglebadge.exclamationmark"
        }

        let symbolConfig = NSImage.SymbolConfiguration(pointSize: 13.0, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [nsColor]))

        if let baseImage = NSImage(systemSymbolName: symbolName, accessibilityDescription: "DiskSlim AI"),
           let configured = baseImage.withSymbolConfiguration(symbolConfig) {
            configured.isTemplate = false
            button.image = configured
        }

        if forceIconOnlyForNotch {
            button.title = ""
            button.imagePosition = .imageOnly
        } else {
            button.imagePosition = .imageLeading
            let font = NSFont.monospacedDigitSystemFont(ofSize: 11.0, weight: .semibold)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: NSColor.labelColor,
            ]
            button.attributedTitle = NSAttributedString(string: liveText, attributes: attrs)

            // Re-check after layout in case dynamic width pushed item behind MacBook notch
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                guard let self, !self.forceIconOnlyForNotch else { return }
                if !self.isStatusButtonVisibleInMenuBar() {
                    self.forceIconOnlyForNotch = true
                    self.updateStatusButton(tone: tone, liveText: liveText, tooltip: tooltip)
                }
            }
        }
    }

    private func showPopover() {
        guard let button = statusItem?.button, isStatusButtonVisibleInMenuBar() else {
            openDetachedDesktopWindow()
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        if !popover.isShown {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
        popover.contentViewController?.view.window?.makeKey()
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        if popover.isShown {
            popover.performClose(sender)
        } else {
            showPopover()
        }
    }

    private func openDetachedDesktopWindow() {
        if popover.isShown {
            popover.performClose(nil)
        }
        if let win = detachedWindow {
            NSApp.activate(ignoringOtherApps: true)
            win.makeKeyAndOrderFront(nil)
            return
        }
        let hosting = NSHostingController(
            rootView: MainDashboardView(vm: viewModel, isPopoverMode: false)
                .frame(minWidth: 820, idealWidth: 940, minHeight: 660, idealHeight: 720)
        )
        let win = NSWindow(contentViewController: hosting)
        win.title = "DiskSlim AI — Storage Cleaner, Drive Selector & Data Recovery"
        win.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        win.titlebarAppearsTransparent = true
        win.isOpaque = false
        win.backgroundColor = .clear
        win.setContentSize(NSSize(width: 940, height: 720))
        win.center()
        win.isReleasedWhenClosed = false
        self.detachedWindow = win
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }
}
