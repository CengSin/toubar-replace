import CoreGraphics
import Foundation
import MirrorFrameProcessing

struct TouchBarFrameSignature: Equatable {
    private let pixels: [UInt8]

    @MainActor private static let context: CGContext? = {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: 64, height: 4,
                  bitsPerComponent: 8, bytesPerRow: 64 * 4, space: space,
                  bitmapInfo: MirrorGlassFrameRenderer.bitmapInfo) else { return nil }
        context.interpolationQuality = .low
        return context
    }()

    @MainActor init?(image: CGImage) {
        guard let context = Self.context, let data = context.data else { return nil }
        let rect = CGRect(x: 0, y: 0, width: 64, height: 4)
        context.clear(rect)
        context.draw(image, in: rect)
        pixels = Array(UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt8.self), count: 64 * 4 * 4))
    }

    func resembles(_ other: Self) -> Bool {
        var matching = 0
        var differing = 0
        for offset in stride(from: 0, to: pixels.count, by: 4) {
            if abs(Int(pixels[offset]) - Int(other.pixels[offset])) <= 12
                && abs(Int(pixels[offset + 1]) - Int(other.pixels[offset + 1])) <= 12
                && abs(Int(pixels[offset + 2]) - Int(other.pixels[offset + 2])) <= 12 {
                matching += 1
                if matching >= 230 { return true }
            } else {
                differing += 1
                if differing > 26 { return false }
            }
        }
        return false
    }
}

enum MirrorGlassAppearance: Sendable {
    case light
    case dark

    var foreground: UInt8 { self == .light ? 24 : 242 }
}

final class MirrorGlassFrameRenderer {
    private var inputContext: CGContext?
    private let processor = TBRMirrorFrameProcessorCreate()
    private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    static let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue
        | CGImageAlphaInfo.premultipliedLast.rawValue

    deinit {
        TBRMirrorFrameProcessorDestroy(processor)
    }

    func render(_ image: CGImage, appearance: MirrorGlassAppearance = .light) -> CGImage? {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0, width <= 16_384, height <= 4_096,
              let processor else { return nil }
        if inputContext?.width != width || inputContext?.height != height {
            inputContext = CGContext(data: nil, width: width, height: height,
                                     bitsPerComponent: 8, bytesPerRow: width * 4,
                                     space: colorSpace, bitmapInfo: Self.bitmapInfo)
            inputContext?.setBlendMode(.copy)
        }
        let count = width * height * 4
        guard let context = inputContext, let source = context.data,
              let output = malloc(count) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard TBRMirrorFrameProcess(processor, source.assumingMemoryBound(to: UInt8.self),
                                    output.assumingMemoryBound(to: UInt8.self), width, height,
                                    appearance.foreground),
              let provider = CGDataProvider(dataInfo: nil, data: output, size: count,
                  releaseData: { _, data, _ in free(UnsafeMutableRawPointer(mutating: data)) }) else {
            free(output)
            return nil
        }
        return CGImage(width: width, height: height, bitsPerComponent: 8,
                       bitsPerPixel: 32, bytesPerRow: width * 4, space: colorSpace,
                       bitmapInfo: CGBitmapInfo(rawValue: Self.bitmapInfo), provider: provider,
                       decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

struct MirrorGlassFrameToken: Equatable, Sendable {
    let generation: UInt64
    let sequence: UInt64

    func canDeliver(currentGeneration: UInt64, deliveredSequence: UInt64) -> Bool {
        generation == currentGeneration && sequence >= deliveredSequence
    }
}

final class MirrorGlassFramePipeline: @unchecked Sendable {
    private struct Work {
        let image: CGImage
        let token: MirrorGlassFrameToken
        let appearance: MirrorGlassAppearance
    }

    private let lock = NSLock()
    private let queue = DispatchQueue(label: "com.toubarreplace.mirror-glass", qos: .userInteractive,
                                      autoreleaseFrequency: .workItem)
    private var renderer: MirrorGlassFrameRenderer?
    private let onFrame: @MainActor @Sendable (CGImage, MirrorGlassFrameToken) -> Void
    private var pending: Work?
    private var running = false
    private var awaitingDelivery: Work?
    private var deliveryScheduled = false

    init(onFrame: @escaping @MainActor @Sendable (CGImage, MirrorGlassFrameToken) -> Void) {
        self.onFrame = onFrame
    }

    func submit(_ image: CGImage, token: MirrorGlassFrameToken, appearance: MirrorGlassAppearance = .light) {
        lock.lock()
        pending = Work(image: image, token: token, appearance: appearance)
        let shouldStart = !running
        running = true
        lock.unlock()
        if shouldStart { queue.async { [weak self] in self?.process() } }
    }

    func discardPending() {
        lock.lock()
        pending = nil
        awaitingDelivery = nil
        renderer = nil
        lock.unlock()
    }

    private func scheduleDelivery(_ image: CGImage, token: MirrorGlassFrameToken) {
        lock.lock()
        awaitingDelivery = Work(image: image, token: token, appearance: .light)
        let shouldSchedule = !deliveryScheduled
        deliveryScheduled = true
        lock.unlock()
        if shouldSchedule {
            Task { @MainActor [weak self] in self?.deliverLatest() }
        }
    }

    @MainActor
    private func deliverLatest() {
        lock.lock()
        let work = awaitingDelivery
        awaitingDelivery = nil
        deliveryScheduled = false
        lock.unlock()
        if let work { onFrame(work.image, work.token) }
    }

    private func process() {
        while true {
            lock.lock()
            guard let work = pending else {
                running = false
                lock.unlock()
                return
            }
            pending = nil
            let renderer = self.renderer ?? MirrorGlassFrameRenderer()
            self.renderer = renderer
            lock.unlock()
            let rendered = autoreleasepool { renderer.render(work.image, appearance: work.appearance) }
            guard let frame = rendered else { continue }
            scheduleDelivery(frame, token: work.token)
        }
    }
}
