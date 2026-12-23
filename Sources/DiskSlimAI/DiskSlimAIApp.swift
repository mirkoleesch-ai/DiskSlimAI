import AppKit
import SwiftUI

@main
struct DiskSlimAIApp: App {
    @StateObject private var vm = DiskSlimViewModel()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("DiskSlim AI", id: "main-window") {
            MainDashboardView(vm: vm)
                .frame(minWidth: 900, idealWidth: 980, minHeight: 610, idealHeight: 660)
                .task {
                    await vm.bootstrap()
                }
        }
        .defaultSize(width: 980, height: 660)

        MenuBarExtra {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: "externaldrive.fill.badge.checkmark")
                        .foregroundStyle(.teal)
                    Text("DiskSlim AI")
                        .font(.system(size: 13, weight: .bold))
                    Spacer()
                    Text("\(vm.volumeOverview.formattedAvailable) free")
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.teal)
                }

                if vm.totalReclaimableBytes > 0 {
                    Text("\(vm.formattedBytes(vm.totalReclaimableBytes)) safely reclaimable")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }

                Divider()

                Button(vm.lang == .de ? "DiskSlim AI Hauptfenster öffnen" : "Open DiskSlim AI Window") {
                    NSApp.activate(ignoringOtherApps: true)
                    openWindow(id: "main-window")
                }

                Button(L10n.tr("scan_now", lang: vm.lang)) {
                    Task { await vm.runDeepScan() }
                }

                Divider()

                Button(vm.lang == .de ? "Beenden" : "Quit DiskSlim AI") {
                    NSApplication.shared.terminate(nil)
                }
            }
            .padding(12)
            .frame(width: 260)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "internaldrive")
                Text(vm.volumeOverview.formattedAvailable)
            }
        }
    }
}
