import SwiftUI
import AVFoundation

/// Readingo iPhone 风格「听书」页
struct ListeningView: View {
    @Environment(\.appPalette) private var palette
    @ObservedObject private var settings = ReaderSettings.shared
    @StateObject private var speech = SpeechService()

    let book: Book
    let viewModel: ReaderViewModel
    let initialOffset: Int
    let onLocate: (Int) -> Void
    let onClose: () -> Void

    @State private var chapterIndex: Int
    @State private var paragraphs: [String] = []
    @State private var paraOffsets: [Int] = []
    @State private var currentPara = 0
    @State private var isPlaying = false
    @State private var didInit = false
    @State private var showSettings = false
    @State private var showMore = false
    @State private var showTOC = false
    @State private var showVoice = false
    @State private var showFilterConfig = false
    @State private var filterReplaceText = ""
    @State private var filterSpecialText = ""
    @State private var errorMessage: String?
    @State private var timerID = 0
    @State private var interruptedWhilePlaying = false

    init(book: Book, viewModel: ReaderViewModel, initialChapter: Int, initialOffset: Int,
         onLocate: @escaping (Int) -> Void, onClose: @escaping () -> Void) {
        self.book = book
        self.viewModel = viewModel
        self.initialOffset = initialOffset
        self.onLocate = onLocate
        self.onClose = onClose
        _chapterIndex = State(initialValue: min(max(0, initialChapter), max(0, viewModel.chapters.count - 1)))
    }

    private var chapter: Chapter? {
        viewModel.chapters.indices.contains(chapterIndex) ? viewModel.chapters[chapterIndex] : nil
    }
    private var chapterTitle: String { chapter?.title ?? "" }

