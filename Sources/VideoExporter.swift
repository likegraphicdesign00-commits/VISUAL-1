import AVFoundation
import AppKit
import CoreGraphics

final class VideoExporter {
    func exportBatch(djName: String,
                     image: NSImage?,
                     visuals: [VisualConfig],
                     duration: Int,
                     onProgress: @escaping (Double, String) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first!
            let totalVisuals = max(visuals.count, 1)
            let width = 1920
            let height = 1080
            let fps = 30
            let totalFrames = duration * fps

            let djCGImage: CGImage? = image.flatMap { img in
                var rect = NSRect(origin: .zero, size: img.size)
                return img.cgImage(forProposedRect: &rect, context: nil, hints: nil)
            }

            for (idx, visual) in visuals.enumerated() {
                let safeName = djName.replacingOccurrences(of: " ", with: "_")
                let outputURL = desktop.appendingPathComponent("\(safeName)_Visual\(visual.id + 1).mp4")
                try? FileManager.default.removeItem(at: outputURL)

                guard let writer = try? AVAssetWriter(outputURL: outputURL, fileType: .mp4) else { continue }

                let videoSettings: [String: Any] = [
                    AVVideoCodecKey: AVVideoCodecType.h264,
                    AVVideoWidthKey: width,
                    AVVideoHeightKey: height,
                    AVVideoCompressionPropertiesKey: [
                        AVVideoAverageBitRateKey: 12_000_000,
                        AVVideoAllowFrameReorderingKey: false
                    ]
                ]

                let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
                input.expectsMediaDataInRealTime = false

                let attrs: [String: Any] = [
                    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
                    kCVPixelBufferWidthKey as String: width,
                    kCVPixelBufferHeightKey as String: height
                ]
                let adaptor = AVAssetWriterInputPixelBufferAdaptor(
                    assetWriterInput: input,
                    sourcePixelBufferAttributes: attrs
                )

                writer.add(input)
                writer.startWriting()
                writer.startSession(atSourceTime: .zero)

                let fillNS = NSColor(visual.fillColor).usingColorSpace(.sRGB) ?? .white
                let strokeNS = NSColor(visual.strokeColor).usingColorSpace(.sRGB) ?? .yellow
                let upperName = djName.uppercased()

                for frame in 0..<totalFrames {
                    autoreleasepool {
                        while !input.isReadyForMoreMediaData {
                            Thread.sleep(forTimeInterval: 0.002)
                        }

                        var pixelBufferOpt: CVPixelBuffer?
                        guard let pool = adaptor.pixelBufferPool else { return }
                        CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBufferOpt)
                        guard let pixelBuffer = pixelBufferOpt else { return }

                        CVPixelBufferLockBaseAddress(pixelBuffer, [])
                        if let ctx = CGContext(
                            data: CVPixelBufferGetBaseAddress(pixelBuffer),
                            width: width,
                            height: height,
                            bitsPerComponent: 8,
                            bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
                        ) {
                            let t = Double(frame) / Double(fps)
                            let beatPulse = pow(max(0.0, sin(t * .pi * 4.0)), 6.0)

                            // Fondo base por visual
                            if visual.id == 0 {
                                ctx.setFillColor(red: 0.02, green: 0.05, blue: 0.16, alpha: 1.0)
                            } else if visual.id == 1 {
                                ctx.setFillColor(red: 0.0, green: 0.08, blue: 0.18, alpha: 1.0)
                            } else {
                                ctx.setFillColor(red: 0.06, green: 0.06, blue: 0.07, alpha: 1.0)
                            }
                            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

                            // Muro de texto repetitivo en movimiento
                            let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
                            NSGraphicsContext.saveGraphicsState()
                            NSGraphicsContext.current = nsCtx

                            ctx.saveGState()
                            if visual.id == 0 {
                                ctx.translateBy(x: CGFloat(width) / 2, y: CGFloat(height) / 2)
                                ctx.rotate(by: -0.14)
                                ctx.translateBy(x: -CGFloat(width) / 2, y: -CGFloat(height) / 2)
                            } else if visual.id == 2 {
                                ctx.translateBy(x: CGFloat(width) / 2, y: CGFloat(height) / 2)
                                ctx.rotate(by: CGFloat(sin(t * 0.6) * 0.08))
                                ctx.translateBy(x: -CGFloat(width) / 2, y: -CGFloat(height) / 2)
                            }

                            let font = NSFont.systemFont(ofSize: 135, weight: .black)
                            let fillAttrs: [NSAttributedString.Key: Any] = [
                                .font: font,
                                .foregroundColor: fillNS
                            ]
                            let strokeAttrs: [NSAttributedString.Key: Any] = [
                                .font: font,
                                .strokeColor: strokeNS,
                                .strokeWidth: 4.0,
                                .foregroundColor: NSColor.clear
                            ]

                            let rowText = "\(upperName)   \(upperName)   \(upperName)   \(upperName)"
                            for row in -1...8 {
                                let baseY = CGFloat(row * 165)
                                let dir: CGFloat = (row % 2 == 0) ? 1.0 : -1.0
                                let speed: CGFloat = (visual.id == 1) ? 160.0 : 110.0
                                let offsetX = (CGFloat(t) * speed * dir).truncatingRemainder(dividingBy: 520.0) - 350.0
                                let useStroke = (row % 2 != 0)
                                let attrStr = NSAttributedString(string: rowText, attributes: useStroke ? strokeAttrs : fillAttrs)
                                attrStr.draw(at: NSPoint(x: offsetX, y: baseY))
                            }
                            ctx.restoreGState()
                            NSGraphicsContext.restoreGraphicsState()

                            // Foto del DJ al centro con golpe de zoom al ritmo
                            if let cgImg = djCGImage {
                                let scale = 1.0 + CGFloat(beatPulse) * 0.06
                                let targetH = CGFloat(height) * 0.92 * scale
                                let aspect = CGFloat(cgImg.width) / max(CGFloat(cgImg.height), 1.0)
                                let targetW = targetH * aspect
                                let drawRect = CGRect(
                                    x: (CGFloat(width) - targetW) / 2.0,
                                    y: (CGFloat(height) - targetH) / 2.0 - 15.0,
                                    width: targetW,
                                    height: targetH
                                )
                                ctx.draw(cgImg, in: drawRect)
                            }

                            // Flash breve al golpe
                            if beatPulse > 0.85 {
                                ctx.setFillColor(red: 1.0, green: 1.0, blue: 1.0, alpha: CGFloat((beatPulse - 0.85) * 1.4))
                                ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
                            }
                        }
                        CVPixelBufferUnlockBaseAddress(pixelBuffer, [])

                        let presentationTime = CMTime(value: CMTimeValue(frame), timescale: CMTimeScale(fps))
                        adaptor.append(pixelBuffer, withPresentationTime: presentationTime)

                        if frame % 15 == 0 {
                            let overall = (Double(idx) + Double(frame) / Double(totalFrames)) / Double(totalVisuals)
                            onProgress(overall, "Renderizando Visual \(visual.id + 1)... \(Int(Double(frame) / Double(totalFrames) * 100))%")
                        }
                    }
                }

                input.markAsFinished()
                let sem = DispatchSemaphore(value: 0)
                writer.finishWriting {
                    sem.signal()
                }
                sem.wait()

                onProgress(Double(idx + 1) / Double(totalVisuals), "Exportado: \(outputURL.lastPathComponent)")
            }

            onProgress(1.0, "¡Listo! Guardado en tu Escritorio.")
        }
    }
}
