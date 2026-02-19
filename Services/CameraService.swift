import Foundation
import AVFoundation
import AppKit

final class CameraService {
    static let shared = CameraService()

    private var captureSession: AVCaptureSession?
    private var photoOutput: AVCapturePhotoOutput?
    private var currentDelegate: PhotoCaptureDelegate?

    private init() {
        // Don't setup capture session immediately - wait for permission
    }

    // MARK: - Public Methods

    func captureSnapshot(completion: @escaping (Data?) -> Void) {
        // Check camera permission first
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        
        switch status {
        case .authorized:
            // Permission granted, proceed with capture
            setupAndCapture(completion: completion)
            
        case .notDetermined:
            // Request permission
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                if granted {
                    self?.setupAndCapture(completion: completion)
                } else {
                    print("Camera permission denied")
                    completion(nil)
                }
            }
            
        case .denied, .restricted:
            print("Camera access denied or restricted")
            // Show alert to user
            DispatchQueue.main.async {
                let alert = NSAlert()
                alert.messageText = "Camera Access Required"
                alert.informativeText = "Please grant camera access in System Preferences > Privacy & Security > Camera to use the snapshot feature."
                alert.alertStyle = .warning
                alert.addButton(withTitle: "OK")
                alert.runModal()
            }
            completion(nil)
            
        @unknown default:
            print("Unknown camera authorization status")
            completion(nil)
        }
    }

    // MARK: - Private Methods
    
    private func setupAndCapture(completion: @escaping (Data?) -> Void) {
        // Always create a fresh capture session for each snapshot
        teardownCaptureSession()
        setupCaptureSession()
        
        guard let session = captureSession else {
            print("Failed to create capture session")
            completion(nil)
            return
        }
        
        // Start session on background queue
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            session.startRunning()
            
            // Wait for camera to initialize
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                self?.takePhoto(completion: completion)
            }
        }
    }

    private func setupCaptureSession() {
        let session = AVCaptureSession()
        session.sessionPreset = .medium

        // Get the default camera
        guard let camera = AVCaptureDevice.default(for: .video) else {
            print("No camera available")
            return
        }

        do {
            let input = try AVCaptureDeviceInput(device: camera)

            if session.canAddInput(input) {
                session.addInput(input)
            }

            let output = AVCapturePhotoOutput()
            if session.canAddOutput(output) {
                session.addOutput(output)
                photoOutput = output
            }
            
            captureSession = session
            print("Camera setup successful")

        } catch {
            print("Failed to setup camera: \(error)")
        }
    }
    
    private func teardownCaptureSession() {
        if let session = captureSession {
            if session.isRunning {
                session.stopRunning()
            }
            // Remove all inputs and outputs
            for input in session.inputs {
                session.removeInput(input)
            }
            for output in session.outputs {
                session.removeOutput(output)
            }
        }
        captureSession = nil
        photoOutput = nil
        currentDelegate = nil
        print("Camera session torn down")
    }

    private func takePhoto(completion: @escaping (Data?) -> Void) {
        guard let photoOutput = photoOutput else {
            print("Photo output not available")
            teardownCaptureSession()
            completion(nil)
            return
        }

        let settings = AVCapturePhotoSettings()
        
        // Set flash mode if available (macOS 13.0+)
        if #available(macOS 13.0, *) {
            settings.flashMode = .off
        }

        // Keep strong reference to delegate until capture completes
        let delegate = PhotoCaptureDelegate { [weak self] imageData in
            completion(imageData)
            // Fully tear down the session after capture
            self?.teardownCaptureSession()
        }
        currentDelegate = delegate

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
            print("Failed to get image data")
            completion(nil)
            return
        }

        // Compress the image
        if let image = NSImage(data: imageData),
           let tiffData = image.tiffRepresentation,
           let bitmap = NSBitmapImageRep(data: tiffData),
           let jpegData = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.7]) {
            print("Photo captured successfully, size: \(jpegData.count) bytes")
            completion(jpegData)
        } else {
            print("Failed to compress image, returning original")
            completion(imageData)
        }
    }
}