    private var chapterProgress: Int {
        guard !paragraphs.isEmpty else { return 0 }
        return min(100, Int(Double(currentPara) / Double(paragraphs.count) * 100))
    }
    private var fullProgress: Int {
        guard viewModel.chapters.indices.contains(chapterIndex) else { return 0 }
        let total = (viewModel.fullText() as NSString).length
        guard total > 0 else { return 0 }
        let local = paraOffsets.indices.contains(currentPara) ? paraOffsets[currentPara] : 0
        let off = viewModel.chapters[chapterIndex].start + local
        return min(100, Int(Double(off) / Double(total) * 100))
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            paragraphList
        }
        .background(palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .onAppear {
            if !didInit {
                didInit = true
                loadChapter(chapterIndex, toOffset: initialOffset)
            }
        }
        .onDisappear { speech.stop() }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { note in
            handleAudioInterruption(note)
        }
        .sheet(isPresented: $showSettings) { settingsSheet }
        .sheet(isPresented: $showTOC) { tocSheet }
        .alert("听书失败", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("好") { errorMessage = nil }
        } message: { Text(errorMessage ?? "") }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 4) {
            HStack {
                Button { closeAll() } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(palette.textPrimary)
                        .frame(width: 40, height: 40)
                        .background(palette.surface, in: Circle())
                }
                .buttonStyle(.plain)
                Spacer()
                VStack(spacing: 2) {
                    Text(book.title).font(.system(size: 17, weight: .semibold)).foregroundColor(palette.textPrimary).lineLimit(1)
                    Text(chapterTitle).font(.system(size: 12)).foregroundColor(palette.textSecondary).lineLimit(1)
                }
                Spacer()
                Button { closeAll() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(palette.textPrimary)
                        .frame(width: 40, height: 40)
                        .background(palette.surface, in: Circle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            Text("章节进度：\(chapterProgress)%，全文进度：\(fullProgress)%")
                .font(.system(size: 12)).foregroundColor(palette.textSecondary)
            Button("定位原文") { locate() }
                .font(.system(size: 13)).foregroundColor(palette.brand)
        }
        .padding(.bottom, 6)
    }

    // MARK: - Paragraph list

    private var paragraphList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    Text(chapterTitle)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(palette.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(palette.brand.opacity(0.35), lineWidth: 1))

                    ForEach(Array(paragraphs.enumerated()), id: \.offset) { i, p in
                        Text(p)
                            .font(.system(size: 18))
                            .foregroundColor(palette.textPrimary)
                            .lineSpacing(7)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(settings.ttsParagraphStyle == "卡片" ? 14 : 0)
                            .background(
                                settings.ttsParagraphStyle == "卡片"
                                    ? (i == currentPara ? palette.brand.opacity(0.12) : palette.surface)
                                    : Color.clear,
                                in: RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14)
                                .stroke(i == currentPara ? palette.brand.opacity(0.5) : Color.clear, lineWidth: 1))
                            .id(i)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 20)
            }
            .onChange(of: currentPara) { i in
                withAnimation { proxy.scrollTo(i, anchor: .center) }
            }
        }
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        HStack(spacing: 0) {
            barItem("目录", "list.bullet") { showTOC = true }
            barItem("上一章", "backward.end.fill") { goChapter(-1) }
                .disabled(chapterIndex == 0).opacity(chapterIndex == 0 ? 0.35 : 1)
            barItem("听书", isPlaying ? "pause.fill" : "play.fill") { togglePlay() }
            barItem("下一章", "forward.end.fill") { goChapter(1) }
                .disabled(chapterIndex + 1 >= viewModel.chapters.count)
                .opacity(chapterIndex + 1 >= viewModel.chapters.count ? 0.35 : 1)
            barItem("听书设置", "slider.horizontal.3") { showSettings = true }
        }
        .padding(.vertical, 8)
        .background(palette.surface.ignoresSafeArea(edges: .bottom))
    }

    private func barItem(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 22))
                Text(title).font(.system(size: 11))
            }
            .foregroundColor(palette.textPrimary)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Loading & playback

    private func loadChapter(_ idx: Int, toOffset: Int? = nil) {
        guard viewModel.chapters.indices.contains(idx) else { return }
        chapterIndex = idx
        let text = viewModel.chapterText(at: idx)
        var paras: [String] = []
        var offs: [Int] = []
        var loc = 0
        for line in text.components(separatedBy: "\n") {
            let t = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if !t.isEmpty {
                if !(paras.isEmpty && t == viewModel.chapters[idx].title) {
                    paras.append(t)
                    offs.append(loc + max(0, (line as NSString).range(of: t).location))
                }
            }
            loc += (line as NSString).length + 1
        }
        paragraphs = paras
        paraOffsets = offs
        if let toOffset {
            let local = max(0, toOffset - viewModel.chapters[idx].start)
            var found = 0
            for (i, o) in offs.enumerated() where o <= local { found = i }
            currentPara = found
        } else {
            currentPara = 0
        }
    }

    private func togglePlay() {
        if isPlaying {
            speech.togglePause()
            isPlaying = false
            return
        }
        if speech.isPaused {
            speech.togglePause()
            isPlaying = true
            return
        }
        startSpeaking()
    }

    private func startSpeaking() {
        guard !paragraphs.isEmpty else { return }
        isPlaying = true
        errorMessage = nil
        speech.onFinishUtterance = { [self] in advanceAfterUtterance() }
        speech.onError = { [self] msg in
            isPlaying = false
            errorMessage = msg
        }
        startTimerIfNeeded()
        speakCurrent()
    }

    private func speakCurrent() {
        guard paragraphs.indices.contains(currentPara) else { return }
        let text = TTSTextFilter.apply(paragraphs[currentPara],
                                       replacements: settings.ttsTextReplacements,
                                       specialChars: settings.ttsSpecialChars)
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            // 过滤后为空 → 直接跳到下一段
            if currentPara + 1 < paragraphs.count { currentPara += 1; speakCurrent() }
            return
        }
        speech.speak(text,
                     rate: Float(settings.speechRate),
                     voiceID: settings.speechVoiceID,
                     pitch: Float(settings.speechPitch))
    }

    private func advanceAfterUtterance() {
        guard isPlaying else { return }
        let delay = max(0, settings.ttsParagraphInterval)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [self] in
            guard isPlaying else { return }
            if currentPara + 1 < paragraphs.count {
                currentPara += 1
                speakCurrent()
            } else if settings.speechAutoContinue && chapterIndex + 1 < viewModel.chapters.count {
                loadChapter(chapterIndex + 1)
                isPlaying = true
                speakCurrent()
            } else {
                isPlaying = false
            }
        }
    }

    private func goChapter(_ delta: Int) {
        let target = chapterIndex + delta
        guard viewModel.chapters.indices.contains(target) else { return }
        let wasPlaying = isPlaying
        speech.stop()
        isPlaying = false
        loadChapter(target)
        if wasPlaying { startSpeaking() }
    }

    private func handleAudioInterruption(_ note: Notification) {
        guard let info = note.userInfo,
              let raw = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        if type == .began {
            interruptedWhilePlaying = isPlaying
            if isPlaying {
                speech.stop()
                isPlaying = false
            }
        } else if type == .ended {
            let rawOpts = info[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let opts = AVAudioSession.InterruptionOptions(rawValue: rawOpts)
            if interruptedWhilePlaying && settings.ttsResumeAfterInterruption {
                try? AVAudioSession.sharedInstance().setActive(true)
                if speech.isPaused { speech.togglePause(); isPlaying = true }
                else { startSpeaking() }
            }
            interruptedWhilePlaying = false
        }
    }

    private func startTimerIfNeeded() {
        timerID += 1
        let id = timerID
        let minutes = settings.speechTimerMinutes
        guard minutes > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + minutes * 60) {
            if isPlaying && timerID == id { speech.stop(); isPlaying = false }
        }
    }

    private func locate() {
        speech.stop()
        let local = paraOffsets.indices.contains(currentPara) ? paraOffsets[currentPara] : 0
        let offset = viewModel.chapters[chapterIndex].start + local
        onLocate(offset)
        onClose()
    }

    private func closeAll() {
        speech.stop()
        isPlaying = false
        onClose()
    }

    // MARK: - 听书设置

    private var settingsSheet: some View {
        VStack(spacing: 0) {
            HStack {
                Button("更多设置") { showMore = true }.font(.system(size: 13)).foregroundColor(palette.brand)
                Spacer()
                Text("听书设置").font(.system(size: 16, weight: .semibold)).foregroundColor(palette.textPrimary)
                Spacer()
                Button("关闭") { showSettings = false }.font(.system(size: 13)).foregroundColor(palette.brand)
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 12)

            ScrollView {
                VStack(spacing: 14) {
                    engineRow
                    infoRow("引擎配置", value: "系统语音在“声音”里设置")
                    voiceRow
                    timerRow
                    filterRow
                    sliderRow("语速", value: $settings.speechRate, range: 0.3...0.8, fmt: "%.1f")
                    sliderRow("音调", value: $settings.speechPitch, range: 0.5...2.0, fmt: "%.1f")
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
        .background(palette.background.ignoresSafeArea())
        .presentationDetents([.fraction(0.68)])
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $showMore) { moreSheet }
        .sheet(isPresented: $showVoice) { voiceSheet }
        .sheet(isPresented: $showFilterConfig) { filterConfigSheet }
    }

    private func labelRow<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 10) {
            Text(title).font(.system(size: 15)).foregroundColor(palette.textPrimary)
            Spacer(minLength: 0)
            content()
        }
        .padding(.leading, 4)
    }

    private func valuePill(_ value: String) -> some View {
        HStack(spacing: 4) {
            Text(value).font(.system(size: 14)).foregroundColor(palette.textPrimary)
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundColor(palette.textTertiary)
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
    }

    private var engineRow: some View {
        labelRow("听书引擎") {
            Menu {
                ForEach(["系统语音", "Azure 语音", "OpenAI 语音"], id: \.self) { p in
                    Button(p) { settings.ttsProvider = p }
                }
            } label: { valuePill(settings.ttsProvider) }
        }
    }

    private func infoRow(_ title: String, value: String) -> some View {
        labelRow(title) { valuePill(value) }
    }

    private var voiceRow: some View {
        Button { showVoice = true } label: {
            labelRow("声音") { valuePill(voiceName) }
        }.buttonStyle(.plain)
    }

    private var voiceName: String {
        if settings.ttsProvider == "Azure 语音" { return settings.azureSpeechVoice.isEmpty ? "未设置" : settings.azureSpeechVoice }
        if settings.ttsProvider == "OpenAI 语音" { return settings.openAISpeechVoice.isEmpty ? "未设置" : settings.openAISpeechVoice }
        if let v = SpeechService.chineseVoices.first(where: { $0.identifier == settings.speechVoiceID }) { return v.name }
        return "默认中文语音"
    }

    private var timerRow: some View {
        labelRow("定时") {
            Menu {
                Button("不定时") { settings.speechTimerMinutes = 0 }
                ForEach([15.0, 30.0, 60.0], id: \.self) { m in
                    Button("\(Int(m)) 分钟") { settings.speechTimerMinutes = m }
                }
            } label: { valuePill(settings.speechTimerMinutes <= 0 ? "不定时" : "\(Int(settings.speechTimerMinutes)) 分钟") }
        }
    }

    private func sliderRow(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, fmt: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.system(size: 15)).foregroundColor(palette.textPrimary)
                Spacer()
                Text(String(format: fmt, value.wrappedValue)).font(.system(size: 13)).foregroundColor(palette.textSecondary)
            }
            Slider(value: value, in: range, step: 0.05)
        }
    }

    // MARK: - 更多设置

    private var moreSheet: some View {
        VStack(spacing: 0) {
            ZStack {
                HStack {
                    Button { showMore = false } label: {
                        Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundColor(palette.textPrimary)
                            .frame(width: 32, height: 32).background(palette.surface, in: Circle())
                    }.buttonStyle(.plain)
                    Spacer()
                }
                Text("听书更多设置").font(.system(size: 17, weight: .semibold)).foregroundColor(palette.textPrimary)
            }
            .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("段落样式").font(.system(size: 15)).foregroundColor(palette.textPrimary)
                            Spacer()
                            Menu {
                                Button("标准样式") { settings.ttsParagraphStyle = "标准" }
                                Button("卡片样式") { settings.ttsParagraphStyle = "卡片" }
                            } label: { valuePill(settings.ttsParagraphStyle == "标准" ? "标准样式" : "卡片") }
                        }
                        Text("标准样式只显示文字，卡片样式显示段落背景。").font(.system(size: 11)).foregroundColor(palette.textTertiary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("听书播放模式").font(.system(size: 15)).foregroundColor(palette.textPrimary)
                            Spacer()
                            Menu {
                                Button("独占") { settings.ttsAudioMode = "独占" }
                                Button("混合") { settings.ttsAudioMode = "混合" }
                            } label: { valuePill(settings.ttsAudioMode) }
                        }
                        Text("独占时会暂停其他音源，混合时可与其他音源同时播放。").font(.system(size: 11)).foregroundColor(palette.textTertiary)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("段落间隔").font(.system(size: 15)).foregroundColor(palette.textPrimary)
                            Spacer()
                            Text(String(format: "%.1fs", settings.ttsParagraphInterval)).font(.system(size: 13)).foregroundColor(palette.textSecondary)
                        }
                        Slider(value: $settings.ttsParagraphInterval, in: 0...2.0, step: 0.1)
                        Text("仅非内置 TTS 引擎生效，用于控制段落之间的等待时间。").font(.system(size: 11)).foregroundColor(palette.textTertiary)
                    }
                    Toggle(isOn: $settings.ttsResumeAfterInterruption) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("被打断时恢复播放").font(.system(size: 15)).foregroundColor(palette.textPrimary)
                            Text("接电话、闹钟等打断结束后，自动继续听书播放。").font(.system(size: 11)).foregroundColor(palette.textTertiary)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
        .background(palette.background.ignoresSafeArea())
        .presentationDetents([.fraction(0.62)])
        .presentationDragIndicator(.visible)
    }

    // MARK: - 目录

    private var tocSheet: some View {
        VStack(spacing: 0) {
            HStack {
                Text("目录").font(.system(size: 17, weight: .semibold)).foregroundColor(palette.textPrimary)
                Spacer()
                Button("关闭") { showTOC = false }.font(.system(size: 14)).foregroundColor(palette.brand)
            }
            .padding(.horizontal, 16).padding(.top, 18).padding(.bottom, 8)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(viewModel.chapters) { c in
                        Button { selectFromTOC(c.index) } label: {
                            HStack {
                                Text(c.title).font(.system(size: 15, weight: c.index == chapterIndex ? .semibold : .regular))
                                    .foregroundColor(c.index == chapterIndex ? palette.brand : palette.textPrimary)
                                Spacer()
                                if c.index == chapterIndex { Image(systemName: "speaker.wave.2.fill").font(.system(size: 11)).foregroundColor(palette.brand) }
                            }
                            .padding(.vertical, 11).padding(.horizontal, 16)
                            .contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        Divider().opacity(0.3).padding(.leading, 16)
                    }
                }
            }
        }
        .background(palette.background.ignoresSafeArea())
        .presentationDetents([.large])
    }

    private func selectFromTOC(_ idx: Int) {
        let wasPlaying = isPlaying
        speech.stop()
        isPlaying = false
        loadChapter(idx)
        showTOC = false
        if wasPlaying { startSpeaking() }
    }

    // MARK: - 文本过滤

    private var filterRow: some View {
        Button {
            filterReplaceText = settings.ttsTextReplacements
            filterSpecialText = settings.ttsSpecialChars
            showFilterConfig = true
        } label: {
            labelRow("文本过滤") { valuePill(filterSummary) }
        }.buttonStyle(.plain)
    }

    private var filterSummary: String {
        if settings.ttsTextReplacements.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
           settings.ttsSpecialChars.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "文本过滤"
        }
        return "已配置"
    }

    private var filterConfigSheet: some View {
        VStack(spacing: 0) {
            ZStack {
                HStack {
                    Button { showFilterConfig = false } label: {
                        Image(systemName: "xmark").font(.system(size: 15, weight: .bold)).foregroundColor(palette.textPrimary)
                            .frame(width: 36, height: 36).background(palette.surface, in: Circle())
                    }.buttonStyle(.plain)
                    Spacer()
                }
                Text("过滤配置").font(.system(size: 17, weight: .semibold)).foregroundColor(palette.textPrimary)
                HStack {
                    Spacer()
                    Button { saveFilterConfig() } label: {
                        Text("保存").font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                            .padding(.horizontal, 16).padding(.vertical, 7)
                            .background(palette.brand, in: Capsule())
                    }.buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 6)

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text("文字替换").font(.system(size: 17, weight: .semibold)).foregroundColor(palette.textPrimary).padding(.top, 8)
                    TextEditor(text: $filterReplaceText)
                        .font(.system(size: 15))
                        .frame(height: 150)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.divider.opacity(0.4), lineWidth: 1))
                    Text("如果某些字读音不正确，可以在这里使用另外发音的字来替代。\n格式：旧=新")
                        .font(.system(size: 12)).foregroundColor(palette.textSecondary)

                    Text("特殊字符").font(.system(size: 17, weight: .semibold)).foregroundColor(palette.textPrimary).padding(.top, 14)
                    TextEditor(text: $filterSpecialText)
                        .font(.system(size: 15))
                        .frame(height: 150)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.divider.opacity(0.4), lineWidth: 1))
                    Text("如果遇到导致阅读中断，或者其它影响阅读的文字，可以填到这里，会自动过滤这些文字")
                        .font(.system(size: 12)).foregroundColor(palette.textSecondary)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
        .background(palette.background.ignoresSafeArea())
        .presentationDetents([.large])
    }

    private func saveFilterConfig() {
        settings.ttsTextReplacements = filterReplaceText
        settings.ttsSpecialChars = filterSpecialText
        showFilterConfig = false
    }

    // MARK: - 声音

    private var voiceSheet: some View {
        VStack(spacing: 0) {
            HStack {
                Button("关闭") { showVoice = false }.font(.system(size: 14)).foregroundColor(palette.brand)
                Spacer()
                Text("选择声音").font(.system(size: 17, weight: .semibold)).foregroundColor(palette.textPrimary)
                Spacer()
                Text("关闭").font(.system(size: 14)).opacity(0)
            }
            .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 8)

            Text("下载更多语音包请前往“设置”-“辅助功能”-“朗读内容”-“声音”")
                .font(.system(size: 12)).foregroundColor(palette.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24).padding(.bottom, 8)

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(SpeechService.chineseVoices, id: \.identifier) { v in
                        Button {
                            settings.speechVoiceID = v.identifier
                            showVoice = false
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(v.name).font(.system(size: 16)).foregroundColor(palette.textPrimary)
                                    Text(v.language).font(.system(size: 11)).foregroundColor(palette.textTertiary)
                                }
                                Spacer()
                                if v.identifier == settings.speechVoiceID { Image(systemName: "checkmark").foregroundColor(palette.brand) }
                            }
                            .padding(.vertical, 10).padding(.horizontal, 16)
                            .contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        Divider().opacity(0.3).padding(.leading, 16)
                    }
                }
            }
        }
        .background(palette.background.ignoresSafeArea())
        .presentationDetents([.large])
    }
}