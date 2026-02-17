import Foundation
import AVFoundation
import AppKit

final class CameraService {
    static let shared = CameraService()

    private var captureSession: AVCaptureSession?
    private var photoOutput: AVCapturePhotoOutput?

    private init() {
        setupCaptureSession()
    }

    // MARK: - Public Methods

    func captureSnapshot(completion: @escaping (Data?) -> Void) {
        guard let session = captureSession, session.isRunning else {
            // Try to start the session
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                self?.captureSession?.startRunning()

                // Wait a moment for camera to initialize
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    self?.takePhoto(completion: completion)
                }
            }
            return
        }

        takePhoto(completion: completion)
    }

    // MARK: - Private Methods

    private func setupCaptureSession() {
        captureSession = AVCaptureSession()
        captureSession?.sessionPreset = .medium

        // Get the default camera
        guard let camera = AVCaptureDevice.default(for: .video) else {
            print("No camera available")
            return
        }

        do {
            let input = try AVCaptureDeviceInput(device: camera)

            if captureSession?.canAddInput(input) == true {
                captureSession?.addInput(input)
            }

            photoOutput = AVCapturePhotoOutput()
            if let photoOutput = photoOutput, captureSession?.canAddOutput(photoOutput) == true {
                captureSession?.addOutput(photoOutput)
            }

        } catch {
            print("Failed to setup camera: \(error)")
        }
    }

    private func takePhoto(completion: @escaping (Data?) -> Void) {
        guard let photoOutput = photoOutput else {
            completion(nil)
            return
        }

        let settings = AVCapturePhotoSettings()
        
        // Set flash mode if available (macOS 13.0+)
        if #available(macOS 13.0, *) {
            settings.flashMode = .off
        }

        let delegate = PhotoCaptureDelegate { [weak self] imageData in
            completion(imageData)
            // Stop the session after capture to save resources
            self?.captureSession?.stopRunning()
        }

        photoOutput.capturePhoto(with: settings, delegate: delegate)
    }
}

// MARK: - Photo Capture Delegate

private class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    private let completion: (Data?) -> Void

    init(completion: @escaping (Data?) -> Void) {
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error = error {
            print("Photo capture error: \(error)")
            completion(nil)
            return
        }

        guard let imageData = photo.fileDataRepresentation() else {
            completion(nil)
            return
        }

        // Compress the image
        if let image = NSImage(data: imageData),
           let tiffData = image.tiffRepresentation,
           let bitmap = NSBitmapImageRep(data: tiffData),
           let jpegData = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.7]) {
            completion(jpegData)
        } else {
            completion(imageData)
        }
    }
}
