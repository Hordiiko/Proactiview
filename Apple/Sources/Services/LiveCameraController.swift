import AVFoundation
import CoreImage
import CoreVideo
import Foundation
import ImageIO

final class LiveCameraController: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    enum CameraPosition: Sendable {
        case front
        case back
    }

    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "pl.proactivelive.camera.session")
    private let outputQueue = DispatchQueue(label: "pl.proactivelive.camera.frames")
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let lock = NSLock()
    private var currentDevice: AVCaptureDevice?
    private var currentOutput: AVCaptureVideoDataOutput?
    #if os(iOS)
    private var lowLight = CameraLowLight()
    private var automaticLightingAllowed = true
    private var checkingLight = false
    private var enablingAutomaticTorch = false
    private var torchSettlesAt: TimeInterval = 0
    private var onAutomaticTorch: (@Sendable () -> Void)?
    #endif
    private var frameHandler: (@Sendable (Data) -> Void)?
    private var lastFrameTime = Date.distantPast
    private var isDeliveringFrames = false
    private var latestPhotoFrame: (data: Data, date: Date)?

    override init() {
        #if os(iOS)
        session.automaticallyConfiguresApplicationAudioSession = false
        #endif
        super.init()
    }

    static func requestPermission() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            return true
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .video)
        default:
            return false
        }
    }

    var hasFrontCamera: Bool { device(for: .front) != nil }
    var hasBackCamera: Bool { device(for: .back) != nil }

    var hasTorch: Bool {
        lock.withCameraLock { currentDevice?.hasTorch == true } || device(for: .back)?.hasTorch == true
    }

    func start(
        position: CameraPosition,
        onAutomaticTorch: @escaping @Sendable () -> Void,
        frameHandler: @escaping @Sendable (Data) -> Void
    ) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            sessionQueue.async { [weak self] in
                guard let self else {
                    continuation.resume(throwing: LiveCameraError.cameraUnavailable)
                    return
                }
                do {
                    try self.configure(position: position)
                    self.lock.withCameraLock {
                        self.frameHandler = frameHandler
                        self.isDeliveringFrames = true
                        #if os(iOS)
                        self.onAutomaticTorch = onAutomaticTorch
                        #endif
                    }
                    if !self.session.isRunning { self.session.startRunning() }
                    guard self.session.isRunning else {
                        self.stop()
                        throw LiveCameraError.cameraUnavailable
                    }
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func switchCamera(to position: CameraPosition) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            sessionQueue.async { [weak self] in
                guard let self else {
                    continuation.resume(throwing: LiveCameraError.cameraUnavailable)
                    return
                }
                do {
                    try self.configure(position: position)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func setTorch(enabled: Bool) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            sessionQueue.async { [weak self] in
                guard let self else {
                    continuation.resume(throwing: LiveCameraError.cameraUnavailable)
                    return
                }
                do {
                    guard let device = self.lock.withCameraLock({ self.currentDevice }), device.hasTorch else {
                        throw LiveCameraError.torchUnavailable
                    }
                    #if os(iOS)
                    if !enabled {
                        self.lock.withCameraLock {
                            self.automaticLightingAllowed = false
                            self.checkingLight = false
                        }
                    }
                    #endif
                    try self.applyTorch(enabled, to: device)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func applyTorch(_ enabled: Bool, to device: AVCaptureDevice) throws {
        try device.lockForConfiguration()
        defer { device.unlockForConfiguration() }
        if enabled {
            try device.setTorchModeOn(level: min(AVCaptureDevice.maxAvailableTorchLevel, 1))
            #if os(iOS)
            lock.withCameraLock { torchSettlesAt = ProcessInfo.processInfo.systemUptime + 0.45 }
            #endif
        } else {
            device.torchMode = .off
        }
    }

    #if os(iOS)
    func resetAutomaticLighting() {
        lock.withCameraLock { automaticLightingAllowed = true }
    }

    var lightStatus: (enabled: Bool, checking: Bool, canOffer: Bool) {
        lock.withCameraLock {
            let active = isDeliveringFrames && currentDevice?.isTorchActive == true
            let rearLight = isDeliveringFrames && currentDevice?.position == .back && currentDevice?.isTorchAvailable == true
            let checking = isDeliveringFrames && (checkingLight || enablingAutomaticTorch
                || ProcessInfo.processInfo.systemUptime < torchSettlesAt)
            return (active, checking, automaticLightingAllowed && rearLight && !checking && !active)
        }
    }

    private func holdForLighting(_ pixelBuffer: CVPixelBuffer, source: ObjectIdentifier, capturedAt: TimeInterval) -> Bool {
        let shouldCheck = lock.withCameraLock {
            isDeliveringFrames && currentOutput.map(ObjectIdentifier.init) == source && automaticLightingAllowed
                && currentDevice?.position == .back && currentDevice?.isTorchAvailable == true
                && currentDevice?.torchMode == .off
        }
        let dark = shouldCheck && CameraLowLight.isVeryDark(pixelBuffer)
        return lock.withCameraLock {
            guard isDeliveringFrames, currentOutput.map(ObjectIdentifier.init) == source else { return true }
            if enablingAutomaticTorch || capturedAt < torchSettlesAt { return true }
            guard shouldCheck, automaticLightingAllowed, currentDevice?.torchMode == .off else {
                checkingLight = false
                return false
            }
            switch lowLight.observe(dark: dark, capturedAt: capturedAt) {
            case .send:
                checkingLight = false
                return false
            case .hold:
                checkingLight = true
                return true
            case .enable:
                checkingLight = true
                enablingAutomaticTorch = true
                sessionQueue.async { [weak self] in self?.enableAutomaticTorch(source: source) }
                return true
            }
        }
    }

    private func enableAutomaticTorch(source: ObjectIdentifier) {
        let device = lock.withCameraLock {
            isDeliveringFrames && currentOutput.map(ObjectIdentifier.init) == source && automaticLightingAllowed
                ? currentDevice : nil
        }
        let enabled = device.map { (try? applyTorch(true, to: $0)) != nil } ?? false
        let notify: (@Sendable () -> Void)? = lock.withCameraLock {
            guard currentOutput.map(ObjectIdentifier.init) == source else { return nil }
            checkingLight = false
            enablingAutomaticTorch = false
            return enabled && isDeliveringFrames ? onAutomaticTorch : nil
        }
        notify?()
    }
    #endif

    func stop() {
        lock.withCameraLock {
            isDeliveringFrames = false
            frameHandler = nil
            latestPhotoFrame = nil
            #if os(iOS)
            onAutomaticTorch = nil
            checkingLight = false
            enablingAutomaticTorch = false
            torchSettlesAt = 0
            #endif
        }
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if let device = self.lock.withCameraLock({ self.currentDevice }), device.hasTorch,
               device.torchMode != .off, (try? device.lockForConfiguration()) != nil {
                device.torchMode = .off
                device.unlockForConfiguration()
            }
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let now = Date()
        guard now.timeIntervalSince(lastFrameTime) >= 1 else { return }
        lastFrameTime = now
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        #if os(iOS)
        let source = ObjectIdentifier(output)
        if holdForLighting(pixelBuffer, source: source, capturedAt: ProcessInfo.processInfo.systemUptime) { return }
        #endif
        let image = CIImage(cvPixelBuffer: pixelBuffer)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let jpeg = context.jpegRepresentation(
            of: image,
            colorSpace: colorSpace,
            options: [
                CIImageRepresentationOption(
                    rawValue: kCGImageDestinationLossyCompressionQuality as String
                ): 0.62
            ]
        ) else { return }
        let handler: (@Sendable (Data) -> Void)? = lock.withCameraLock {
            guard isDeliveringFrames, output === currentOutput else { return nil }
            latestPhotoFrame = (jpeg, now)
            return frameHandler
        }
        handler?(jpeg)
    }

    func photoFrame(maximumAge: TimeInterval = 3) -> Data? {
        lock.withCameraLock {
            guard let frame = latestPhotoFrame,
                  Date().timeIntervalSince(frame.date) <= maximumAge else { return nil }
            return frame.data
        }
    }

    private func configure(position: CameraPosition) throws {
        let avPosition: AVCaptureDevice.Position = position == .front ? .front : .back
        guard let device = device(for: avPosition) else { throw LiveCameraError.cameraUnavailable }
        let input = try AVCaptureDeviceInput(device: device)
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: outputQueue)

        #if os(iOS)
        if let previous = lock.withCameraLock({ currentDevice }), previous.torchMode != .off {
            try? applyTorch(false, to: previous)
        }
        #endif

        session.beginConfiguration()
        defer { session.commitConfiguration() }
        #if os(iOS)
        session.sessionPreset = session.canSetSessionPreset(.vga640x480) ? .vga640x480 : .medium
        #else
        session.sessionPreset = .medium
        #endif
        session.inputs.forEach(session.removeInput)
        session.outputs.forEach(session.removeOutput)
        guard session.canAddInput(input), session.canAddOutput(output) else {
            throw LiveCameraError.cannotConfigure
        }
        session.addInput(input)
        session.addOutput(output)
        #if os(iOS)
        if output.availableVideoPixelFormatTypes.contains(kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange) {
            output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange]
        }
        #endif
        lock.withCameraLock {
            currentDevice = device
            currentOutput = output
            latestPhotoFrame = nil
            #if os(iOS)
            lowLight = CameraLowLight()
            checkingLight = position == .back && device.hasTorch && automaticLightingAllowed
            enablingAutomaticTorch = false
            torchSettlesAt = 0
            #endif
        }
    }

    private func device(for position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        #if os(iOS)
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
        #else
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .external],
            mediaType: .video,
            position: position
        )
        return discovery.devices.first ?? AVCaptureDevice.default(for: .video)
        #endif
    }
}

enum LiveCameraError: LocalizedError {
    case cameraUnavailable
    case cannotConfigure
    case torchUnavailable

    var errorDescription: String? {
        switch self {
        case .cameraUnavailable: L("call.camera_unavailable")
        case .cannotConfigure: L("call.camera_config_error")
        case .torchUnavailable: L("call.light_unavailable")
        }
    }
}

private extension NSLock {
    func withCameraLock<T>(_ operation: () -> T) -> T {
        lock()
        defer { unlock() }
        return operation()
    }
}
