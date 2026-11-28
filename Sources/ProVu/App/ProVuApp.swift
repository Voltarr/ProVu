import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    let capture = AudioCaptureService()
    lazy var floating = FloatingMeterWindow(capture: capture)
    @Published var floatingOn = false { didSet { floatingOn ? floating.show() : floating.hide() } }
    @Published var opacity = 1.0 { didSet { floating.setOpacity(opacity) } }
    init() { capture.start() }
}

@main
struct ProVuApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra("ProVu", systemImage: "gauge.medium") {
            VStack(spacing: 10) {
                VUMeterView(capture: model.capture).frame(width: 300)
                Picker("0 VU =", selection: Binding(get: { model.capture.reference }, set: { model.capture.reference = $0 })) {
                    ForEach(VUReference.allCases) { Text($0.label).tag($0) }
                }.pickerStyle(.segmented)
                Toggle("Floating always-on-top meter", isOn: $model.floatingOn)
                HStack { Text("Opacity"); Slider(value: $model.opacity, in: 0.5...1) }
                Button("Quit ProVu") { NSApplication.shared.terminate(nil) }
            }
            .padding(12)
        }
        .menuBarExtraStyle(.window)
    }
}
