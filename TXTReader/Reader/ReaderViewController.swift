import UIKit
import CoreText
import SwiftUI
import Combine

/// 单页内容 VC（UIPageViewController 用）
final class ReaderContentViewController: UIViewController, ReaderPageIdentifying {
    let chapterIndex: Int
    let pageIndex: Int
    private let page: PageModel
    private let readRect: CGRect
    private let pageBackground: UIColor
    private let pageView = ReaderPageView()

    init(page: PageModel, readRect: CGRect, pageBackground: UIColor) {
        self.page = page
        self.chapterIndex = page.chapterIndex
        self.pageIndex = page.pageIndex
        self.readRect = readRect
        self.pageBackground = pageBackground
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = pageBackground
        pageView.backgroundColor = pageBackground
        pageView.content = page.content
        view.addSubview(pageView)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        pageView.frame = readRect
    }
}

final class ReaderViewController: UIViewController {

    private let viewModel: ReaderViewModel
    private let settings: ReaderSettings
    private let library: LibraryStore
    private let onClose: () -> Void
    private let stats = ReadingStatsStore.shared
    private let bookmarks = BookmarkStore.shared
    private let highlightStore = HighlightStore.shared
    private let speech = SpeechService()
    private var speechActive = false
    private var lastInteractionDate = Date()
    private var screenOffTimer: Timer?
    private var speechTimer: Timer?

    private let backgroundView = UIView()
    private let backgroundImageView = UIImageView()
    private let pageContainer = UIView()
    private let topBar = UIView()
    private let bottomBar = UIView()
    private let titleLabel = UILabel()
    private let pageLabel = UILabel()
    private let backButton = UIButton(type: .system)
    private let chapterButton = UIButton(type: .system)
    private let bookmarkButton = UIButton(type: .system)
    private let speakButton = UIButton(type: .system)
    private let settingsButton = UIButton(type: .system)
    private let autoButton = UIButton(type: .system)
    private let searchButton = UIButton(type: .system)
    private let sessionLabel = UILabel()
    private let remainingLabel = UILabel()
    private let progressSlider = UISlider()
    private let chapterBottomButton = UIButton(type: .system)
    private let themeButton = UIButton(type: .system)
    private let sliderPrevButton = UIButton(type: .system)
    private let sliderNextButton = UIButton(type: .system)
    private let headerCenterLabel = UILabel()
    private let footerCenterLabel = UILabel()
    private var fullBookPageCache: (bookId: UUID, cumulative: [Int])?
    private let cornerTopLeft = UILabel()
    private let cornerBottomLeft = UILabel()
    private let cornerBottomRight = UILabel()
    private var sessionStart = Date()
    private var elapsedTimer: Timer?

    private var autoReadTimer: Timer?
    private var isAutoReading = false
    private var volumeObserver: VolumeKeyObserver?

    private var pageViewController: UIPageViewController?
    private var frontView: ReaderPageView?
    private var incomingView: ReaderPageView?
    private var panGesture: UIPanGestureRecognizer?

    private var scrollView: UIScrollView?
    private struct ScrollBlock {
        let chapter: Int
        let page: Int
        let top: CGFloat
        let height: CGFloat
    }
    private var scrollBlocks: [ScrollBlock] = []
    private var scrollBusy = false

    private enum PanState {
        case idle
        case dragging(forward: Bool, chapter: Int, page: Int)
    }
    private var panState: PanState = .idle

    private var currentChapter = 0
    private var currentPage = 0
    private var readRect: CGRect = .zero
    private var didSetup = false
    private var controlsVisible = true
    private var cancellables = Set<AnyCancellable>()
    private let dualPageGap: CGFloat = 16

    private var isDualPageActive: Bool {
        guard settings.dualPageLandscape else { return false }
        return view.bounds.width > view.bounds.height && traitCollection.horizontalSizeClass == .regular
    }

    private var effectivePageTurnStyle: PageTurnStyle {
        isDualPageActive ? .curl : settings.pageTurnStyle
    }

    private var effectiveTheme: ReaderTheme {
        let bs = BookSettingsStore.shared.settings(for: viewModel.book.id)
        if let key = bs.themeKey, !key.isEmpty {
            return ReaderThemeStore.shared.theme(for: key)
        }
        if settings.autoNightTheme && traitCollection.userInterfaceStyle == .dark {
            return ReaderThemeStore.shared.theme(for: bs.nightThemeKey ?? settings.nightThemeKey)
        }
        return settings.theme
    }

    /// 有阅读背景图时页面底色透明，露出背景图
    private var pageBackgroundColor: UIColor {
        ReaderBackgroundStore.shared.imageData == nil ? effectiveTheme.backgroundUIColor : .clear
    }

    private var effectiveTypography: Typography {
        var t = settings.typography(for: effectiveTheme)
        let bs = BookSettingsStore.shared.settings(for: viewModel.book.id)
        if bs.overrideTypography == true {
            if let v = bs.fontSize { t.fontSize = v }
            if let v = bs.lineSpacing { t.lineSpacing = v }
            if let v = bs.paragraphSpacing { t.paragraphSpacing = v }
            if let v = bs.firstLineIndent { t.firstLineIndent = v }
        }
        t.bionic = bs.bionicReading ?? false
        return t
    }

    private var rightReadRect: CGRect {
        readRect.offsetBy(dx: readRect.width + dualPageGap, dy: 0)
    }

    private func currentReadRect() -> CGRect {
        if isDualPageActive {
            let margin = settings.margin
            let top = view.safeAreaInsets.top + 40
            let bottom = view.safeAreaInsets.bottom + 48
            let width = max(0, (view.bounds.width - margin * 2 - dualPageGap) / 2)
            return CGRect(x: margin, y: top, width: width, height: max(0, view.bounds.height - top - bottom))
        }
        return ReaderLayout.readRect(in: view.bounds,
                                     safeTop: view.safeAreaInsets.top,
                                     safeBottom: view.safeAreaInsets.bottom,
                                     margin: settings.margin)
    }

