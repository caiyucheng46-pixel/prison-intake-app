import Foundation
import AVFoundation
import UIKit
import CryptoKit

// MARK: - Capture session

/// Uses AVCaptureMovieFileOutput: the system writes video + audio to disk in
/// one pass. This avoids the pixel-buffer adaptor / CMTime / audio-track
/// mismatch crashes of a hand-rolled AVAssetWriter pipeline.
final class VideoCaptureSession: NSObject, ObservableObject {

    @Published var isRecording = false
    @Published var recordedDuration: TimeInterval = 0
    @Published var errorMessage: String?

    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.local.tijian.capture")
    private let movieOutput = AVCaptureMovieFileOutput()
    private var photoOutput = AVCapturePhotoOutput()
    private var videoInput: AVCaptureDeviceInput?
    private var audioInput: AVCaptureDeviceInput?
    private var timer: Timer?
    private var stillCompletion: ((Data?) -> Void)?
    private var stillToken: UUID?
    private var recordingCompletion: ((URL?) -> Void)?
    private var recordStart = Date()
    private let stateLock = NSLock()
    private var _recording = false

    var previewLayer: AVCaptureVideoPreviewLayer?

    private var recording: Bool {
        get { stateLock.lock(); defer { stateLock.unlock() }; return _recording }
        set { stateLock.lock(); _recording = newValue; stateLock.unlock() }
    }

    override init() { super.init() }

    func configure(position: AVCaptureDevice.Position = .front) {
        sessionQueue.async {
            let s = self.session
            if s.isRunning { s.stopRunning() }
            s.beginConfiguration()
            s.sessionPreset = .high

            // Video input (front by default; fall back to any camera).
            if let dev = Self.camera(for: position) ?? Self.camera(for: .back),
               let input = try? AVCaptureDeviceInput(device: dev), s.canAddInput(input) {
                if let old = self.videoInput { s.removeInput(old) }
                s.addInput(input); self.videoInput = input
                do { try dev.lockForConfiguration(); if dev.isFocusModeSupported(.continuousAutoFocus) { dev.focusMode = .continuousAutoFocus }; dev.unlockForConfiguration() } catch {}
            }
            // Audio input — required so captured videos carry sound.
            if let mic = AVCaptureDevice.default(for: .audio),
               let input = try? AVCaptureDeviceInput(device: mic), s.canAddInput(input) {
                if let old = self.audioInput { s.removeInput(old) }
                s.addInput(input); self.audioInput = input
            }
            if !s.outputs.contains(where: { $0 === self.movieOutput }), s.canAddOutput(self.movieOutput) {
                s.addOutput(self.movieOutput)
                // Keep clips portrait and enable stabilization when available.
                if let conn = self.movieOutput.connection(with: .video) {
                    if conn.isVideoOrientationSupported { conn.videoOrientation = .portrait }
                    if conn.isVideoStabilizationSupported { conn.preferredVideoStabilizationMode = .auto }
                }
            }
            if !s.outputs.contains(where: { $0 === self.photoOutput }), s.canAddOutput(self.photoOutput) {
                s.addOutput(self.photoOutput)
            }
            s.commitConfiguration()
            s.startRunning()

            DispatchQueue.main.async {
                if self.previewLayer == nil {
                    let layer = AVCaptureVideoPreviewLayer(session: s)
                    layer.videoGravity = .resizeAspectFill
                    self.previewLayer = layer
                }
            }
        }
    }

    private static func camera(for position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
    }

    func startPreview() {
        sessionQueue.async { if !self.session.isRunning { self.session.startRunning() } }
    }

    func stopPreview() {
        sessionQueue.async { if self.session.isRunning { self.session.stopRunning() } }
    }

    func switchCamera() {
        let current = videoInput?.device.position ?? .front
        let next: AVCaptureDevice.Position = current == .front ? .back : .front
        sessionQueue.async {
            let s = self.session
            if self.recording { return }   // never swap inputs mid-recording
            s.beginConfiguration()
            if let old = self.videoInput { s.removeInput(old) }
            if let dev = Self.camera(for: next),
               let input = try? AVCaptureDeviceInput(device: dev), s.canAddInput(input) {
                s.addInput(input); self.videoInput = input
            }
            // Re-apply orientation to all outputs after input change.
            if let conn = self.movieOutput.connection(with: .video) {
                if conn.isVideoOrientationSupported { conn.videoOrientation = .portrait }
            }
            s.commitConfiguration()
            if !s.isRunning { s.startRunning() }
            DispatchQueue.main.async {
                self.previewLayer?.session = s
                self.previewLayer?.setNeedsLayout()
            }
        }
    }

