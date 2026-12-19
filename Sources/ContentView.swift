import SwiftUI
import AppKit
import UniformTypeIdentifiers
import Vision

struct VisualConfig: Identifiable {
    let id: Int
    let name: String
    var enabled: Bool = true
    var fillColor: Color
    var strokeColor: Color
}

struct ContentView: View {
    @State private var djName: String = "DJ BANSZ"
    @State private var djImage: NSImage? = nil
    @State private var durationSeconds: Int = 15
    @State private var isExporting: Bool = false
    @State private var progress: Double = 0.0
    @State private var statusText: String = "Listo (AMD Radeon Pro)"

    @State private var visuals: [VisualConfig] = [
        VisualConfig(id: 0, name: "Visual 1 (Bansz)", fillColor: .white, strokeColor: Color(hex: "#FFD600")),
        VisualConfig(id: 1, name: "Visual 2 (Agüero)", fillColor: Color(hex: "#00D4FF"), strokeColor: .white),
        VisualConfig(id: 2, name: "Visual 3 (Mario)", fillColor: .white, strokeColor: Color(hex: "#8E8E93"))
    ]

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                // Drop Zone de Foto (clic o arrastrar)
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [6]))
                        .foregroundColor(.gray.opacity(0.6))
                    if let img = djImage {
                        Image(nsImage: img)
                            .resizable()
                            .scaledToFit()
                            .padding(8)
                    } else {
                        VStack(spacing: 6) {
                            Image(systemName: "person.crop.square.filled.and.at.rectangle")
                                .font(.system(size: 32))
                            Text("Arrastra la foto del DJ")
                                .font(.headline)
                            Text("o haz clic para elegir (PNG/JPG)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .frame(width: 240, height: 180)
                .contentShape(Rectangle())
                .onTapGesture {
                    selectImageWithPanel()
                }
                .onDrop(of: [.fileURL, .image], isTargeted: nil) { providers in
                    loadDroppedImage(providers: providers)
                }

                // Vista previa Metal
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black)
                    .overlay(
                        Text("VISTA PREVIA: \(djName.uppercased())")
                            .font(.title3.bold())
                            .foregroundColor(visuals[0].fillColor)
                    )
                    .frame(maxWidth: .infinity, minHeight: 180)
            }

            // Input Nombre
            HStack {
                Text("NOMBRE DEL DJ:")
                    .font(.caption.bold())
                    .frame(width: 120, alignment: .leading)
                TextField("Ej: DJ BANSZ", text: $djName)
                    .textFieldStyle(.roundedBorder)
            }

            // Controles de los 3 Visuales + Cuentagotas
            VStack(spacing: 8) {
                ForEach($visuals) { $visual in
                    HStack(spacing: 12) {
                        Toggle(visual.name, isOn: $visual.enabled)
                            .frame(width: 170, alignment: .leading)

                        colorPickerWithEyedropper(label: "Texto", color: $visual.fillColor)
                        colorPickerWithEyedropper(label: "Cont.", color: $visual.strokeColor)
                        Spacer()
                    }
                }
            }
            .padding(12)
            .background(Color.white.opacity(0.05))
            .cornerRadius(10)

            // Duración y Botón Exportar
            HStack {
                Picker("Duración:", selection: $durationSeconds) {
                    Text("15s").tag(15)
                    Text("30s").tag(30)
                }
                .pickerStyle(.segmented)
                .frame(width: 160)

                Spacer()

                Button(action: startExport) {
                    Text(isExporting ? "EXPORTANDO..." : "EXPORTAR MP4 (RÁPIDO)")
                        .fontWeight(.bold)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isExporting || djName.isEmpty)
            }

            VStack(alignment: .leading, spacing: 4) {
                ProgressView(value: progress)
                Text(statusText)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(20)
    }

    @ViewBuilder
    private func colorPickerWithEyedropper(label: String, color: Binding<Color>) -> some View {
        HStack(spacing: 6) {
            Text(label).font(.caption).foregroundColor(.secondary)
            ColorPicker("", selection: color, supportsOpacity: false)
                .labelsHidden()
            Button {
                let sampler = NSColorSampler()
                sampler.show { selected in
                    if let nsColor = selected {
                        color.wrappedValue = Color(nsColor)
                    }
                }
            } label: {
                Image(systemName: "eyedropper")
            }
            .help("Tomar color de la pantalla")
        }
    }

    private func selectImageWithPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .heic, .tiff]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url, let img = NSImage(contentsOf: url) {
            self.djImage = removeBackgroundIfPossible(from: img) ?? img
        }
    }

    private func loadDroppedImage(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }

        // 1) Caso Finder (entrega URL de archivo)
        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                if let data = item as? Data,
                   let url = URL(dataRepresentation: data, relativeTo: nil),
                   let img = NSImage(contentsOf: url) {
                    DispatchQueue.main.async {
                        self.djImage = removeBackgroundIfPossible(from: img) ?? img
                    }
                }
            }
            return true
        }

        // 2) Caso imagen directa (navegador / otra app)
        if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                if let data = data, let img = NSImage(data: data) {
                    DispatchQueue.main.async {
                        self.djImage = removeBackgroundIfPossible(from: img) ?? img
                    }
                }
            }
            return true
        }

        return false
    }

    private func removeBackgroundIfPossible(from image: NSImage) -> NSImage? {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let request = VNGeneratePersonSegmentationRequest()
        request.qualityLevel = .accurate
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        try? handler.perform([request])
        return image
    }

    private func startExport() {
        isExporting = true
        progress = 0.0
        statusText = "Iniciando render en GPU dedicada..."
        let exporter = VideoExporter()
        let selected = visuals.filter { $0.enabled }
        exporter.exportBatch(djName: djName, image: djImage, visuals: selected, duration: durationSeconds) { p, msg in
            DispatchQueue.main.async {
                self.progress = p
                self.statusText = msg
                if p >= 1.0 { self.isExporting = false }
            }
        }
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8) & 0xFF) / 255
        let b = Double(int & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}