    init(book: Book, chapters: [Chapter], settings: ReaderSettings,
         library: LibraryStore, onClose: @escaping () -> Void) {
        self.viewModel = ReaderViewModel(book: book, chapters: chapters, typography: settings.typography)
        self.settings = settings
        self.library = library
        self.onClose = onClose
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var prefersStatusBarHidden: Bool {
        if controlsVisible { return !settings.readerMenuShowStatusBar }
        if settings.pageTurnStyle == .scroll { return !settings.scrollShowStatusBar }
        return !settings.showStatusBar
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle, didSetup {
            applySettings()
        }
    }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupUI()
        bindSettings()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        stats.beginSession(bookId: viewModel.book.id)
        stats.noteOpened(viewModel.book.id)
        UIApplication.shared.isIdleTimerDisabled = settings.keepScreenOn
        sessionStart = Date()
        elapsedTimer?.invalidate()
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            let rec = self.viewModel.makeRecord(chapterIndex: self.currentChapter, pageIndex: self.currentPage)
            self.updateSessionLabels(rec: rec)
        }
        lastInteractionDate = Date()
        startScreenOffTimer()
        if ProcessInfo.processInfo.arguments.contains("-turnPage") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                self?.pageTurn(forward: true)
            }
        }
        if ProcessInfo.processInfo.arguments.contains("-hideControls") { toggleControls() }
        refreshVolumeObserver()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopSpeech()
        stopAutoRead()
        screenOffTimer?.invalidate()
        screenOffTimer = nil
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        volumeObserver?.detach()
        volumeObserver = nil
        saveProgress()
        stats.endSession()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        backgroundView.frame = view.bounds
        backgroundImageView.frame = view.bounds
        pageContainer.frame = view.bounds
        layoutBars()

        let rect = currentReadRect()
        guard rect.width > 0, rect.height > 0 else { return }

        if !didSetup {
            didSetup = true
            readRect = rect
            viewModel.readRect = rect
            viewModel.typography = effectiveTypography
            restoreProgress()
            rebuild()
        } else if rect != readRect {
            let anchor = anchorCharOffset()
            readRect = rect
            viewModel.readRect = rect
            viewModel.invalidatePagination()
            restorePosition(anchor: anchor)
            rebuild()
        }
    }

    // MARK: - UI

    private func setupUI() {
        backgroundView.frame = view.bounds
        view.addSubview(backgroundView)
        backgroundImageView.frame = view.bounds
        backgroundImageView.contentMode = .scaleAspectFill
        backgroundImageView.clipsToBounds = true
        backgroundImageView.alpha = 0.6
        backgroundImageView.isHidden = true
        view.addSubview(backgroundImageView)
        pageContainer.frame = view.bounds
        view.addSubview(pageContainer)
        cornerTopLeft.font = .systemFont(ofSize: 12)
        cornerBottomLeft.font = .systemFont(ofSize: 12)
        cornerBottomRight.font = .systemFont(ofSize: 12)
        cornerBottomRight.textAlignment = .right
        cornerTopLeft.isHidden = true
        cornerBottomLeft.isHidden = true
        cornerBottomRight.isHidden = true
        headerCenterLabel.font = .systemFont(ofSize: 12)
        footerCenterLabel.font = .systemFont(ofSize: 12)
        headerCenterLabel.textAlignment = .center
        footerCenterLabel.textAlignment = .center
        view.addSubview(headerCenterLabel)
        view.addSubview(footerCenterLabel)
        view.addSubview(cornerTopLeft)
        view.addSubview(cornerBottomLeft)
        view.addSubview(cornerBottomRight)
        view.addSubview(topBar)
        view.addSubview(bottomBar)

        titleLabel.font = .systemFont(ofSize: 14, weight: .medium)
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.isHidden = true
        topBar.addSubview(titleLabel)

        backButton.setImage(UIImage(systemName: "chevron.left"), for: .normal)
        backButton.addTarget(self, action: #selector(tapBack), for: .touchUpInside)
        topBar.addSubview(backButton)

        pageLabel.font = .systemFont(ofSize: 12)
        pageLabel.textColor = .secondaryLabel
        bottomBar.addSubview(pageLabel)
        sessionLabel.font = .systemFont(ofSize: 12)
        remainingLabel.font = .systemFont(ofSize: 12)
        remainingLabel.textAlignment = .right
        bottomBar.addSubview(sessionLabel)
        bottomBar.addSubview(remainingLabel)
        progressSlider.minimumValue = 0
        progressSlider.maximumValue = 1
        progressSlider.addTarget(self, action: #selector(progressSliderChanged(_:)), for: .touchUpInside)
        progressSlider.addTarget(self, action: #selector(progressSliderChanged(_:)), for: .touchUpOutside)
        bottomBar.addSubview(progressSlider)
        sliderPrevButton.setImage(UIImage(systemName: "chevron.left"), for: .normal)
        sliderPrevButton.addTarget(self, action: #selector(sliderPrevChapter), for: .touchUpInside)
        bottomBar.addSubview(sliderPrevButton)
        sliderNextButton.setImage(UIImage(systemName: "chevron.right"), for: .normal)
        sliderNextButton.addTarget(self, action: #selector(sliderNextChapter), for: .touchUpInside)
        bottomBar.addSubview(sliderNextButton)
        chapterBottomButton.setImage(UIImage(systemName: "list.bullet"), for: .normal)
        chapterBottomButton.addTarget(self, action: #selector(showChapters), for: .touchUpInside)
        bottomBar.addSubview(chapterBottomButton)
        themeButton.setImage(UIImage(systemName: "lightbulb"), for: .normal)
        themeButton.addTarget(self, action: #selector(showThemeQuick), for: .touchUpInside)
        bottomBar.addSubview(themeButton)

        for (button, symbol, action) in [
            (chapterButton, "list.bullet", #selector(showChapters)),
            (searchButton, "magnifyingglass", #selector(showSearch)),
            (bookmarkButton, "bookmark", #selector(showMarks)),
            (speakButton, "headphones", #selector(toggleSpeech))
        ] {
            button.setImage(UIImage(systemName: symbol), for: .normal)
            button.addTarget(self, action: action, for: .touchUpInside)
            topBar.addSubview(button)
        }
        for (button, symbol, action) in [
            (autoButton, "play.circle", #selector(toggleAutoRead)),
            (settingsButton, "a.square.fill", #selector(showSettings))
        ] {
            button.setImage(UIImage(systemName: symbol), for: .normal)
            button.addTarget(self, action: action, for: .touchUpInside)
            bottomBar.addSubview(button)
        }

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        pageContainer.addGestureRecognizer(tap)

        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.45
        pageContainer.addGestureRecognizer(longPress)

        applyTheme()
        refreshMenuStyle()
    }

    private func layoutBars() {
        let top = view.safeAreaInsets.top
        let bottom = view.safeAreaInsets.bottom
        let h: CGFloat = 44
        let extra: CGFloat = 56

        topBar.frame = CGRect(x: 0, y: 0, width: view.bounds.width, height: top + h)
        bottomBar.frame = CGRect(x: 0, y: view.bounds.height - bottom - h - extra,
                                 width: view.bounds.width, height: bottom + h + extra)

        let bw: CGFloat = 40
        let by = view.bounds.height - bottom - h
        sessionLabel.frame = CGRect(x: 16, y: 0, width: 180, height: 18)
        remainingLabel.frame = CGRect(x: view.bounds.width - 16 - 180, y: 0, width: 180, height: 18)
        let sbW: CGFloat = 26
        sliderPrevButton.isHidden = !settings.sliderShowButtons
        sliderNextButton.isHidden = !settings.sliderShowButtons
        if settings.sliderShowButtons {
            sliderPrevButton.frame = CGRect(x: 12, y: 16, width: sbW, height: 24)
            sliderNextButton.frame = CGRect(x: view.bounds.width - 12 - sbW, y: 16, width: sbW, height: 24)
            progressSlider.frame = CGRect(x: 12 + sbW, y: 18, width: view.bounds.width - 24 - sbW * 2, height: 20)
        } else {
            progressSlider.frame = CGRect(x: 16, y: 18, width: view.bounds.width - 32, height: 20)
        }
        backButton.frame = CGRect(x: 8, y: top + 4, width: 36, height: 36)
        titleLabel.isHidden = !settings.showReaderBookTitle
        if settings.showReaderBookTitle {
            titleLabel.frame = CGRect(x: 60, y: top, width: max(0, view.bounds.width - 60 - bw * 4 - 8), height: h)
        } else {
            titleLabel.frame = .zero
        }

        for (i, b) in [chapterButton, searchButton, bookmarkButton, speakButton].enumerated() {
            b.frame = CGRect(x: view.bounds.width - 8 - CGFloat(i + 1) * bw, y: top, width: bw, height: h)
        }
        settingsButton.frame = CGRect(x: view.bounds.width - bw, y: extra, width: bw, height: h)
        autoButton.frame = CGRect(x: view.bounds.width - bw * 2, y: extra, width: bw, height: h)
        themeButton.frame = CGRect(x: view.bounds.width - bw * 3, y: extra, width: bw, height: h)
        chapterBottomButton.frame = CGRect(x: view.bounds.width - bw * 4, y: extra, width: bw, height: h)
        pageLabel.frame = CGRect(x: 16, y: extra, width: max(0, view.bounds.width - bw * 4 - 24), height: h)
        cornerTopLeft.frame = CGRect(x: 16, y: top + 4, width: view.bounds.width - 32, height: 16)
        headerCenterLabel.frame = CGRect(x: 16, y: top + 4, width: view.bounds.width - 32, height: 16)
        footerCenterLabel.frame = CGRect(x: 16, y: view.bounds.height - bottom - 22, width: view.bounds.width - 32, height: 16)
        cornerBottomLeft.frame = CGRect(x: 16, y: view.bounds.height - bottom - 22, width: 120, height: 16)
        cornerBottomRight.frame = CGRect(x: view.bounds.width - 136, y: view.bounds.height - bottom - 22, width: 120, height: 16)
    }

    private func applyTheme() {
        let theme = effectiveTheme
        let bg = theme.backgroundUIColor
        let fg = theme.textUIColor
        view.backgroundColor = bg
        backgroundView.backgroundColor = bg
        pageContainer.backgroundColor = .clear
        titleLabel.textColor = fg.withAlphaComponent(0.7)
        pageLabel.textColor = fg.withAlphaComponent(0.7)
        for b in [backButton, chapterButton, bookmarkButton, speakButton, autoButton, searchButton, settingsButton, chapterBottomButton, themeButton, sliderPrevButton, sliderNextButton] {
            b.tintColor = fg
            b.setTitleColor(fg, for: .normal)
        }
        headerCenterLabel.textColor = fg.withAlphaComponent(0.6)
        footerCenterLabel.textColor = fg.withAlphaComponent(0.6)
        cornerTopLeft.textColor = fg.withAlphaComponent(0.6)
        cornerBottomLeft.textColor = fg.withAlphaComponent(0.6)
        cornerBottomRight.textColor = fg.withAlphaComponent(0.6)
        sessionLabel.textColor = fg.withAlphaComponent(0.7)
        remainingLabel.textColor = fg.withAlphaComponent(0.7)
        progressSlider.minimumTrackTintColor = fg.withAlphaComponent(0.8)
        progressSlider.maximumTrackTintColor = fg.withAlphaComponent(0.15)
        progressSlider.thumbTintColor = fg
        backButton.layer.cornerRadius = 18
        backButton.layer.borderWidth = 1
        backButton.layer.borderColor = fg.withAlphaComponent(0.2).cgColor
        scrollView?.backgroundColor = bg

        if let data = ReaderBackgroundStore.shared.imageData, let image = UIImage(data: data) {
            backgroundImageView.image = image
            backgroundImageView.isHidden = false
        } else {
            backgroundImageView.image = nil
            backgroundImageView.isHidden = true
        }
    }

    private var autoHideWork: DispatchWorkItem?

    private func scheduleAutoHide() {
        autoHideWork?.cancel()
        guard settings.readerBottomBarAutoHide, controlsVisible else { return }
        let w = DispatchWorkItem { [weak self] in
            guard let self, self.controlsVisible else { return }
            self.toggleControls()
        }
        autoHideWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5, execute: w)
    }

    private func toggleControls() {
        controlsVisible.toggle()
        topBar.isHidden = !controlsVisible
        bottomBar.isHidden = !controlsVisible
        cornerTopLeft.isHidden = controlsVisible
        headerCenterLabel.isHidden = controlsVisible
        footerCenterLabel.isHidden = controlsVisible
        cornerBottomLeft.isHidden = controlsVisible
        cornerBottomRight.isHidden = controlsVisible
        if controlsVisible { scheduleAutoHide() } else { autoHideWork?.cancel() }
        setNeedsStatusBarAppearanceUpdate()
    }

    // MARK: - 自动熄屏

    private func startScreenOffTimer() {
        screenOffTimer?.invalidate()
        screenOffTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            self?.checkScreenOff()
        }
    }

    private func checkScreenOff() {
        let minutes = settings.autoScreenOffMinutes
        if minutes <= 0 {
            UIApplication.shared.isIdleTimerDisabled = settings.keepScreenOn
            return
        }
        let idle = Date().timeIntervalSince(lastInteractionDate)
        UIApplication.shared.isIdleTimerDisabled = idle < minutes * 60
    }

    private func registerInteraction() {
        lastInteractionDate = Date()
        checkScreenOff()
    }

    // MARK: - 设置变更

    private func bindSettings() {
        settings.objectWillChange
            .debounce(for: .milliseconds(120), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in self?.applySettings() }
            .store(in: &cancellables)
        BookSettingsStore.shared.objectWillChange
            .debounce(for: .milliseconds(120), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in self?.applySettings() }
            .store(in: &cancellables)
        ReaderBackgroundStore.shared.objectWillChange
            .debounce(for: .milliseconds(120), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in self?.applySettings() }
            .store(in: &cancellables)
    }

    private func applySettings() {
        refreshMenuStyle()
        setNeedsStatusBarAppearanceUpdate()
        guard didSetup else { return }
        let anchor = anchorCharOffset()
        viewModel.typography = effectiveTypography
        viewModel.invalidatePagination()
        readRect = currentReadRect()
        viewModel.readRect = readRect
        restorePosition(anchor: anchor)
        applyTheme()
        rebuild()
        refreshVolumeObserver()
        setNeedsStatusBarAppearanceUpdate()
    }

    // MARK: - 进度

    private func restoreProgress() {
        guard !viewModel.chapters.isEmpty else { currentChapter = 0; currentPage = 0; return }
        if let record = library.record(for: viewModel.book) {
            let c = viewModel.chapterIndex(forCharOffset: record.charOffset)
            if viewModel.chapters.indices.contains(c) {
                currentChapter = c
                currentPage = viewModel.pageIndex(forCharOffset: record.charOffset, chapterIndex: c)
                alignDualPage()
                return
            }
            currentChapter = min(max(0, record.chapterIndex), viewModel.chapters.count - 1)
            currentPage = max(0, record.pageIndex)
        }
        currentChapter = min(max(0, currentChapter), viewModel.chapters.count - 1)
        alignDualPage()
    }

    private func alignDualPage() {
        if isDualPageActive { currentPage = (currentPage / 2) * 2 }
    }

    private func saveProgress() {
        guard viewModel.chapters.indices.contains(currentChapter) else { return }
        let record = viewModel.makeRecord(chapterIndex: currentChapter, pageIndex: currentPage)
        library.saveProgress(record)
        if settings.markReadAt100, record.percent >= 0.999,
           let b = library.books.first(where: { $0.id == record.bookId }), b.status != .finished {
            library.setStatus(b, .finished)
        }
    }

    private func anchorCharOffset() -> Int {
        guard viewModel.chapters.indices.contains(currentChapter) else { return 0 }
        let pages = viewModel.buildPages(forChapter: currentChapter)
        if pages.indices.contains(currentPage) {
            return viewModel.chapters[currentChapter].start + pages[currentPage].range.location
        }
        return viewModel.chapters[currentChapter].start
    }

    private func restorePosition(anchor: Int) {
        guard !viewModel.chapters.isEmpty else { return }
        let c = viewModel.chapterIndex(forCharOffset: anchor)
        let chapter = min(max(0, c), viewModel.chapters.count - 1)
        currentChapter = chapter
        currentPage = viewModel.pageIndex(forCharOffset: anchor, chapterIndex: chapter)
        if isDualPageActive { currentPage = (currentPage / 2) * 2 }
    }

    private func updateStatus() {
        guard viewModel.chapters.indices.contains(currentChapter) else { return }
        let chapter = viewModel.chapters[currentChapter]
        let pages = viewModel.buildPages(forChapter: currentChapter)
        titleLabel.text = "\(viewModel.book.title) · \(chapter.title)"
        titleLabel.isHidden = !settings.showReaderBookTitle
        let total = max(1, pages.count)
        let rec = viewModel.makeRecord(chapterIndex: currentChapter, pageIndex: currentPage)
        let pct = Int(rec.percent * 100)
        progressSlider.value = Float(rec.percent)
        updateSessionLabels(rec: rec)
        if isDualPageActive && currentPage + 1 < pages.count {
            pageLabel.text = "第 \(currentPage + 1)-\(currentPage + 2)/\(total) 页 · \(pct)%"
        } else {
            pageLabel.text = "第 \(currentPage + 1)/\(total) 页 · \(pct)%"
        }
        let hasBookmark = bookmarks.exists(bookId: viewModel.book.id,
                                           chapterIndex: currentChapter,
                                           charOffset: currentPageStartOffset)
        updateBookmarkButton(hasBookmark)
        headerCenterLabel.text = settings.headerText
        footerCenterLabel.text = settings.footerText
        cornerTopLeft.text = settings.readerTopLeft == "章节名" ? chapter.title : (settings.readerTopLeft == "书名" ? viewModel.book.title : "")
        let timeFmt = DateFormatter()
        timeFmt.dateFormat = "HH:mm"
        cornerBottomLeft.text = settings.readerBottomLeft == "时间" ? timeFmt.string(from: Date()) : ""
        progressSlider.isHidden = !settings.showReaderProgress
        remainingLabel.isHidden = !settings.showReaderRemaining
        if settings.readerBottomRight == "页码" {
            cornerBottomRight.text = "\(currentPage + 1) / \(total)"
        } else if settings.readerBottomRight == "百分比" {
            cornerBottomRight.text = "\(pct)%"
        } else if settings.readerBottomRight == "全文页码" {
            let fp = fullBookPageNumbers()
            cornerBottomRight.text = "\(fp.0) / \(fp.1)"
        } else {
            cornerBottomRight.text = ""
        }
    }

    private func fullBookPageNumbers() -> (Int, Int) {
        if fullBookPageCache?.bookId != viewModel.book.id {
            var cum: [Int] = []
            var total = 0
            for i in 0..<viewModel.chapters.count {
                total += viewModel.buildPages(forChapter: i).count
                cum.append(total)
            }
            fullBookPageCache = (viewModel.book.id, cum)
        }
        let cum = fullBookPageCache?.cumulative ?? []
        let before = currentChapter > 0 && currentChapter - 1 < cum.count ? cum[currentChapter - 1] : 0
        let total = cum.last ?? 0
        return (before + currentPage + 1, total)
    }

    private func remainText(_ secs: Int) -> String {
        if secs >= 3600 { return "\(secs / 3600)小时\(secs % 3600 / 60)分" }
        if secs >= 60 { return "\(secs / 60)分" }
        return "\(secs)秒"
    }

    private func updateSessionLabels(rec: ReadingRecord) {
        let secs = Int(Date().timeIntervalSince(sessionStart))
        sessionLabel.text = "本次时长\(secs)秒"
        if rec.percent > 0.005 && secs > 0 {
            let remain = Int(Double(secs) * (1 - rec.percent) / rec.percent)
            remainingLabel.text = "读完剩余:\(remainText(remain))"
        } else {
            remainingLabel.text = "读完剩余:--"
        }
    }

    @objc private func showThemeQuick() {
        let alert = UIAlertController(title: "阅读主题", message: nil, preferredStyle: .actionSheet)
        for t in ReaderThemeStore.shared.all.prefix(8) {
            alert.addAction(UIAlertAction(title: t.title + (settings.themeKey == t.key ? " ✓" : ""), style: .default) { [weak self] _ in
                self?.settings.themeKey = t.key
            })
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        if let pop = alert.popoverPresentationController { pop.sourceView = themeButton; pop.sourceRect = themeButton.bounds }
        present(alert, animated: true)
    }

    @objc private func sliderPrevChapter() {
        guard currentChapter > 0 else { return }
        jumpTo(chapter: currentChapter - 1)
    }

    @objc private func sliderNextChapter() {
        guard currentChapter + 1 < viewModel.chapters.count else { return }
        jumpTo(chapter: currentChapter + 1)
    }

    private func updateBookmarkButton(_ hasBookmark: Bool) {
        if settings.readerMenuStyle == "传统样式" { bookmarkButton.setTitle(hasBookmark ? "已书签" : "书签", for: .normal) }
        else { bookmarkButton.setImage(UIImage(systemName: hasBookmark ? "bookmark.fill" : "bookmark"), for: .normal) }
    }

    private func updateAutoButton() {
        if settings.readerMenuStyle == "传统样式" { autoButton.setTitle(isAutoReading ? "暂停" : "自动", for: .normal) }
        else { autoButton.setImage(UIImage(systemName: isAutoReading ? "pause.circle" : "play.circle"), for: .normal) }
    }

    private func updateSpeakButton() {
        if settings.readerMenuStyle == "传统样式" { speakButton.setTitle(speechActive ? "停止" : "朗读", for: .normal) }
        else { speakButton.setImage(UIImage(systemName: speechActive ? "stop.circle" : "headphones"), for: .normal) }
    }

    private func refreshMenuStyle() {
        let f = UIFont.systemFont(ofSize: 12)
        if settings.readerMenuStyle == "传统样式" {
            for (b, t) in [(chapterButton, "目录"), (searchButton, "搜索"), (bookmarkButton, "书签"), (speakButton, "朗读"), (chapterBottomButton, "目录"), (themeButton, "主题"), (autoButton, "自动"), (settingsButton, "设置")] {
                b.setImage(nil, for: .normal); b.setTitle(t, for: .normal); b.titleLabel?.font = f
            }
        } else {
            for (b, s) in [(chapterButton, "list.bullet"), (searchButton, "magnifyingglass"), (bookmarkButton, "bookmark"), (speakButton, "headphones"), (chapterBottomButton, "list.bullet"), (themeButton, "lightbulb"), (autoButton, "play.circle"), (settingsButton, "a.square.fill")] {
                b.setTitle(nil, for: .normal); b.setImage(UIImage(systemName: s), for: .normal)
            }
        }
        let hb = bookmarks.exists(bookId: viewModel.book.id, chapterIndex: currentChapter, charOffset: currentPageStartOffset)
        updateBookmarkButton(hb); updateAutoButton(); updateSpeakButton()
    }

    @objc private func progressSliderChanged(_ sender: UISlider) {
        let p = Double(sender.value)
        let len = (viewModel.fullText() as NSString).length
        guard len > 0 else { return }
        jumpTo(offset: Int(Double(len - 1) * p))
    }

    private var currentPageStartOffset: Int {
        guard viewModel.chapters.indices.contains(currentChapter) else { return 0 }
        let pages = viewModel.buildPages(forChapter: currentChapter)
        guard pages.indices.contains(currentPage) else { return viewModel.chapters[currentChapter].start }
        return viewModel.chapters[currentChapter].start + pages[currentPage].range.location
    }

    // MARK: - 重建翻页容器

    private func rebuild() {
        pageViewController?.view.removeFromSuperview()
        pageViewController?.removeFromParent()
        pageViewController = nil
        scrollView?.removeFromSuperview()
        scrollView = nil
        scrollBlocks.removeAll()
        frontView?.removeFromSuperview()
        frontView = nil
        incomingView?.removeFromSuperview()
        incomingView = nil
        panState = .idle
        if let pan = panGesture {
            pageContainer.removeGestureRecognizer(pan)
            panGesture = nil
        }

        switch effectivePageTurnStyle {
        case .curl:
            setupPageViewController(transition: .pageCurl)
        case .slide:
            setupPageViewController(transition: .scroll)
        case .cover, .none:
            setupPagedCustom()
        case .scroll:
            setupScroll()
        }
        updateStatus()
    }

    // MARK: UIPageViewController（仿真 / 平移）

    private func setupPageViewController(transition: UIPageViewController.TransitionStyle) {
        let pvc = UIPageViewController(transitionStyle: transition,
                                       navigationOrientation: .horizontal,
                                       options: nil)
        pvc.dataSource = self
        pvc.delegate = self
        pvc.view.frame = pageContainer.bounds
        pvc.view.backgroundColor = pageBackgroundColor
        addChild(pvc)
        pageContainer.addSubview(pvc.view)
        pvc.didMove(toParent: self)
        pageViewController = pvc
        if let first = makePageController(chapter: currentChapter, page: currentPage) {
            pvc.setViewControllers([first], direction: .forward, animated: false)
        }
    }

    private func makeContent(chapter: Int, page: Int) -> ReaderContentViewController? {
        let pages = viewModel.buildPages(forChapter: chapter)
        guard pages.indices.contains(page) else { return nil }
        return ReaderContentViewController(page: styledPage(pages[page]),
                                           readRect: readRect,
                                           pageBackground: pageBackgroundColor)
    }

    private func makePageController(chapter: Int, page: Int) -> UIViewController? {
        if isDualPageActive { return makeSpreadContent(chapter: chapter, startPage: page) }
        return makeContent(chapter: chapter, page: page)
    }

    private func makeSpreadContent(chapter: Int, startPage: Int) -> UIViewController? {
        let pages = viewModel.buildPages(forChapter: chapter)
        guard pages.indices.contains(startPage) else { return nil }
        let right = startPage + 1 < pages.count ? styledPage(pages[startPage + 1]) : nil
        return ReaderSpreadViewController(chapterIndex: chapter,
                                          startPage: startPage,
                                          leftPage: styledPage(pages[startPage]),
                                          rightPage: right,
                                          leftRect: readRect,
                                          rightRect: rightReadRect,
                                          pageBackground: pageBackgroundColor)
    }

    /// 单页步进 ±1；双页步进 ±2（自动对齐 spread 起始页）
    private func neighborPageStep(currentChapter c: Int, page p: Int, forward: Bool) -> (chapter: Int, page: Int)? {
        if isDualPageActive {
            let pages = viewModel.buildPages(forChapter: c)
            if forward {
                if p + 2 < pages.count { return (c, p + 2) }
                if c + 1 < viewModel.chapters.count { return (c + 1, 0) }
                return nil
            } else {
                if p >= 2 { return (c, p - 2) }
                if c > 0 {
                    let count = viewModel.buildPages(forChapter: c - 1).count
                    if count > 0 { return (c - 1, ((count - 1) / 2) * 2) }
                }
                return nil
            }
        } else {
            let pages = viewModel.buildPages(forChapter: c)
            if forward {
                if p + 1 < pages.count { return (c, p + 1) }
                if c + 1 < viewModel.chapters.count { return (c + 1, 0) }
                return nil
            } else {
                if p > 0 { return (c, p - 1) }
                if c > 0 {
                    let count = viewModel.buildPages(forChapter: c - 1).count
                    if count > 0 { return (c - 1, count - 1) }
                }
                return nil
            }
        }
    }

    // MARK: 自定义分页（覆盖 / 无动画）

    private func setupPagedCustom() {
        let front = ReaderPageView(frame: readRect)
        front.backgroundColor = pageBackgroundColor
        let pages = viewModel.buildPages(forChapter: currentChapter)
        let index = min(currentPage, max(0, pages.count - 1))
        if pages.indices.contains(index) { front.content = displayContent(for: pages[index]) }
        pageContainer.addSubview(front)
        frontView = front

        if settings.pageTurnStyle == .cover {
            let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
            pageContainer.addGestureRecognizer(pan)
            panGesture = pan
        }
    }

    private func neighborPage(forward: Bool) -> (content: NSAttributedString, chapter: Int, page: Int)? {
        var c = currentChapter
        var p = currentPage
        let pages = viewModel.buildPages(forChapter: c)
        if forward {
            if p + 1 < pages.count { p += 1 }
            else if c + 1 < viewModel.chapters.count { c += 1; p = 0 }
            else { return nil }
        } else {
            if p > 0 { p -= 1 }
            else if c > 0 { c -= 1; p = max(0, viewModel.buildPages(forChapter: c).count - 1) }
            else { return nil }
        }
        let target = viewModel.buildPages(forChapter: c)
        guard target.indices.contains(p) else { return nil }
        return (displayContent(for: target[p]), c, p)
    }

    private func instantTurn(forward: Bool) {
        guard let front = frontView, let pending = neighborPage(forward: forward) else { return }
        front.content = pending.content
        commit(chapter: pending.chapter, page: pending.page)
    }

    private func animatedCoverTurn(forward: Bool) {
        guard let front = frontView, let pending = neighborPage(forward: forward) else { return }
        let incoming = ReaderPageView(frame: readRect)
        incoming.backgroundColor = pageBackgroundColor
        incoming.content = pending.content
        let width = view.bounds.width
        incoming.frame.origin.x = readRect.minX + (forward ? width : -width)
        pageContainer.addSubview(incoming)
        UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseOut], animations: {
            incoming.frame.origin.x = self.readRect.minX
        }, completion: { _ in
            front.content = incoming.content
            incoming.removeFromSuperview()
            self.commit(chapter: pending.chapter, page: pending.page)
        })
    }

    @objc private func handlePan(_ pan: UIPanGestureRecognizer) {
        guard settings.pageTurnStyle == .cover, let front = frontView else { return }
        let translation = pan.translation(in: pageContainer)
        let width = view.bounds.width

        switch pan.state {
        case .began:
            incomingView?.removeFromSuperview()
            incomingView = nil
            panState = .idle

        case .changed:
            if case .idle = panState {
                guard abs(translation.x) > 8 else { return }
                let forward = settings.readingDirection == .rightToLeft ? translation.x > 0 : translation.x < 0
                guard let pending = neighborPage(forward: forward) else { return }
                let incoming = ReaderPageView(frame: readRect)
                incoming.backgroundColor = pageBackgroundColor
                incoming.content = pending.content
                incoming.frame.origin.x = readRect.minX + (forward ? width : -width)
                pageContainer.addSubview(incoming)
                incomingView = incoming
                panState = .dragging(forward: forward, chapter: pending.chapter, page: pending.page)
            }
            if case .dragging(let forward, _, _) = panState, let incoming = incomingView {
                incoming.frame.origin.x = readRect.minX + (forward ? width + translation.x : -width + translation.x)
            }

        case .ended, .cancelled:
            guard case .dragging(let forward, let chapter, let page) = panState,
                  let incoming = incomingView else {
                panState = .idle
                return
            }
            let dx = translation.x
            let velocity = pan.velocity(in: pageContainer).x
            let shouldCommit = forward ? (dx < -width * 0.3 || velocity < -500)
                                       : (dx > width * 0.3 || velocity > 500)
            UIView.animate(withDuration: 0.2, delay: 0, options: [.curveEaseOut], animations: {
                incoming.frame.origin.x = self.readRect.minX + (shouldCommit ? 0 : (forward ? width : -width))
            }, completion: { _ in
                if shouldCommit {
                    front.content = incoming.content
                    self.commit(chapter: chapter, page: page)
                }
                incoming.removeFromSuperview()
                self.incomingView = nil
                self.panState = .idle
            })

        default:
            break
        }
    }

    // MARK: 上下滚动

    private func setupScroll() {
        let scroll = UIScrollView(frame: readRect)
        scroll.isPagingEnabled = false
        scroll.showsVerticalScrollIndicator = settings.showScrollBar
        scroll.alwaysBounceVertical = true
        scroll.delegate = self
        scroll.backgroundColor = pageBackgroundColor
        pageContainer.addSubview(scroll)
        scrollView = scroll

        scrollBlocks.removeAll()
        appendScrollChapter(currentChapter)
        if let block = scrollBlocks.first(where: { $0.chapter == currentChapter && $0.page == currentPage }) {
            scroll.setContentOffset(CGPoint(x: 0, y: block.top), animated: false)
        }
    }

    private func appendScrollChapter(_ index: Int) {
        guard let scroll = scrollView, viewModel.chapters.indices.contains(index) else { return }
        guard !scrollBlocks.contains(where: { $0.chapter == index }) else { return }
        let pages = viewModel.buildPages(forChapter: index)
        guard !pages.isEmpty else { return }
        var y = scrollBlocks.last.map { $0.top + $0.height } ?? 0
        for (i, page) in pages.enumerated() {
            let h = max(1, page.textHeight)
            let view = ReaderPageView(frame: CGRect(x: 0, y: y, width: readRect.width, height: h))
            view.backgroundColor = pageBackgroundColor
            view.content = displayContent(for: page)
            scroll.addSubview(view)
            scrollBlocks.append(ScrollBlock(chapter: index, page: i, top: y, height: h))
            y += h
        }
        scroll.contentSize = CGSize(width: readRect.width, height: max(y, readRect.height))
    }

    private func prependScrollChapter(_ index: Int) {
        guard let scroll = scrollView, viewModel.chapters.indices.contains(index) else { return }
        guard !scrollBlocks.contains(where: { $0.chapter == index }) else { return }
        let pages = viewModel.buildPages(forChapter: index)
        guard !pages.isEmpty else { return }
        let added = pages.reduce(CGFloat(0)) { $0 + max(1, $1.textHeight) }

        scrollBlocks = scrollBlocks.map {
            ScrollBlock(chapter: $0.chapter, page: $0.page, top: $0.top + added, height: $0.height)
        }
        for sub in scroll.subviews { sub.frame.origin.y += added }

        var y: CGFloat = 0
        var newBlocks: [ScrollBlock] = []
        for (i, page) in pages.enumerated() {
            let h = max(1, page.textHeight)
            let view = ReaderPageView(frame: CGRect(x: 0, y: y, width: readRect.width, height: h))
            view.backgroundColor = pageBackgroundColor
            view.content = displayContent(for: page)
            scroll.addSubview(view)
            newBlocks.append(ScrollBlock(chapter: index, page: i, top: y, height: h))
            y += h
        }
        scrollBlocks = newBlocks + scrollBlocks
        scroll.contentSize = CGSize(width: readRect.width, height: scroll.contentSize.height + added)
        scroll.setContentOffset(CGPoint(x: 0, y: scroll.contentOffset.y + added), animated: false)
    }

    private func scrollByPage(_ delta: Int) {
        guard let scroll = scrollView else { return }
        let maxY = max(0, scroll.contentSize.height - scroll.bounds.height)
        let target = min(max(0, scroll.contentOffset.y + CGFloat(delta) * scroll.bounds.height), maxY)
        scroll.setContentOffset(CGPoint(x: 0, y: target), animated: true)
    }

    // MARK: - 翻页

    private func goNext() {
        switch effectivePageTurnStyle {
        case .curl, .slide: pageTurn(forward: true)
        case .cover: animatedCoverTurn(forward: true)
        case .none: instantTurn(forward: true)
        case .scroll: scrollByPage(1)
        }
    }

    private func goPrevious() {
        switch effectivePageTurnStyle {
        case .curl, .slide: pageTurn(forward: false)
        case .cover: animatedCoverTurn(forward: false)
        case .none: instantTurn(forward: false)
        case .scroll: scrollByPage(-1)
        }
    }

    private func pageTurn(forward: Bool) {
        guard let next = neighborPageStep(currentChapter: currentChapter,
                                          page: currentPage,
                                          forward: forward) else { return }
        guard let vc = makePageController(chapter: next.chapter, page: next.page) else { return }
        currentChapter = next.chapter
        currentPage = next.page
        pageViewController?.setViewControllers([vc], direction: navigationDirection(for: forward), animated: settings.tapTurnAnimation != "无动画")
        pageDidChange()
    }

    private func commit(chapter: Int, page: Int) {
        currentChapter = chapter
        currentPage = page
        pageDidChange()
    }

    private func pageDidChange() {
        lastInteractionDate = Date()
        if settings.labHapticFeedback { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
        stats.addPageTurn()
        let wordsPages = viewModel.buildPages(forChapter: currentChapter)
        if wordsPages.indices.contains(currentPage) {
            let pageKey = "\(viewModel.book.id.uuidString)|\(currentChapter)|\(wordsPages[currentPage].range.location)"
            stats.addWords(wordsPages[currentPage].content.string.count, pageKey: pageKey)
        }
        updateStatus()
        saveProgress()
    }

    // MARK: - 手势

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        registerInteraction()
        if !controlsVisible || !settings.tapToTurn {
            toggleControls()
            return
        }
        let point = gesture.location(in: view)
        let width = view.bounds.width
        let ratio = CGFloat(settings.tapZoneRatio)
        let rtl = settings.readingDirection == .rightToLeft
        stopAutoRead()
        if point.x < width * ratio {
            if rtl { goNext() } else { goPrevious() }
        } else if point.x > width * (1 - ratio) {
            if rtl { goPrevious() } else { goNext() }
        } else {
            toggleControls()
        }
    }

    private func navigationDirection(for forward: Bool) -> UIPageViewController.NavigationDirection {
        if settings.readingDirection == .rightToLeft { return forward ? .reverse : .forward }
        return forward ? .forward : .reverse
    }

    // MARK: - 长按选句 / 划线

    /// 给页面 attributed string 叠加划线底色
    private func highlightUnderlineStyleValue() -> Int {
        var style: NSUnderlineStyle = settings.highlightThickness >= 2 ? .thick : .single
        switch settings.highlightLineStyle {
        case "虚线": style.insert(.patternDash)
        case "波浪线": style.insert(.patternDot)
        default: break
        }
        if settings.highlightLineStyle == "实线" && settings.highlightUnderlineStyle == "虚线" { style.insert(.patternDash) }
        return style.rawValue
    }

    private func displayContent(for page: PageModel) -> NSAttributedString {
        guard viewModel.chapters.indices.contains(page.chapterIndex) else { return page.content }
        let roles = viewModel.book.roles ?? []
        guard !highlightStore.highlights.isEmpty || !roles.isEmpty else { return page.content }

        let chapter = viewModel.chapters[page.chapterIndex]
        let pageStart = chapter.start + page.range.location
        let pageEnd = pageStart + page.range.length
        let applicable = settings.showHighlights ? highlightStore.highlights.filter {
            $0.bookId == viewModel.book.id && $0.charOffset < pageEnd && $0.charOffset + $0.length > pageStart
        } : []
        guard !applicable.isEmpty || !roles.isEmpty else { return page.content }

        let m = NSMutableAttributedString(attributedString: page.content)
        for h in applicable {
            let localStart = max(0, h.charOffset - pageStart)
            let localEnd = min(page.range.length, h.charOffset + h.length - pageStart)
            guard localEnd > localStart else { continue }
            let range = NSRange(location: localStart, length: localEnd - localStart)
            let color = UIColor(hexString: h.colorHex) ?? .systemYellow
            if settings.highlightBackground {
                m.addAttribute(.backgroundColor, value: color.withAlphaComponent(0.35 * settings.highlightOpacity), range: range)
            }
            if settings.highlightUnderline {
                let ur = settings.highlightUnderlineFollowText ? range : (m.string as NSString).lineRange(for: range)
                m.addAttribute(.underlineStyle, value: highlightUnderlineStyleValue(), range: ur)
                m.addAttribute(.underlineColor, value: color.withAlphaComponent(settings.highlightOpacity), range: ur)
            }
        }
        if settings.highlightTailMark {
            for h in applicable.sorted(by: { $0.charOffset > $1.charOffset }) {
                let localEnd = h.charOffset + h.length - pageStart
                guard localEnd > 0, localEnd <= m.length else { continue }
                let color = (UIColor(hexString: h.colorHex) ?? .systemYellow).withAlphaComponent(settings.highlightOpacity)
                m.insert(NSAttributedString(string: "▍", attributes: [.foregroundColor: color, .font: UIFont.systemFont(ofSize: 10)]), at: localEnd)
            }
        }

        if !roles.isEmpty {
            let ns = m.string as NSString
            for role in roles {
                guard !role.name.isEmpty, let color = UIColor(hexString: role.colorHex) else { continue }
                var search = NSRange(location: 0, length: ns.length)
                while search.location < ns.length {
                    let found = ns.range(of: role.name, options: [], range: search)
                    if found.location == NSNotFound { break }
                    m.addAttribute(.foregroundColor, value: color, range: found)
                    let next = found.location + max(found.length, 1)
                    if next >= ns.length { break }
                    search = NSRange(location: next, length: ns.length - next)
                }
            }
        }
        return m
    }

    private func styledPage(_ page: PageModel) -> PageModel {
        var p = page
        p.content = displayContent(for: page)
        return p
    }

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else { return }
        let point = gesture.location(in: view)
        guard let hit = characterHit(at: point) else { return }
        presentSelectionActions(chapter: hit.chapter, index: hit.index)
    }

    private func characterHit(at point: CGPoint) -> (chapter: Int, index: Int)? {
        if settings.pageTurnStyle == .scroll, let scroll = scrollView, !scrollBlocks.isEmpty {
            let p = scroll.convert(point, from: view)
            guard let block = scrollBlocks.first(where: { p.y >= $0.top && p.y < $0.top + $0.height }) else { return nil }
            let pages = viewModel.buildPages(forChapter: block.chapter)
            guard pages.indices.contains(block.page) else { return nil }
            let page = pages[block.page]
            let local = CGPoint(x: p.x, y: p.y - block.top)
            guard let idx = Self.characterIndex(in: page.content,
                                                rect: CGRect(x: 0, y: 0, width: readRect.width, height: block.height),
                                                point: local) else { return nil }
            return (block.chapter, idx)
        }

        let pages = viewModel.buildPages(forChapter: currentChapter)
        guard pages.indices.contains(currentPage) else { return nil }
        var pageIndex = currentPage
        if isDualPageActive && point.x >= rightReadRect.minX { pageIndex = currentPage + 1 }
        guard pages.indices.contains(pageIndex) else { return nil }
        let rect = pageIndex == currentPage ? readRect : rightReadRect
        let local = CGPoint(x: point.x - rect.minX, y: point.y - rect.minY)
        guard let idx = Self.characterIndex(in: pages[pageIndex].content,
                                            rect: CGRect(origin: .zero, size: rect.size),
                                            point: local) else { return nil }
        return (currentChapter, idx)
    }

    private static func characterIndex(in content: NSAttributedString, rect: CGRect, point: CGPoint) -> Int? {
        guard content.length > 0, rect.width > 0, rect.height > 0 else { return nil }
        let framesetter = CTFramesetterCreateWithAttributedString(content)
        let path = CGPath(rect: CGRect(origin: .zero, size: rect.size), transform: nil)
        let frame = CTFramesetterCreateFrame(framesetter, CFRangeMake(0, 0), path, nil)
        let lines = CTFrameGetLines(frame) as? [CTLine] ?? []
        guard !lines.isEmpty else { return nil }

        var origins = [CGPoint](repeating: .zero, count: lines.count)
        CTFrameGetLineOrigins(frame, CFRangeMake(0, 0), &origins)

        let p = CGPoint(x: point.x, y: rect.height - point.y)
        for (i, line) in lines.enumerated() {
            let origin = origins[i]
            var ascent: CGFloat = 0
            var descent: CGFloat = 0
            var leading: CGFloat = 0
            let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
            let lineTop = origin.y + ascent
            let lineBottom = origin.y - descent
            if p.y <= lineTop, p.y >= lineBottom {
                let x = max(0, min(p.x - origin.x, width))
                let idx = CTLineGetStringIndexForPosition(line, CGPoint(x: x, y: 0))
                if idx != kCFNotFound { return idx }
            }
        }
        return nil
    }

    private func presentSelectionActions(chapter: Int, index: Int) {
        let text = viewModel.chapterText(at: chapter) as NSString
        guard text.length > 0 else { return }
        let clamped = min(max(0, index), text.length - 1)
        let range = Self.sentenceRange(around: clamped, in: text)
        let quote = text.substring(with: range)
        let absOffset = viewModel.chapters[chapter].start + range.location

        let alert = UIAlertController(title: "已选文字", message: String(quote.prefix(80)), preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: "复制", style: .default) { _ in UIPasteboard.general.string = quote })
        var paletteColors: [(String, String)] = [("黄色划线", "#FFD54F"), ("绿色划线", "#A5D6A7"), ("蓝色划线", "#90CAF9"), ("粉色划线", "#F8BBD0")]
        if settings.highlightMenuMode == "进阶" {
            paletteColors += [("紫色划线", "#CE93D8"), ("橙色划线", "#FFCC80"), ("灰色划线", "#B0BEC5")]
            let dn = UserDefaults.standard.string(forKey: "highlightDefaultColor") ?? "黄"
            let dhex = ["黄": "#FFD54F", "绿": "#A5D6A7", "蓝": "#90CAF9", "粉": "#F8BBD0"][dn] ?? "#FFD54F"
            alert.addAction(UIAlertAction(title: "用默认颜色划线（\(dn)）", style: .default) { [weak self] _ in
                self?.addHighlight(chapter: chapter, offset: absOffset, length: range.length, colorHex: dhex, quote: quote, note: "")
            })
        }
        for (name, hex) in paletteColors {
            alert.addAction(UIAlertAction(title: name, style: .default) { [weak self] _ in
                self?.addHighlight(chapter: chapter, offset: absOffset, length: range.length, colorHex: hex, quote: quote, note: "")
            })
        }
        alert.addAction(UIAlertAction(title: "写笔记…", style: .default) { [weak self] _ in
            self?.promptNote(chapter: chapter, offset: absOffset, length: range.length, quote: quote)
        })
        alert.addAction(UIAlertAction(title: "翻译", style: .default) { [weak self] _ in
            self?.translateSelection(quote)
        })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        if let pop = alert.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(alert, animated: true)
    }

    private func translateSelection(_ text: String) {
        if #available(iOS 18.0, *) {
            let host = UIHostingController(rootView: TranslationSheet(text: text))
            present(host, animated: true)
        } else {
            let alert = UIAlertController(title: "翻译", message: "翻译功能需要 iOS 18 或更高版本", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "好", style: .cancel))
            present(alert, animated: true)
        }
    }

    private static func sentenceRange(around index: Int, in text: NSString) -> NSRange {
        let terminators: Set<unichar> = [0x3002, 0xFF01, 0xFF1F, 0x21, 0x3F, 0x3B, 0xFF1B, 0x2026, 0x0A]
        var start = index
        while start > 0, !terminators.contains(text.character(at: start - 1)) { start -= 1 }
        var end = index
        while end < text.length {
            let c = text.character(at: end)
            end += 1
            if terminators.contains(c) { break }
        }
        if end - start > 300 { end = start + 300 }
        if end <= start { end = min(text.length, start + 1) }
        return NSRange(location: start, length: end - start)
    }

    private func addHighlight(chapter: Int, offset: Int, length: Int, colorHex: String, quote: String, note: String) {
        let h = Highlight(bookId: viewModel.book.id, chapterIndex: chapter, charOffset: offset,
                          length: length, colorHex: colorHex,
                          quote: String(quote.prefix(120)), note: note)
        highlightStore.add(h)
        rebuild()
    }

    private func promptNote(chapter: Int, offset: Int, length: Int, quote: String) {
        let alert = UIAlertController(title: "写笔记", message: String(quote.prefix(60)), preferredStyle: .alert)
        alert.addTextField { field in field.placeholder = "写点想法…" }
        alert.addAction(UIAlertAction(title: "保存", style: .default) { [weak self, weak alert] _ in
            let note = alert?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            self?.addHighlight(chapter: chapter, offset: offset, length: length,
                               colorHex: "#FFD54F", quote: quote, note: note)
        })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        present(alert, animated: true)
    }

    // MARK: - 自动阅读

    private var hasNextPage: Bool {
        neighborPageStep(currentChapter: currentChapter, page: currentPage, forward: true) != nil
    }

    @objc private func toggleAutoRead() {
        if isAutoReading { stopAutoRead() } else { startAutoRead() }
    }

    private func startAutoRead() {
        guard hasNextPage else { return }
        isAutoReading = true
        updateAutoButton()
        scheduleAutoReadTimer()
    }

    private func stopAutoRead() {
        isAutoReading = false
        autoReadTimer?.invalidate()
        autoReadTimer = nil
        updateAutoButton()
    }

    private func scheduleAutoReadTimer() {
        autoReadTimer?.invalidate()
        let interval = max(3, settings.autoReadInterval)
        autoReadTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            guard let self, self.isAutoReading else { return }
            guard self.hasNextPage else { self.stopAutoRead(); return }
            self.goNext()
            self.scheduleAutoReadTimer()
        }
    }

    // MARK: - 音量键翻页

    private func performVolumeAction(_ action: String) {
        if action == "上一页" { goPrevious() } else { goNext() }
    }

    private func refreshVolumeObserver() {
        if settings.volumeKeyTurn {
            if volumeObserver == nil {
                let observer = VolumeKeyObserver()
                observer.onVolumeUp = { [weak self] in self?.performVolumeAction(self?.settings.volumeUpAction ?? "") }
                observer.onVolumeDown = { [weak self] in self?.performVolumeAction(self?.settings.volumeDownAction ?? "") }
                observer.attach(to: view)
                volumeObserver = observer
            }
        } else {
            volumeObserver?.detach()
            volumeObserver = nil
        }
    }

    @objc private func tapBack() {
        stopSpeech()
        saveProgress()
        onClose()
    }

    // MARK: - 目录 / 书签 / 设置 / 朗读

    @objc private func showChapters() {
        let list = ChapterListView(chapters: viewModel.chapters, currentIndex: currentChapter) { [weak self] index in
            self?.jumpTo(chapter: index)
        }
        let root = list.environmentObject(settings)
        let host = UIHostingController(rootView: root)
        if let sheet = host.sheetPresentationController {
            sheet.detents = settings.chapterListFullHeight ? [.large()] : [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(host, animated: true)
    }

    private func jumpTo(chapter: Int) {
        guard viewModel.chapters.indices.contains(chapter) else { return }
        currentChapter = chapter
        currentPage = 0
        rebuild()
    }

    @objc private func showMarks() {
        let pages = viewModel.buildPages(forChapter: currentChapter)
        var quote = ""
        if pages.indices.contains(currentPage) {
            quote = String(pages[currentPage].content.string.prefix(100))
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let root = ReaderMarksView(book: viewModel.book,
                                   currentChapter: currentChapter,
                                   currentOffset: currentPageStartOffset,
                                   currentQuote: quote) { [weak self] offset in
            self?.jumpTo(offset: offset)
        }
        present(UIHostingController(rootView: root.environmentObject(settings)), animated: true)
    }

    @objc private func showSearch() {
        let root = ReaderSearchView(text: viewModel.fullText(), chapters: viewModel.chapters) { [weak self] offset in
            self?.jumpTo(offset: offset)
        }
        let host = UIHostingController(rootView: root)
        present(host, animated: true)
    }

    private func jumpTo(offset: Int) {
        guard !viewModel.chapters.isEmpty else { return }
        let c = viewModel.chapterIndex(forCharOffset: offset)
        currentChapter = min(max(0, c), viewModel.chapters.count - 1)
        currentPage = viewModel.pageIndex(forCharOffset: offset, chapterIndex: currentChapter)
        alignDualPage()
        rebuild()
    }

    @objc private func toggleBookmark() {
        let offset = currentPageStartOffset
        if let existing = bookmarks.forBook(viewModel.book.id).first(where: {
            $0.chapterIndex == currentChapter && $0.charOffset == offset
        }) {
            bookmarks.remove(existing)
        } else {
            let ns = viewModel.chapterText(at: currentChapter) as NSString
            let local = max(0, min(offset - viewModel.chapters[currentChapter].start, ns.length))
            let length = min(60, max(0, ns.length - local))
            let excerpt = (length > 0 ? ns.substring(with: NSRange(location: local, length: length)) : "书签")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            bookmarks.add(bookId: viewModel.book.id, chapterIndex: currentChapter,
                          charOffset: offset, excerpt: excerpt.isEmpty ? "书签" : excerpt)
        }
        updateStatus()
    }

    @objc private func showSettings() {
        let host = UIHostingController(rootView: ReaderSettingsSheet(bookID: viewModel.book.id).environmentObject(settings))
        host.modalPresentationStyle = .pageSheet
        if let sheet = host.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        present(host, animated: true)
    }

    @objc private func toggleSpeech() {
        if speech.isSpeaking || speechActive { stopSpeech() }
        let root = ListeningView(book: viewModel.book,
                                 viewModel: viewModel,
                                 initialChapter: currentChapter,
                                 initialOffset: currentPageStartOffset,
                                 onLocate: { [weak self] offset in self?.jumpTo(offset: offset) },
                                 onClose: { [weak self] in self?.dismiss(animated: true) })
        let host = UIHostingController(rootView: root)
        host.modalPresentationStyle = .fullScreen
        present(host, animated: true)
    }

    private func speakCurrentPage() {
        let pages = viewModel.buildPages(forChapter: currentChapter)
        guard pages.indices.contains(currentPage) else { stopSpeech(); return }
        let filtered = TTSTextFilter.apply(pages[currentPage].content.string,
                                            replacements: settings.ttsTextReplacements,
                                            specialChars: settings.ttsSpecialChars)
        speech.speak(filtered,
                     rate: Float(settings.speechRate),
                     voiceID: settings.speechVoiceID)
    }

    private func scheduleSpeechTimer() {
        speechTimer?.invalidate()
        speechTimer = nil
        let minutes = settings.speechTimerMinutes
        guard minutes > 0 else { return }
        speechTimer = Timer.scheduledTimer(withTimeInterval: minutes * 60, repeats: false) { [weak self] _ in
            self?.stopSpeech()
        }
    }

    private func stopSpeech() {
        speechActive = false
        speechTimer?.invalidate()
        speechTimer = nil
        speech.stop()
        speech.onFinishUtterance = nil
        updateSpeakButton()
    }

    private func advanceForSpeech() {
        guard speechActive else { return }
        guard settings.speechAutoContinue else { stopSpeech(); return }
        if settings.speechPlaybackMode == .repeatPage {
            speakCurrentPage()
            return
        }
        let pages = viewModel.buildPages(forChapter: currentChapter)
        let hasNext = currentPage + 1 < pages.count || currentChapter + 1 < viewModel.chapters.count
        guard hasNext else { stopSpeech(); return }
        goNext()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.speakCurrentPage() }
    }
}

// MARK: - UIPageViewControllerDataSource / Delegate

extension ReaderViewController: UIPageViewControllerDataSource, UIPageViewControllerDelegate {

    func pageViewController(_ pageViewController: UIPageViewController,
                            viewControllerBefore viewController: UIViewController) -> UIViewController? {
        guard let content = viewController as? ReaderPageIdentifying else { return nil }
        let forward = settings.readingDirection == .rightToLeft
        guard let prev = neighborPageStep(currentChapter: content.chapterIndex,
                                          page: content.pageIndex, forward: forward) else { return nil }
        return makePageController(chapter: prev.chapter, page: prev.page)
    }

    func pageViewController(_ pageViewController: UIPageViewController,
                            viewControllerAfter viewController: UIViewController) -> UIViewController? {
        guard let content = viewController as? ReaderPageIdentifying else { return nil }
        let forward = settings.readingDirection != .rightToLeft
        guard let next = neighborPageStep(currentChapter: content.chapterIndex,
                                          page: content.pageIndex, forward: forward) else { return nil }
        return makePageController(chapter: next.chapter, page: next.page)
    }

    func pageViewController(_ pageViewController: UIPageViewController,
                            didFinishAnimating finished: Bool,
                            previousViewControllers: [UIViewController],
                            transitionCompleted completed: Bool) {
        guard completed,
              let content = pageViewController.viewControllers?.first as? ReaderPageIdentifying else { return }
        currentChapter = content.chapterIndex
        currentPage = content.pageIndex
        pageDidChange()
    }
}

// MARK: - UIScrollViewDelegate（上下滚动）

extension ReaderViewController: UIScrollViewDelegate {

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        lastInteractionDate = Date()
        guard settings.pageTurnStyle == .scroll, !scrollBusy, !scrollBlocks.isEmpty else { return }
        let y = scrollView.contentOffset.y

        if let block = scrollBlocks.last(where: { $0.top <= y }) ?? scrollBlocks.first {
            if block.chapter != currentChapter || block.page != currentPage {
                currentChapter = block.chapter
                currentPage = block.page
                updateStatus()
                saveProgress()
            }
        }

        let maxLoaded = scrollBlocks.map(\.chapter).max() ?? currentChapter
        let minLoaded = scrollBlocks.map(\.chapter).min() ?? currentChapter
        let bottomGap = scrollView.contentSize.height - (y + scrollView.bounds.height)

        if bottomGap < 600, maxLoaded + 1 < viewModel.chapters.count {
            scrollBusy = true
            appendScrollChapter(maxLoaded + 1)
            scrollBusy = false
        }
        if y < 300, minLoaded > 0 {
            scrollBusy = true
            prependScrollChapter(minLoaded - 1)
            scrollBusy = false
        }
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        guard settings.pageTurnStyle == .scroll else { return }
        saveProgress()
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        guard settings.pageTurnStyle == .scroll else { return }
        if !decelerate { saveProgress() }
    }
}
