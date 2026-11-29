import SwiftUI
import Cocoa
import Combine

@MainActor
final class AppModel: ObservableObject {
    let capture = AudioCaptureService()
    lazy var floating = FloatingMeterWindow(capture: capture)
    @Published var floatingOn = true {
        didSet {
            if floatingOn {
                floating.show()
            } else {
                floating.hide()
            }
        }
    }
    @Published var opacity = 1.0 { didSet { floating.setOpacity(opacity) } }
    

    
    private var cancellables = Set<AnyCancellable>()

    init() {
        capture.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        
        capture.start()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if self.floatingOn {
                self.floating.show()
            }
        }
    }
}

@main
struct ProVuApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra("ProVu", systemImage: "gauge.medium") {
            VStack(spacing: 10) {
                VUMeterView(capture: model.capture).frame(width: 300)
                Picker("Mode", selection: Binding(get: { model.capture.mode }, set: { model.capture.mode = $0 })) {
                    ForEach(MeterMode.allCases) { Text($0.label).tag($0) }
                }.pickerStyle(.segmented)
                Text("0 VU = \(model.capture.mode.reference.label) · target \(Int(model.capture.mode.targetLUFS)) LUFS")
                    .font(.caption).foregroundStyle(.secondary)
                Picker("Input", selection: Binding(get: { model.capture.selectedDeviceUID }, set: { model.capture.selectedDeviceUID = $0 })) {
                    Text("System Default").tag(AudioCaptureService.systemDefaultTag)
                    ForEach(model.capture.devices) { Text($0.name).tag($0.uid) }
                }
                if model.capture.activeChannelCount > 1 {
                    Picker("Channel", selection: Binding(get: { model.capture.channelMode }, set: { model.capture.channelMode = $0 })) {
                        ForEach(ChannelMode.allCases) { Text($0.label).tag($0) }
                    }.pickerStyle(.segmented)
                }
                Toggle("Mute Input", isOn: Binding(get: { model.capture.isMuted }, set: { model.capture.isMuted = $0 }))
                    .font(.caption)
                ToneRow(tone: model.capture.tone)
                Toggle("Floating always-on-top meter", isOn: $model.floatingOn)
                HStack { Text("Opacity"); Slider(value: $model.opacity, in: 0.5...1) }
                Button("Quit ProVu") { NSApplication.shared.terminate(nil) }
            }
            .padding(12)
        }
        .menuBarExtraStyle(.window)
    }
}

struct ToneRow: View {
    @ObservedObject var tone: ToneGeneratorService
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Toggle("Test Tone: \(tone.frequency.label)", isOn: $tone.isEnabled)
                Spacer()
                Picker("", selection: $tone.frequency) {
                    ForEach(ToneGeneratorService.Frequency.allCases) { Text($0.label).tag($0) }
                }.pickerStyle(.menu).labelsHidden().fixedSize()
            }
            Toggle("Play tone to speakers (Safety: OFF by default)", isOn: $tone.playAudibleTone)
                .font(.caption)
                .foregroundColor(tone.isEnabled ? .primary : .secondary)
                .disabled(!tone.isEnabled)
                .padding(.leading, 4)
        }
    }
}