    func startRecording(to url: URL, completion: ((URL?) -> Void)? = nil) {
        sessionQueue.async {
            guard !self.recording else { completion?(nil); return }
            try? FileManager.default.removeItem(at: url)
            self.recordingCompletion = completion
            self.recording = true
            self.recordStart = Date()
            self.movieOutput.startRecording(to: url, recordingDelegate: self)
            DispatchQueue.main.async {
                self.recordedDuration = 0
                self.isRecording = true
                self.timer?.invalidate()
                self.timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                    guard let self else { return }
                    let d = Date().timeIntervalSince(self.recordStart)
                    DispatchQueue.main.async { self.recordedDuration = d }
                }
            }
        }
    }

    func stopRecording() {
        sessionQueue.async {
            guard self.recording else { return }
            self.recording = false
            self.movieOutput.stopRecording()
            DispatchQueue.main.async {
                self.timer?.invalidate(); self.timer = nil
                self.isRecording = false
            }
        }
    }

    func captureStill(completion: @escaping (Data?) -> Void) {
        // 单槽位 completion 必须保证「有且仅有一次」回调，否则上层拍完一张后
        // shooting 标志永远停在 true，界面卡在 0/5 不再触发后续拍摄。
        // 用 token 让超时回调与正常回调互斥，谁先到谁生效。
        let token = UUID()
        stillToken = token
        stillCompletion = { data in
            guard self.stillToken == token else { return }
            self.stillToken = nil
            completion(data)
        }
        let settings = AVCapturePhotoSettings()
        sessionQueue.async {
            guard self.session.isRunning else {
                DispatchQueue.main.async { self.stillCompletion?(nil); self.stillCompletion = nil }
                return
            }
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
        // 8 秒兜底：设备/会话异常导致 delegate 不回调时，主动结束这次拍摄。
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
            guard let self, self.stillToken == token else { return }
            self.stillToken = nil
            completion(nil)
        }
    }
}

extension VideoCaptureSession: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(
        _ output: AVCaptureFileOutput,
        didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection],
        error: Error?
    ) {
        let ok = error == nil
        DispatchQueue.main.async {
            self.recordedDuration = Date().timeIntervalSince(self.recordStart)
            self.recordingCompletion?(ok ? outputFileURL : nil)
            self.recordingCompletion = nil
        }
    }
}

extension VideoCaptureSession: AVCapturePhotoCaptureDelegate {
    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let data = photo.fileDataRepresentation()
        DispatchQueue.main.async {
            self.stillCompletion?(data)
            self.stillCompletion = nil
        }
    }
}

// MARK: - Finalization (overlay + audio mix + encryption)

enum PipelineError: Error {
    case noVideoTrack
    case compositionFailed
    case exportFailed(String)
}

final class VideoPipeline {

    static let shared = VideoPipeline()
    private let crypto = CryptoManager.shared
    private let storage = StorageManager.shared

    /// Burns guidance captions into the video frames and mixes the offline
    /// TTS track, then encrypts the result into the album and produces an
    /// encrypted thumbnail. Returns the created MediaAsset.
    func finalize(
        rawURLs: [URL],
        albumID: String,
        checkItemID: String?,
        captions: [String],
        audioURL: URL?,
        duration: TimeInterval
    ) async throws -> MediaAsset {
        let assetID = UUID().uuidString
        let plainName = "final-\(assetID).mp4"
        let plainURL = storage.tempURL(for: plainName)
        try await compose(rawURLs: rawURLs, captions: captions, audioURL: audioURL, to: plainURL)

        guard let key = try crypto.albumKey(for: albumID) else { throw PipelineError.compositionFailed }

        let encName = "media-\(assetID).enc"
        let encURL = storage.mediaURL(for: encName)
        try crypto.encryptFile(at: plainURL, to: encURL, key: key)
        crypto.secureWipe(plainURL)

        var thumbName: String?
        if let thumbData = try await thumbnail(from: encURL, key: key, albumID: albumID) {
            let name = "thumb-\(assetID).enc"
            try crypto.seal(thumbData, using: key).write(to: storage.mediaURL(for: name), options: .atomic)
            thumbName = name
        }
        if let a = audioURL { try? FileManager.default.removeItem(at: a) }
        for u in rawURLs { crypto.secureWipe(u) }

        let asset = MediaAsset(
            id: assetID, albumID: albumID, kind: .video,
            encryptedFileName: encName, thumbFileName: thumbName,
            duration: duration, createdAt: Date(), checkItemID: checkItemID,
            stepIndex: 0, segmentIndex: 0, caption: captions.first
        )
        try storage.saveCodable(asset, as: "asset.\(assetID)", albumID: albumID)
        return asset
    }

