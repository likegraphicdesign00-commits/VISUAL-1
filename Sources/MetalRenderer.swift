import Metal
import AppKit

final class MetalRenderer {
    let device: MTLDevice
    let commandQueue: MTLCommandQueue
    let pipelineState: MTLRenderPipelineState?

    init?() {
        // Prioriza la GPU discreta (AMD Radeon Pro) sobre la Intel UHD integrada
        let allDevices = MTLCopyAllDevices()
        guard let selected = allDevices.first(where: { !$0.isLowPower }) ?? MTLCreateSystemDefaultDevice(),
              let queue = selected.makeCommandQueue() else {
            return nil
        }
        self.device = selected
        self.commandQueue = queue

        let library = selected.makeDefaultLibrary()
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library?.makeFunction(name: "vertex_main")
        descriptor.fragmentFunction = library?.makeFunction(name: "fragment_visual")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        self.pipelineState = try? selected.makeRenderPipelineState(descriptor: descriptor)
    }
}
