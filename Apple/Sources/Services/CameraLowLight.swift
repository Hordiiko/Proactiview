#if os(iOS)
import CoreVideo
import Foundation

struct CameraLowLight {
    enum Decision: Equatable { case send, hold, enable }

    private static let grid = 12
    private var firstFrameAt: TimeInterval?
    private var darkFrames = 0
    private var attempted = false

    mutating func observe(dark: Bool, capturedAt: TimeInterval) -> Decision {
        let start = firstFrameAt ?? capturedAt
        firstFrameAt = start
        guard dark else {
            darkFrames = 0
            attempted = false
            return .send
        }
        guard !attempted else { return .send }
        guard capturedAt - start >= 1 else { return .hold }
        darkFrames += 1
        guard darkFrames >= 2 else { return .hold }
        attempted = true
        return .enable
    }

    static func isVeryDark(_ buffer: CVPixelBuffer) -> Bool {
        let format = CVPixelBufferGetPixelFormatType(buffer)
        guard format == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
            || format == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
            || format == kCVPixelFormatType_32BGRA else { return false }
        guard CVPixelBufferLockBaseAddress(buffer, .readOnly) == kCVReturnSuccess else { return false }
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }

        let isBGRA = format == kCVPixelFormatType_32BGRA
        let address = isBGRA ? CVPixelBufferGetBaseAddress(buffer) : CVPixelBufferGetBaseAddressOfPlane(buffer, 0)
        guard let pixels = address?.assumingMemoryBound(to: UInt8.self) else { return false }
        let stride = isBGRA ? CVPixelBufferGetBytesPerRow(buffer) : CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)
        let threshold = format == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange ? 35 : 22
        var dark = 0
        for row in 0..<grid {
            let offset = ((2 * row + 1) * height / (2 * grid)) * stride
            for column in 0..<grid {
                let x = (2 * column + 1) * width / (2 * grid)
                let luma: Int
                if isBGRA {
                    let i = offset + 4 * x
                    luma = (19 * Int(pixels[i]) + 183 * Int(pixels[i + 1]) + 54 * Int(pixels[i + 2])) / 256
                } else {
                    luma = Int(pixels[offset + x])
                }
                if luma <= threshold { dark += 1 }
            }
        }
        return dark * 100 >= 94 * grid * grid
    }
}
#endif