    /// Finalize a video with per-line timed captions and voice placed on the
    /// audio track at each line's timestamp. The original recording audio is
    /// preserved underneath; mixing is additive.
    func finalizeTimed(
        rawURL: URL,
        albumID: String,
        checkItemID: String?,
        lines: [TimedLine],
        audioByLine: [String: URL],
        duration: TimeInterval
    ) async throws -> MediaAsset {
        let assetID = UUID().uuidString
        let plainURL = storage.tempURL(for: "finaltimed-\(assetID).mp4")
        try await composeTimed(rawURL: rawURL, lines: lines, audioByLine: audioByLine, to: plainURL)
        guard let key = try crypto.albumKey(for: albumID) else { throw PipelineError.compositionFailed }
        let encName = "media-\(assetID).enc"
        try crypto.encryptFile(at: plainURL, to: storage.mediaURL(for: encName), key: key)
        crypto.secureWipe(plainURL)
        let asset = MediaAsset(
            id: assetID, albumID: albumID, kind: .video,
            encryptedFileName: encName, thumbFileName: nil,
            duration: duration, createdAt: Date(), checkItemID: checkItemID,
            stepIndex: 0, segmentIndex: 0, caption: lines.first?.text
        )
        try storage.saveCodable(asset, as: "asset.\(assetID)", albumID: albumID)
        for (_, u) in audioByLine { try? FileManager.default.removeItem(at: u) }
        crypto.secureWipe(rawURL)
        return asset
    }

    private func composeTimed(
        rawURL: URL, lines: [TimedLine], audioByLine: [String: URL], to output: URL
    ) async throws {
        let source = AVAsset(url: rawURL)
        guard let videoTrack = source.tracks(withMediaType: .video).first else { throw PipelineError.noVideoTrack }
        let composition = AVMutableComposition()
        guard let compVideo = composition.addMutableTrack(
            withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid
        ) else { throw PipelineError.compositionFailed }
        let range = CMTimeRange(start: .zero, duration: videoTrack.timeRange.duration)
        try compVideo.insertTimeRange(range, of: videoTrack, at: .zero)

        if let track = source.tracks(withMediaType: .audio).first,
           let compAudio = composition.addMutableTrack(
               withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid
           ) {
            try? compAudio.insertTimeRange(range, of: track, at: .zero)
        }
        for line in lines where line.voiceEnabled {
            guard let au = audioByLine[line.id],
                  let a = try? AVAsset(url: au),
                  let t = a.tracks(withMediaType: .audio).first,
                  let compAudio = composition.addMutableTrack(
                      withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid
                  ) else { continue }
            let at = CMTime(seconds: line.atSeconds, preferredTimescale: 600)
            try? compAudio.insertTimeRange(
                CMTimeRange(start: .zero, duration: t.timeRange.duration), of: t, at: at
            )
        }

        let vc = AVMutableVideoComposition()
        vc.frameDuration = CMTime(value: 1, timescale: 30)
        vc.renderSize = videoTrack.naturalSize
        let pass = AVMutableVideoCompositionInstruction()
        pass.timeRange = range
        let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: compVideo)
        pass.layerInstructions = [layerInstruction]
        vc.instructions = [pass]

