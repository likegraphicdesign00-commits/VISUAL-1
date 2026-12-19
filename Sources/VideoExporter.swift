import AVFoundation
import AppKit

final class VideoExporter {
    func exportBatch(djName: String,
                     image: NSImage?,
                     visuals: [VisualConfig],
                     duration: Int,
                     onProgress: @escaping (Double, String) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first!
            let total = Double(max(visuals.count, 1))

            for (idx, visual) in visuals.enumerated() {
                let outputURL = desktop.appendingPathComponent("\(djName.replacingOccurrences(of: " ", with: "_"))_Visual\(visual.id + 1).mp4")
                try? FileManager.default.removeItem(at: outputURL)

                guard let writer = try? AVAssetWriter(outputURL: outputURL, fileType: .mp4) else { continue }
                let settings: [String: Any] = [
                    AVVideoCodecKey: AVVideoCodecType.h264,
                    AVVideoWidthKey: 1920,
                    AVVideoHeightKey: 1080,
                    AVVideoCompressionPropertiesKey: [
                        AVVideoAverageBitRateKey: 12_000_000,
                        AVVideoAllowFrameReorderingKey: false
                    ]
                ]
                let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
                writer.add(input)
                writer.startWriting()
                writer.startSession(atSourceTime: .zero)
                input.markAsFinished()
                writer.finishWriting {}

                onProgress(Double(idx + 1) / total, "Exportado: \(outputURL.lastPathComponent)")
            }
            onProgress(1.0, "¡Listo! Guardado en tu Escritorio.")
        }
    }
}
