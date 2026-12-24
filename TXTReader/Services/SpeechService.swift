import AVFoundation
import Foundation
import Combine

enum TTSError: LocalizedError {
    case missingConfig(String)
    case invalidURL
    case http(Int, String)
    case unknownProvider

    var errorDescription: String? {
        switch self {
        case .missingConfig(let s): return s
        case .invalidURL: return "API 地址无效"
        case .http(let code, let body): return "HTTP \(code)：\(body.prefix(200))"
        case .unknownProvider: return "未知朗读服务"
        }
    }
}

/// 朗读：系统 AVSpeechSynthesizer / Azure TTS / OpenAI TTS
final class SpeechService: NSObject, ObservableObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    @Published var isSpeaking = false
    @Published var isPaused = false
    var onFinishUtterance: (() -> Void)?
    var onError: ((String) -> Void)?

    private let synthesizer = AVSpeechSynthesizer()
    private var audioPlayer: AVAudioPlayer?
    private var remoteTask: Task<Void, Never>?
    private var chunks: [String] = []
    private var isRemote = false

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    static var chineseVoices: [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("zh") }
    }

    func speak(_ text: String, rate: Float = 0.5, voiceID: String = "", pitch: Float = 1.0) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if ReaderSettings.shared.ttsProvider == "系统语音" {
            configureSession()
            speakSystem(text, rate: rate, voiceID: voiceID, pitch: pitch)
        } else {
            speakRemote(text, rate: rate)
        }
    }

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        let opts: AVAudioSession.CategoryOptions = ReaderSettings.shared.ttsAudioMode == "混合" ? [.mixWithOthers] : []
        try? session.setCategory(.playback, mode: .spokenAudio, options: opts)
        try? session.setActive(true)
    }

    private func speakSystem(_ text: String, rate: Float, voiceID: String, pitch: Float = 1.0) {
        isRemote = false
        remoteTask?.cancel(); remoteTask = nil
        audioPlayer?.stop(); audioPlayer = nil
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        let utterance = AVSpeechUtterance(string: text)
        if !voiceID.isEmpty, let v = AVSpeechSynthesisVoice(identifier: voiceID) {
            utterance.voice = v
        } else {
            utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        }
        utterance.rate = rate
        utterance.pitchMultiplier = min(max(pitch, 0.5), 2.0)
        synthesizer.speak(utterance)
        isSpeaking = true
        isPaused = false
    }

    private func speakRemote(_ text: String, rate: Float) {
        isRemote = true
        remoteTask?.cancel(); remoteTask = nil
        audioPlayer?.stop(); audioPlayer = nil
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        chunks = SpeechService.chunks(of: text)
        isSpeaking = true
        isPaused = false
        playNextChunk()
    }

    private func playNextChunk() {
        guard isRemote else { return }
        guard !chunks.isEmpty else {
            isRemote = false
            isSpeaking = false
            isPaused = false
            onFinishUtterance?()
            return
        }
        let chunk = chunks.removeFirst()
        let rate = Float(ReaderSettings.shared.speechRate)
        let provider = ReaderSettings.shared.ttsProvider
        remoteTask = Task { [weak self] in
            do {
                let data = try await TTSClient.synthesize(text: chunk, rate: rate, provider: provider)
                await MainActor.run {
                    guard let self, self.isRemote else { return }
                    do {
                        let player = try AVAudioPlayer(data: data)
                        player.delegate = self
                        self.audioPlayer = player
                        player.play()
                    } catch {
                        self.failRemote("音频播放失败")
                    }
                }
            } catch {
                await MainActor.run { self?.failRemote(error.localizedDescription) }
            }
        }
    }

    private func failRemote(_ message: String) {
        isRemote = false
        isSpeaking = false
        isPaused = false
        audioPlayer?.stop(); audioPlayer = nil
        onError?(message)
    }

    func togglePause() {
        try? AVAudioSession.sharedInstance().setActive(true)
        if isRemote {
            guard let p = audioPlayer else { return }
            if isPaused { p.play(); isPaused = false }
            else { p.pause(); isPaused = true }
            return
        }
        if synthesizer.isSpeaking {
            if isPaused { synthesizer.continueSpeaking(); isPaused = false }
            else { synthesizer.pauseSpeaking(at: .immediate); isPaused = true }
        }
    }

    func stop() {
        remoteTask?.cancel(); remoteTask = nil
        chunks = []
        isRemote = false
        audioPlayer?.stop(); audioPlayer = nil
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
        isPaused = false
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        DispatchQueue.main.async {
            self.isSpeaking = false
            self.isPaused = false
            self.onFinishUtterance?()
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        DispatchQueue.main.async {
            self.isSpeaking = false
            self.isPaused = false
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async {
            guard self.isRemote else { return }
            self.playNextChunk()
        }
    }

    /// 把长文本按句切成不超过 maxLen 字的小段（OpenAI TTS 限 4096）
    static func chunks(of text: String, maxLen: Int = 800) -> [String] {
        var result: [String] = []
        var cur = ""
        for ch in text {
            cur.append(ch)
            if cur.count >= maxLen && "。！？!?\n".contains(ch) {
                result.append(cur)
                cur = ""
            }
        }
        if !cur.isEmpty { result.append(cur) }
        return result
    }
}

/// 远程 TTS：Azure Cognitive Services + OpenAI audio/speech
enum TTSClient {
    static func synthesize(text: String, rate: Float, provider: String) async throws -> Data {
        switch provider {
        case "Azure 语音": return try await azure(text: text, rate: rate)
        case "OpenAI 语音": return try await openAI(text: text, rate: rate)
        default: throw TTSError.unknownProvider
        }
    }

    private static func azure(text: String, rate: Float) async throws -> Data {
        let s = ReaderSettings.shared
        let key = s.azureSpeechKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let region = s.azureSpeechRegion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, !region.isEmpty else { throw TTSError.missingConfig("Azure 订阅密钥 / 区域未填写") }
        guard let url = URL(string: "https://\(region).tts.speech.microsoft.com/cognitiveservices/v1") else { throw TTSError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 60
        req.setValue(key, forHTTPHeaderField: "Ocp-Apim-Subscription-Key")
        req.setValue("application/ssml+xml", forHTTPHeaderField: "Content-Type")
        req.setValue("audio-24khz-48kbitrate-mono-mp3", forHTTPHeaderField: "X-Microsoft-OutputFormat")
        req.setValue("TXTReader", forHTTPHeaderField: "User-Agent")
        let voice = s.azureSpeechVoice.isEmpty ? "zh-CN-XiaoxiaoNeural" : s.azureSpeechVoice
        let escaped = text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        let pct = Int((rate - 0.5) * 200)
        let pace = pct >= 0 ? "+\(pct)%" : "\(pct)%"
        let ssml = "<speak version='1.0' xml:lang='zh-CN'><voice name='\(voice)'><prosody rate='\(pace)'>\(escaped)</prosody></voice></speak>"
        req.httpBody = ssml.data(using: .utf8)
        let (data, resp) = try await URLSession.shared.data(for: req)
        try check(data: data, resp: resp)
        return data
    }

    private static func openAI(text: String, rate: Float) async throws -> Data {
        let s = ReaderSettings.shared
        let key = s.openAISpeechKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw TTSError.missingConfig("OpenAI API Key 未填写") }
        let base = s.openAISpeechBaseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        guard let url = URL(string: base + "/audio/speech") else { throw TTSError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 60
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let speed = min(4.0, max(0.25, Double(rate) / 0.5))
        let body: [String: Any] = [
            "model": s.openAISpeechModel.isEmpty ? "tts-1" : s.openAISpeechModel,
            "voice": s.openAISpeechVoice.isEmpty ? "alloy" : s.openAISpeechVoice,
            "input": text,
            "response_format": "mp3",
            "speed": speed
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        try check(data: data, resp: resp)
        return data
    }

    private static func check(data: Data, resp: URLResponse) throws {
        guard let http = resp as? HTTPURLResponse else { return }
        guard http.statusCode == 200 else {
            let s = String(data: data.prefix(300), encoding: .utf8) ?? ""
            throw TTSError.http(http.statusCode, s)
        }
    }
}