        // Burn each timed subtitle into a text layer over the video.
        let parent = CALayer()
        parent.frame = CGRect(origin: .zero, size: vc.renderSize)
        let videoLayer = CALayer()
        videoLayer.frame = CGRect(origin: .zero, size: vc.renderSize)
        parent.addSublayer(videoLayer)
        for line in lines where !line.text.isEmpty {
            let textLayer = CATextLayer()
            textLayer.string = line.text
            textLayer.fontSize = 52
            textLayer.alignmentMode = .center
            textLayer.foregroundColor = UIColor.white.cgColor
            textLayer.backgroundColor = UIColor.black.withAlphaComponent(0.45).cgColor
            textLayer.frame = CGRect(x: 60, y: vc.renderSize.height - 180, width: vc.renderSize.width - 120, height: 90)
            textLayer.opacity = 0
            let begin = CMTime(seconds: line.atSeconds, preferredTimescale: 600)
            let end = CMTime(seconds: line.atSeconds + 4, preferredTimescale: 600)
            let anim = CAKeyframeAnimation(keyPath: "opacity")
            anim.values = [0, 1, 1, 0]
            anim.keyTimes = [0, 0.05, 0.9, 1]
            anim.duration = (end - begin).seconds
            anim.beginTime = begin.seconds
            anim.fillMode = .both
            anim.isRemovedOnCompletion = false
            textLayer.add(anim, forKey: "opacity")
            parent.addSublayer(textLayer)
        }
        vc.animationTool = AVVideoCompositionCoreAnimationTool(
            postProcessingAsVideoLayer: videoLayer, in: parent
        )

