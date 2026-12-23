import AppKit
import SwiftUI

@main
struct DiskSlimAIApp: App {
    @NSApplicationDelegateAdaptor(DiskSlimAppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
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

    func applicationDidFinishLaunching(_ notification: Notification) {
        CopyProtectionGuard.engageRuntimeAntiDebuggerIfPackaged()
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

        // Close popover cleanly when clicking outside (unless a system file panel is active)
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self, self.popover.isShown, NSApp.modalWindow == nil else { return }
            self.popover.performClose(nil)
        }

        // Open the top-bar popover automatically right after launch so double-clicking the Desktop app gives instant visual feedback!
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self, !self.popover.isShown else { return }
            self.showPopover()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPopover()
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
        if let button = item.button {
            button.imagePosition = .imageLeading
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.toolTip = "DiskSlim AI — Apple Silicon & KI-Speicherplatz-Retter"
        }
        self.statusItem = item
        updateStatusButton(tone: .optimal, liveText: " …", tooltip: "DiskSlim AI")
    }

    private func updateStatusButton(tone: TopBarHealthTone, liveText: String, tooltip: String) {
        guard let button = statusItem?.button else { return }
        button.toolTip = tooltip

        let nsColor: NSColor
        let symbolName: String
        switch tone {
        case .optimal:
            nsColor = .systemTeal
            symbolName = "externaldrive.fill.badge.checkmark"
        case .attention:
            nsColor = .systemOrange
            symbolName = "externaldrive.fill.badge.plus"
        case .lowDisk:
            nsColor = .systemRed
            symbolName = "externaldrive.fill.trianglebadge.exclamationmark"
        }

        let symbolConfig = NSImage.SymbolConfiguration(pointSize: 13.5, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [nsColor]))

        if let baseImage = NSImage(systemSymbolName: symbolName, accessibilityDescription: "DiskSlim AI"),
           let configured = baseImage.withSymbolConfiguration(symbolConfig) {
            configured.isTemplate = false
            button.image = configured
        }

        let font = NSFont.monospacedDigitSystemFont(ofSize: 11.0, weight: .medium)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.labelColor,
        ]
        button.attributedTitle = NSAttributedString(string: liveText, attributes: attrs)
    }

    private func showPopover() {
        guard let button = statusItem?.button else { return }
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
                .frame(minWidth: 820, idealWidth: 940, minHeight: 650, idealHeight: 720)
        )
        let win = NSWindow(contentViewController: hosting)
        win.title = "DiskSlim AI v1.1 — Storage Cleaner, MacGuardian Co-Pilot & Data Recovery"
        win.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        win.setContentSize(NSSize(width: 940, height: 720))
        win.center()
        win.isReleasedWhenClosed = false
        self.detachedWindow = win
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }
}
