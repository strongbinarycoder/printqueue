import SwiftUI

struct PrinterView: View {
    let settings: AppSettings
    @Environment(PrinterStore.self) private var printer

    @State private var showStopConfirm = false
    @State private var cameraFull = false
    @State private var showNoPlayerAlert = false

    private var stateColor: Color { Theme.printerStateColor(printer.state) }
    private var isPrinting: Bool { printer.isPrinting }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                connectionBanner
                if let err = printer.lastError {
                    errorPanel(err)
                }
                if settings.rtspEnabled, settings.rtspURL != nil { rtspPanel }
                if printer.isConnected && isPrinting {
                    if let job = printer.job ?? jobFromStatus { jobPanel(job: job) }
                    telemetryPanel
                    controlsPanel
                } else if printer.isConnected {
                    idlePanel
                } else {
                    notConnectedPanel
                }
                if let storage = printer.storage?.storage_list.first { storagePanel(storage: storage) }
            }
            .padding()
            .readableWidth()
        }
        .background(Theme.bg)
        .refreshable { await printer.pollOnce(settings: settings) }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await printer.pollOnce(settings: settings) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
        .sheet(isPresented: $cameraFull) {
            if let data = printer.cameraImageData, let img = UIImage(data: data) {
                ZStack {
                    Color.black.ignoresSafeArea()
                    Image(uiImage: img).resizable().scaledToFit()
                }
                .onTapGesture { cameraFull = false }
            }
        }
    }

    private var jobFromStatus: PrusaLinkJobInfo? {
        guard let j = printer.status?.job else { return nil }
        return PrusaLinkJobInfo(id: j.id, state: printer.state, progress: j.progress, time_remaining: j.time_remaining, time_printing: j.time_printing, file: nil)
    }

    private var rtspPanel: some View {
        let url = settings.rtspURL!
        let vlcURL = settings.vlcCallbackURL
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "video.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.purple)
                    .frame(width: 32, height: 32)
                    .background(Theme.purple.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                VStack(alignment: .leading, spacing: 2) {
                    PQLabel(text: "Live Stream · RTSP")
                    Text("Camera Buddy3D").font(Mono.semibold(12)).foregroundStyle(Theme.text)
                }
                Spacer()
            }
            Text(url.absoluteString)
                .font(Mono.regular(10))
                .foregroundStyle(Theme.textMuted)
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.horizontal, 10).padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.bgRaised)
                .overlay(RoundedRectangle(cornerRadius: 2).stroke(Theme.border, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 2))
            HStack(spacing: 8) {
                Button {
                    openStream(url, vlcURL: vlcURL)
                } label: {
                    Label("Open in VLC", systemImage: "play.rectangle.fill")
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.purple)
                Button {
                    UIPasteboard.general.string = url.absoluteString
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                }
                .buttonStyle(.bordered)
                Spacer()
            }
        }
        .padding(14)
        .background(Theme.surface)
        .overlay(alignment: .leading) { Rectangle().fill(Theme.purple).frame(width: 3) }
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .alert("No RTSP player found", isPresented: $showNoPlayerAlert) {
            Button("Copy stream URL") { UIPasteboard.general.string = settings.rtspURL?.absoluteString }
            Button("OK", role: .cancel) {}
        } message: {
            Text("Install VLC (or another RTSP-capable player), or copy the stream URL and open it manually. Embedded playback is coming.")
        }
    }

    /// Hands the live stream to an external player, with a graceful fallback when none is installed.
    /// On iOS, VLC-for-iOS registers `vlc-x-callback://` and loads the stream directly. On Mac,
    /// VLC/IINA may register the raw `rtsp://` scheme - if nothing handles it, open() reports
    /// failure and we surface a clear message instead of doing nothing.
    private func openStream(_ url: URL, vlcURL: URL?) {
        #if targetEnvironment(macCatalyst)
            UIApplication.shared.open(url, options: [:]) { success in
                if !success { showNoPlayerAlert = true }
            }
        #else
            if let vlcURL, UIApplication.shared.canOpenURL(vlcURL) {
                UIApplication.shared.open(vlcURL)
            } else if UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url)
            } else if let store = URL(string: "https://apps.apple.com/app/vlc-for-mobile/id650377962") {
                UIApplication.shared.open(store)
            } else {
                showNoPlayerAlert = true
            }
        #endif
    }

    private var connectionBanner: some View {
        HStack(spacing: 12) {
            StatusDot(color: printer.isConnected ? stateColor : Theme.red, pulse: isPrinting, size: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(printer.isConnected ? "CORE ONE L · \(printer.state)" : "NOT CONNECTED")
                    .font(Mono.bold(11)).tracking(2)
                    .foregroundStyle(Theme.text)
                Text(settings.printerIp.isEmpty ? "Set printer IP in Settings" : settings.printerIp)
                    .font(Mono.regular(10))
                    .foregroundStyle(Theme.textMuted)
            }
            Spacer()
        }
        .padding(12)
        .background(Theme.surface)
        .overlay(alignment: .leading) {
            Rectangle().fill(printer.isConnected ? stateColor : Theme.red).frame(width: 3)
        }
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 2))
    }

    private func errorPanel(_ err: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Theme.red)
            VStack(alignment: .leading, spacing: 4) {
                Text(err).font(Mono.medium(11)).foregroundStyle(Theme.red)
                Text("iOS local network access required. Add IP + API key in Settings, and accept the local network permission prompt the first time the app polls.")
                    .font(Mono.regular(10))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
        }
        .padding(12)
        .background(Color.red.opacity(0.06))
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Theme.red.opacity(0.2), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 2))
    }

    private func jobPanel(job: PrusaLinkJobInfo) -> some View {
        VStack(spacing: 14) {
            if let data = printer.cameraImageData, let img = UIImage(data: data) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: 200)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(alignment: .topTrailing) {
                        Text("LIVE").font(Mono.bold(9)).tracking(2).padding(.horizontal, 6).padding(.vertical, 3)
                            .background(Color.black.opacity(0.55)).foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 2))
                            .padding(8)
                    }
                    .onTapGesture { cameraFull = true }
            }
            ZStack {
                Circle().stroke(Theme.surface, lineWidth: 10)
                Circle()
                    .trim(from: 0, to: CGFloat((job.progress ?? 0) / 100))
                    .stroke(stateColor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.6), value: job.progress ?? 0)
                VStack(spacing: 2) {
                    Text("\(job.progress ?? 0, specifier: "%.1f")%")
                        .font(Mono.bold(28))
                        .foregroundStyle(Theme.text)
                    Text("COMPLETE")
                        .font(Mono.bold(9)).tracking(2)
                        .foregroundStyle(Theme.textMuted)
                }
            }
            .frame(width: 180, height: 180)

            HStack(spacing: 1) {
                statBlock(label: "Elapsed", value: Fmt.seconds(job.time_printing ?? 0))
                statBlock(label: "Remaining", value: Fmt.seconds(job.time_remaining ?? 0), color: stateColor)
            }
            .background(Theme.border)
            .clipShape(RoundedRectangle(cornerRadius: 2))

            if let r = job.time_remaining {
                Text("ETA · \(eta(seconds: r))")
                    .font(Mono.medium(11))
                    .foregroundStyle(Theme.textMuted)
            }

            if let file = job.file {
                VStack(alignment: .leading, spacing: 4) {
                    PQLabel(text: "Current File")
                    Text(file.display_name ?? file.name ?? "—")
                        .font(Mono.medium(12))
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                    if let size = file.size {
                        Text(Fmt.bytes(size)).font(Mono.regular(10)).foregroundStyle(Theme.textMuted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(14)
        .background(Theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private var telemetryPanel: some View {
        VStack(spacing: 12) {
            tempGauge(label: "NOZZLE", current: printer.status?.printer?.temp_nozzle, target: printer.status?.printer?.target_nozzle, max: 320, color: Theme.red, icon: "flame.fill")
            tempGauge(label: "BED", current: printer.status?.printer?.temp_bed, target: printer.status?.printer?.target_bed, max: 120, color: Theme.amber, icon: "thermometer")
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 1) {
                let p = printer.status?.printer
                statBlock(label: "Z", value: String(format: "%.1fmm", p?.axis_z ?? 0))
                statBlock(label: "Flow", value: "\(Int(p?.flow ?? 100))%")
                statBlock(label: "Speed", value: "\(Int(p?.speed ?? 100))%")
                statBlock(label: "Fan", value: "\(Int(((p?.fan_print ?? 0) / 255) * 100))%")
                statBlock(label: "Mass", value: "\(Int(printer.job?.progress ?? 0))%")
                statBlock(label: "State", value: printer.state)
            }
            .background(Theme.border)
            .clipShape(RoundedRectangle(cornerRadius: 2))
        }
        .padding(14)
        .background(Theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private var controlsPanel: some View {
        HStack(spacing: 10) {
            if printer.state == "PRINTING" {
                Button { Task { try? await printer.pause(settings: settings) } } label: {
                    Label("Pause", systemImage: "pause.fill")
                }.buttonStyle(.bordered)
            } else if printer.state == "PAUSED" {
                Button { Task { try? await printer.resume(settings: settings) } } label: {
                    Label("Resume", systemImage: "play.fill")
                }.buttonStyle(.borderedProminent).tint(Theme.green)
            }
            Button(role: .destructive) { showStopConfirm = true } label: {
                Label("Stop", systemImage: "stop.fill")
            }.buttonStyle(.bordered).tint(Theme.red)
            Spacer()
        }
        .confirmationDialog("Stop the print?", isPresented: $showStopConfirm, titleVisibility: .visible) {
            Button("Stop Print", role: .destructive) {
                Task { try? await printer.stopPrint(settings: settings) }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Cancels the current job and cools the hotend and bed.")
        }
    }

    private var idlePanel: some View {
        VStack(spacing: 14) {
            HStack {
                Image(systemName: "printer.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(stateColor)
                    .padding(14)
                    .background(stateColor.opacity(0.1))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(stateColor.opacity(0.3), lineWidth: 2))
                VStack(alignment: .leading) {
                    PQLabel(text: "STATE")
                    Text(printer.state).font(Mono.semibold(20)).foregroundStyle(Theme.text)
                }
                Spacer()
            }
            HStack(spacing: 12) {
                tempGauge(label: "NOZZLE", current: printer.status?.printer?.temp_nozzle, target: printer.status?.printer?.target_nozzle, max: 320, color: Theme.red, icon: "flame.fill")
                tempGauge(label: "BED", current: printer.status?.printer?.temp_bed, target: printer.status?.printer?.target_bed, max: 120, color: Theme.amber, icon: "thermometer")
            }
        }
        .padding(14)
        .background(Theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private var notConnectedPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: settings.prusaConnectEnabled ? "icloud" : "wifi.slash")
                    .font(.system(size: 24))
                    .foregroundStyle(settings.prusaConnectEnabled ? Theme.teal : Theme.textMuted)
                    .padding(14)
                    .background((settings.prusaConnectEnabled ? Theme.teal : Theme.textMuted).opacity(0.08))
                    .clipShape(Circle())
                Spacer()
            }
            Text(settings.prusaConnectEnabled ? "Cloud mode" : "Not connected")
                .font(Mono.semibold(15))
                .foregroundStyle(Theme.text)
            Text(settings.prusaConnectEnabled
                ? "PrusaLink is offline. Prusa Connect cloud upload is available — gcode you push will print when the printer comes online."
                : "Configure PrusaLink (local) or Prusa Connect (cloud) credentials in Settings. PrusaLink gives full telemetry; Connect works from anywhere with internet.")
                .font(Mono.regular(11))
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private func storagePanel(storage: PrusaLinkStorageList.Storage) -> some View {
        let used = (storage.total_space ?? 0) - (storage.free_space ?? 0)
        let total = max(1, storage.total_space ?? 1)
        let lowSpace = (storage.free_space ?? 0) < 500 * 1024 * 1024
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    PQLabel(text: "STORAGE")
                    Text(storage.name ?? "—").font(Mono.semibold(12)).foregroundStyle(Theme.text)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(Fmt.bytes(used)) / \(Fmt.bytes(total))")
                        .font(Mono.medium(11))
                        .foregroundStyle(Theme.text)
                    Text("\(Fmt.bytes(storage.free_space ?? 0)) free")
                        .font(Mono.regular(10))
                        .foregroundStyle(lowSpace ? Theme.red : Theme.textMuted)
                }
            }
            ProgressBarView(value: Double(used), max: Double(total), color: lowSpace ? Theme.red : Theme.blue)
        }
        .padding(14)
        .background(Theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    // MARK: - Reusable widgets

    private func statBlock(label: String, value: String, color: Color = Theme.text) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased()).font(Mono.bold(8)).tracking(2).foregroundStyle(Theme.textDim)
            Text(value).font(Mono.semibold(14)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(Theme.bgRaised)
    }

    private func tempGauge(label: String, current: Double?, target: Double?, max: Double, color: Color, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                HStack(spacing: 4) {
                    Image(systemName: icon).font(.system(size: 10, weight: .semibold)).foregroundStyle(color)
                    Text(label).font(Mono.bold(9)).tracking(2).foregroundStyle(Theme.textMuted)
                }
                Spacer()
                Text("→ \(Int(target ?? 0))°").font(Mono.medium(11)).foregroundStyle(Theme.textMuted)
            }
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("\(current ?? 0, specifier: "%.1f")").font(Mono.semibold(22)).foregroundStyle(Theme.text)
                Text("°C").font(Mono.regular(11)).foregroundStyle(Theme.textMuted)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.06))
                    RoundedRectangle(cornerRadius: 2).fill(color)
                        .frame(width: geo.size.width * CGFloat(min(1, (current ?? 0) / max)))
                        .animation(.easeOut(duration: 0.4), value: current ?? 0)
                    if let t = target, t > 0 {
                        Rectangle().fill(Color.white.opacity(0.6))
                            .frame(width: 2, height: 10)
                            .offset(x: geo.size.width * CGFloat(min(1, t / max)) - 1, y: -2)
                    }
                }
            }.frame(height: 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func eta(seconds: Double) -> String {
        let date = Date().addingTimeInterval(seconds)
        let f = DateFormatter(); f.dateFormat = "h:mm a"
        return f.string(from: date)
    }
}