        guard let exporter = AVAssetExportSession(
            asset: composition, presetName: AVAssetExportPresetHighestQuality
        ) else { throw PipelineError.compositionFailed }
        exporter.videoComposition = vc
        exporter.outputURL = output
        exporter.outputFileType = .mp4
        // Fast-start: front-load the `moov` atom so the byte-range
        // EncryptedResourceLoader can open and seek long videos immediately.
        exporter.shouldOptimizeForNetworkUse = true
        let done = DispatchSemaphore(value: 0)
        var exportError: Error?
        exporter.exportAsynchronously {
            exportError = exporter.error
            done.signal()
        }
        done.wait()
        if let e = exportError { throw e }
    }

    private func compose(
        rawURLs: [URL], captions: [String], audioURL: URL?, to output: URL
    ) async throws {
        guard !rawURLs.isEmpty else { throw PipelineError.noVideoTrack }
        let sources = rawURLs.map { AVAsset(url: $0) }
        let videoTracks = sources.compactMap { $0.tracks(withMediaType: .video).first }
        guard let firstTrack = videoTracks.first else { throw PipelineError.noVideoTrack }

        let composition = AVMutableComposition()
        guard let compVideo = composition.addMutableTrack(
            withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid
        ) else { throw PipelineError.compositionFailed }

        // Append each segment in order; capture its audio track too.
        var cursor = CMTime.zero
        for (i, source) in sources.enumerated() {
            guard i < videoTracks.count else { break }
            let track = videoTracks[i]
            let range = CMTimeRange(start: .zero, duration: track.timeRange.duration)
            try compVideo.insertTimeRange(range, of: track, at: cursor)
            if let a = source.tracks(withMediaType: .audio).first,
               let compA = composition.addMutableTrack(
                   withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid
               ) {
                try? compA.insertTimeRange(
                    CMTimeRange(start: .zero, duration: min(a.timeRange.duration, range.duration)),
                    of: a, at: cursor
                )
            }
            cursor = CMTimeAdd(cursor, range.duration)
        }
        let videoTrack = firstTrack

        if let audioURL, let ttsAsset = try? AVAsset(url: audioURL),
           let ttsTrack = ttsAsset.tracks(withMediaType: .audio).first,
           let compAudio = composition.addMutableTrack(
            withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid
           ) {
            let ttsRange = CMTimeRange(
                start: .zero,
                duration: CMTimeMinimum(ttsTrack.timeRange.duration, videoTrack.timeRange.duration)
            )
            try? compAudio.insertTimeRange(ttsRange, of: ttsTrack, at: .zero)
        }

        let videoComposition = AVMutableVideoComposition()
        videoComposition.frameDuration = CMTime(value: 1, timescale: 30)
        videoComposition.renderSize = CGSize(width: 720, height: 1280)

        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: .zero, duration: compVideo.timeRange.duration)
        let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: compVideo)
        let natural = videoTrack.naturalSize
        let scale = max(720 / natural.width, 1280 / natural.height)
        let tx = (720 - natural.width * scale) / 2
        let ty = (1280 - natural.height * scale) / 2
        var transform = CGAffineTransform(scaleX: scale, y: scale)
        transform = transform.translatedBy(x: tx / scale, y: ty / scale)
        layerInstruction.setTransform(transform, at: .zero)
        instruction.layerInstructions = [layerInstruction]
        videoComposition.instructions = [instruction]

        // Burned-in subtitle layer
        let overlay = CALayer()
        overlay.frame = CGRect(x: 0, y: 0, width: 720, height: 1280)

        let backdrop = CALayer()
        backdrop.frame = CGRect(x: 16, y: 1120, width: 688, height: 116)
        backdrop.backgroundColor = UIColor.black.withAlphaComponent(0.62).cgColor
        backdrop.cornerRadius = 12
        overlay.addSublayer(backdrop)

        let textLayer = CATextLayer()
        textLayer.frame = CGRect(x: 30, y: 1132, width: 660, height: 92)
        textLayer.font = UIFont.systemFont(ofSize: 30, weight: .semibold)
        textLayer.fontSize = 30
        textLayer.foregroundColor = UIColor.white.cgColor
        textLayer.alignmentMode = .center
        textLayer.isWrapped = true
        textLayer.contentsScale = 2
        textLayer.string = captions.joined(separator: "  ")
        overlay.addSublayer(textLayer)

        let badge = CATextLayer()
        badge.frame = CGRect(x: 30, y: 40, width: 660, height: 40)
        badge.font = UIFont.systemFont(ofSize: 22, weight: .medium)
        badge.fontSize = 22
        badge.foregroundColor = UIColor.white.withAlphaComponent(0.85).cgColor
        badge.string = "入监检查记录 · 本机加密存储"
        badge.contentsScale = 2
        overlay.addSublayer(badge)

        let parent = CALayer()
        parent.frame = CGRect(x: 0, y: 0, width: 720, height: 1280)
        parent.addSublayer(overlay)

        videoComposition.animationTool = AVVideoCompositionCoreAnimationTool(
            postProcessingAsVideoLayer: overlay, in: parent
        )

        guard let exporter = AVAssetExportSession(
            asset: composition, presetName: AVAssetExportPresetHighestQuality
        ) else { throw PipelineError.compositionFailed }
        exporter.videoComposition = videoComposition
        exporter.outputURL = output
        exporter.outputFileType = .mp4
        // Fast-start: front-load the `moov` atom so the byte-range
        // EncryptedResourceLoader can open and seek long videos immediately.
        exporter.shouldOptimizeForNetworkUse = true

        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            exporter.exportAsynchronously { c.resume() }
        }
        if exporter.status != .completed {
            throw PipelineError.exportFailed(exporter.error?.localizedDescription ?? "unknown")
        }
    }

    private func thumbnail(from encURL: URL, key: SymmetricKey, albumID: String) async throws -> Data? {
        let plain = storage.tempURL(for: "thumb-src-\(UUID().uuidString).mp4")
        try crypto.decryptFile(at: encURL, to: plain, key: key)
        defer { crypto.secureWipe(plain) }

        let asset = AVAsset(url: plain)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 400, height: 400)
        let time = CMTime(seconds: min(1.0, asset.duration.seconds), preferredTimescale: 600)
        let cg = try generator.copyCGImage(at: time, actualTime: nil)
        return UIImage(cgImage: cg).jpegData(compressionQuality: 0.7)
    }

    // MARK: - Photos

    func savePhoto(data: Data, albumID: String, checkItemID: String?) throws -> MediaAsset {
        guard let key = try crypto.albumKey(for: albumID) else { throw PipelineError.compositionFailed }
        let id = UUID().uuidString
        let encName = "photo-\(id).enc"
        try crypto.seal(data, using: key).write(to: storage.mediaURL(for: encName), options: .atomic)
        let thumbName = "thumb-\(id).enc"
        if let img = UIImage(data: data), let jpg = img.jpegData(compressionQuality: 0.35) {
            try crypto.seal(jpg, using: key).write(to: storage.mediaURL(for: thumbName), options: .atomic)
        }
        let asset = MediaAsset(
            id: id, albumID: albumID, kind: .photo,
            encryptedFileName: encName, thumbFileName: thumbName,
            duration: nil, createdAt: Date(), checkItemID: checkItemID,
            stepIndex: 0, segmentIndex: 0, caption: nil
        )
        // Persist the metadata index here so every caller (photo capture,
        // signature, bridge import) produces a discoverable asset.
        try storage.saveCodable(asset, as: "asset.\(id)", albumID: albumID)
        return asset
    }
}
