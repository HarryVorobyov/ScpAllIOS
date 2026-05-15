import Foundation
import AVFoundation
internal import Combine

// MARK: - Audio API models

private struct AudioStatusResponse: Decodable {
    let ready: Bool?
    let downloadUrl: String?
    let phase: String?
    let error: String?
    enum CodingKeys: String, CodingKey {
        case ready, downloadUrl = "downloadUrl", phase, error
    }
}

// MARK: - AudioPlayer

@MainActor
final class AudioPlayer: ObservableObject {
    static let shared = AudioPlayer()

    @Published var isLoading = false
    @Published var isPlaying = false
    @Published var errorMessage: String? = nil

    private var player: AVPlayer? = nil
    private var pollTask: Task<Void, Never>? = nil

    private init() {}

    func requestAndPlay(lang: String, htmlFile: String) {
        cancelPoll()
        stopPlayback()
        errorMessage = nil
        isLoading = true

        pollTask = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.postWant(lang: lang, file: htmlFile)
                // Poll every 3s, max ~45 minutes (900 iterations)
                for _ in 0..<900 {
                    try Task.checkCancellation()
                    let status = try await self.getStatus(lang: lang, file: htmlFile)
                    if let err = status.error, !err.isEmpty {
                        self.isLoading = false; self.errorMessage = err; return
                    }
                    if status.ready == true, let urlStr = status.downloadUrl, let url = URL(string: urlStr) {
                        if let local = try? await self.downloadMp3(from: url, lang: lang, htmlFile: htmlFile) {
                            self.isLoading = false
                            self.play(url: local)
                        } else {
                            self.isLoading = false; self.play(url: url)
                        }
                        return
                    }
                    try await Task.sleep(nanoseconds: 3_000_000_000)
                }
                self.isLoading = false
            } catch {
                self.isLoading = false
                if !(error is CancellationError) { self.errorMessage = error.localizedDescription }
            }
        }
    }

    func reset() {
        cancelPoll()
        stopPlayback()
        isLoading = false
        errorMessage = nil
    }

    // MARK: - Private

    private func postWant(lang: String, file: String) async throws {
        let urlStr = normalizedBaseUrl() + "api/scp-audio/v1/want"
        guard let url = URL(string: urlStr) else { return }
        var req = URLRequest(url: url, timeoutInterval: 30)
        req.httpMethod = "POST"
        req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["lang": lang, "file": file])
        _ = try? await URLSession.shared.data(for: req)
    }

    private func getStatus(lang: String, file: String) async throws -> AudioStatusResponse {
        let urlStr = normalizedBaseUrl() + "api/scp-audio/v1/status?lang=\(lang)&file=\(file)"
        guard let url = URL(string: urlStr) else {
            return AudioStatusResponse(ready: false, downloadUrl: nil, phase: nil, error: nil)
        }
        var req = URLRequest(url: url, timeoutInterval: 30)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, _) = try await URLSession.shared.data(for: req)
        return (try? JSONDecoder().decode(AudioStatusResponse.self, from: data))
            ?? AudioStatusResponse(ready: false, downloadUrl: nil, phase: nil, error: nil)
    }

    private func downloadMp3(from url: URL, lang: String, htmlFile: String) async throws -> URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        let dir = caches.appendingPathComponent("scp_audio/\(lang)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let name = (htmlFile as NSString).deletingPathExtension + ".mp3"
        let dest = dir.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: dest.path) { return dest }
        let (tmp, _) = try await URLSession.shared.download(from: url)
        try? FileManager.default.moveItem(at: tmp, to: dest)
        return dest
    }

    private func play(url: URL) {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {}
        player = AVPlayer(url: url)
        player?.play()
        isPlaying = true

        NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime,
                                               object: player?.currentItem,
                                               queue: .main) { [weak self] _ in
            Task { @MainActor in self?.isPlaying = false }
        }
    }

    private func stopPlayback() {
        player?.pause()
        player = nil
        isPlaying = false
    }

    private func cancelPoll() {
        pollTask?.cancel()
        pollTask = nil
    }
}
