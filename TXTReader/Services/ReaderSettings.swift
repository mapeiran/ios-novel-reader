import Foundation
import Combine
import UIKit

/// 翻页方式（参考 Readingo 的 Page Mode）
enum ReadingDirection: String, CaseIterable, Identifiable {
    case leftToRight = "从左到右"
    case rightToLeft = "从右到左"

    var id: String { rawValue }
}

enum ReaderTextAlignment: String, CaseIterable, Identifiable {
    case justified = "两端对齐"
    case left = "左对齐"
    case center = "居中"
    case right = "右对齐"

    var id: String { rawValue }

    var nsAlignment: NSTextAlignment {
        switch self {
        case .justified: return .justified
        case .left: return .left
        case .center: return .center
        case .right: return .right
        }
    }
}

enum SpeechPlaybackMode: String, CaseIterable, Identifiable {
    case sequential = "顺序播放"
    case repeatPage = "单页循环"

    var id: String { rawValue }
}

enum PageTurnStyle: String, CaseIterable, Identifiable {
    case curl = "仿真翻页"
    case slide = "平移翻页"
    case cover = "覆盖翻页"
    case none = "无动画"
    case scroll = "上下滚动"

    var id: String { rawValue }
}

/// 全局阅读设置（UserDefaults 持久化）
final class ReaderSettings: ObservableObject {
    static let shared = ReaderSettings()

    @Published var fontName: String { didSet { defaults.set(fontName, forKey: "reader.fontName") } }
    @Published var fontSize: CGFloat { didSet { defaults.set(Double(fontSize), forKey: "reader.fontSize") } }
    @Published var lineSpacing: CGFloat { didSet { defaults.set(Double(lineSpacing), forKey: "reader.lineSpacing") } }
    @Published var paragraphSpacing: CGFloat { didSet { defaults.set(Double(paragraphSpacing), forKey: "reader.paragraphSpacing") } }
    @Published var letterSpacing: CGFloat { didSet { defaults.set(Double(letterSpacing), forKey: "reader.letterSpacing") } }
    @Published var margin: CGFloat { didSet { defaults.set(Double(margin), forKey: "reader.margin") } }
    @Published var firstLineIndent: Bool { didSet { defaults.set(firstLineIndent, forKey: "reader.firstLineIndent") } }
    @Published var themeKey: String { didSet { defaults.set(themeKey, forKey: "reader.themeKey") } }
    @Published var pageTurnStyle: PageTurnStyle { didSet { defaults.set(pageTurnStyle.rawValue, forKey: "reader.pageTurnStyle") } }
    @Published var keepScreenOn: Bool { didSet { defaults.set(keepScreenOn, forKey: "reader.keepScreenOn") } }
    @Published var simplifiedChinese: Bool { didSet { defaults.set(simplifiedChinese, forKey: "reader.simplifiedChinese") } }
    @Published var tapToTurn: Bool { didSet { defaults.set(tapToTurn, forKey: "reader.tapToTurn") } }
    @Published var volumeKeyTurn: Bool { didSet { defaults.set(volumeKeyTurn, forKey: "reader.volumeKeyTurn") } }
    @Published var dualPageLandscape: Bool { didSet { defaults.set(dualPageLandscape, forKey: "reader.dualPageLandscape") } }
    @Published var readingDirection: ReadingDirection { didSet { defaults.set(readingDirection.rawValue, forKey: "reader.readingDirection") } }
    @Published var showStatusBar: Bool { didSet { defaults.set(showStatusBar, forKey: "reader.showStatusBar") } }
    @Published var showScrollBar: Bool { didSet { defaults.set(showScrollBar, forKey: "reader.showScrollBar") } }
    @Published var tapZoneRatio: Double { didSet { defaults.set(tapZoneRatio, forKey: "reader.tapZoneRatio") } }
    @Published var showProfileTab: Bool { didSet { defaults.set(showProfileTab, forKey: "reader.showProfileTab") } }
    @Published var autoNightTheme: Bool { didSet { defaults.set(autoNightTheme, forKey: "reader.autoNightTheme") } }
    @Published var nightThemeKey: String { didSet { defaults.set(nightThemeKey, forKey: "reader.nightThemeKey") } }
    @Published var autoOpenLastRead: Bool { didSet { defaults.set(autoOpenLastRead, forKey: "reader.autoOpenLastRead") } }
    @Published var textAlignment: ReaderTextAlignment { didSet { defaults.set(textAlignment.rawValue, forKey: "reader.textAlignment") } }
    @Published var bottomAlignedPagination: Bool { didSet { defaults.set(bottomAlignedPagination, forKey: "reader.bottomAlignedPagination") } }
    @Published var speechRate: Double { didSet { defaults.set(speechRate, forKey: "reader.speechRate") } }
    @Published var speechVoiceID: String { didSet { defaults.set(speechVoiceID, forKey: "reader.speechVoiceID") } }
    @Published var speechAutoContinue: Bool { didSet { defaults.set(speechAutoContinue, forKey: "reader.speechAutoContinue") } }
    @Published var autoScreenOffMinutes: Double { didSet { defaults.set(autoScreenOffMinutes, forKey: "reader.autoScreenOffMinutes") } }
    @Published var speechTimerMinutes: Double { didSet { defaults.set(speechTimerMinutes, forKey: "reader.speechTimerMinutes") } }
    @Published var speechPlaybackMode: SpeechPlaybackMode { didSet { defaults.set(speechPlaybackMode.rawValue, forKey: "reader.speechPlaybackMode") } }
    @Published var speechPitch: Double { didSet { defaults.set(speechPitch, forKey: "reader.speechPitch") } }
    @Published var ttsParagraphStyle: String { didSet { defaults.set(ttsParagraphStyle, forKey: "reader.ttsParagraphStyle") } }
    @Published var ttsAudioMode: String { didSet { defaults.set(ttsAudioMode, forKey: "reader.ttsAudioMode") } }
    @Published var ttsParagraphInterval: Double { didSet { defaults.set(ttsParagraphInterval, forKey: "reader.ttsParagraphInterval") } }
    @Published var ttsResumeAfterInterruption: Bool { didSet { defaults.set(ttsResumeAfterInterruption, forKey: "reader.ttsResumeAfterInterruption") } }
    @Published var ttsTextReplacements: String { didSet { defaults.set(ttsTextReplacements, forKey: "reader.ttsTextReplacements") } }
    @Published var ttsSpecialChars: String { didSet { defaults.set(ttsSpecialChars, forKey: "reader.ttsSpecialChars") } }
    @Published var ttsProvider: String { didSet { defaults.set(ttsProvider, forKey: "reader.ttsProvider") } }
    @Published var azureSpeechKey: String { didSet { defaults.set(azureSpeechKey, forKey: "reader.azureSpeechKey") } }
    @Published var azureSpeechRegion: String { didSet { defaults.set(azureSpeechRegion, forKey: "reader.azureSpeechRegion") } }
    @Published var azureSpeechVoice: String { didSet { defaults.set(azureSpeechVoice, forKey: "reader.azureSpeechVoice") } }
    @Published var openAISpeechKey: String { didSet { defaults.set(openAISpeechKey, forKey: "reader.openAISpeechKey") } }
    @Published var openAISpeechModel: String { didSet { defaults.set(openAISpeechModel, forKey: "reader.openAISpeechModel") } }
    @Published var openAISpeechVoice: String { didSet { defaults.set(openAISpeechVoice, forKey: "reader.openAISpeechVoice") } }
    @Published var openAISpeechBaseURL: String { didSet { defaults.set(openAISpeechBaseURL, forKey: "reader.openAISpeechBaseURL") } }

    @Published var labHapticFeedback: Bool { didSet { defaults.set(labHapticFeedback, forKey: "reader.labHapticFeedback") } }
    @Published var autoReadInterval: Double { didSet { defaults.set(autoReadInterval, forKey: "reader.autoReadInterval") } }
    @Published var showChapterTitle: Bool { didSet { defaults.set(showChapterTitle, forKey: "reader.showChapterTitle") } }
    @Published var chapterTitleSeparateStyle: Bool { didSet { defaults.set(chapterTitleSeparateStyle, forKey: "reader.chapterTitleSeparateStyle") } }
    @Published var chapterTitleSize: Double { didSet { defaults.set(chapterTitleSize, forKey: "reader.chapterTitleSize") } }
    @Published var chapterTitleSpacing: Double { didSet { defaults.set(chapterTitleSpacing, forKey: "reader.chapterTitleSpacing") } }
    @Published var chapterTitleAlignment: String { didSet { defaults.set(chapterTitleAlignment, forKey: "reader.chapterTitleAlignment") } }
    @Published var readerTopLeft: String { didSet { defaults.set(readerTopLeft, forKey: "reader.readerTopLeft") } }
    @Published var readerBottomLeft: String { didSet { defaults.set(readerBottomLeft, forKey: "reader.readerBottomLeft") } }
    @Published var readerBottomRight: String { didSet { defaults.set(readerBottomRight, forKey: "reader.readerBottomRight") } }
    @Published var showReaderProgress: Bool { didSet { defaults.set(showReaderProgress, forKey: "reader.showReaderProgress") } }
    @Published var showReaderBookTitle: Bool { didSet { defaults.set(showReaderBookTitle, forKey: "reader.showReaderBookTitle") } }
    @Published var chapterListFullHeight: Bool { didSet { defaults.set(chapterListFullHeight, forKey: "reader.chapterListFullHeight") } }
    @Published var chapterListTrailing: String { didSet { defaults.set(chapterListTrailing, forKey: "reader.chapterListTrailing") } }
    @Published var bookmarkSortOrder: String { didSet { defaults.set(bookmarkSortOrder, forKey: "reader.bookmarkSortOrder") } }
    @Published var sliderShowButtons: Bool { didSet { defaults.set(sliderShowButtons, forKey: "reader.sliderShowButtons") } }
    @Published var scrollShowStatusBar: Bool { didSet { defaults.set(scrollShowStatusBar, forKey: "reader.scrollShowStatusBar") } }
    @Published var topBarStyle: String { didSet { defaults.set(topBarStyle, forKey: "reader.topBarStyle") } }
    @Published var topBarDropdownStyle: String { didSet { defaults.set(topBarDropdownStyle, forKey: "reader.topBarDropdownStyle") } }
    @Published var readerMenuStyle: String { didSet { defaults.set(readerMenuStyle, forKey: "reader.readerMenuStyle") } }
    @Published var headerText: String { didSet { defaults.set(headerText, forKey: "reader.headerText") } }
    @Published var footerText: String { didSet { defaults.set(footerText, forKey: "reader.footerText") } }
    @Published var shelfAnimation: Bool { didSet { defaults.set(shelfAnimation, forKey: "reader.shelfAnimation") } }
    @Published var noteSortOrder: String { didSet { defaults.set(noteSortOrder, forKey: "reader.noteSortOrder") } }
    @Published var showReaderRemaining: Bool { didSet { defaults.set(showReaderRemaining, forKey: "reader.showReaderRemaining") } }
    @Published var readerBottomBarAutoHide: Bool { didSet { defaults.set(readerBottomBarAutoHide, forKey: "reader.readerBottomBarAutoHide") } }
    @Published var shelfCoverCorner: Bool { didSet { defaults.set(shelfCoverCorner, forKey: "reader.shelfCoverCorner") } }
    @Published var shelfCoverShadow: Bool { didSet { defaults.set(shelfCoverShadow, forKey: "reader.shelfCoverShadow") } }
    @Published var showHighlights: Bool { didSet { defaults.set(showHighlights, forKey: "reader.showHighlights") } }
    @Published var highlightUnderline: Bool { didSet { defaults.set(highlightUnderline, forKey: "reader.highlightUnderline") } }
    @Published var highlightBackground: Bool { didSet { defaults.set(highlightBackground, forKey: "reader.highlightBackground") } }
    @Published var importShowCategory: Bool { didSet { defaults.set(importShowCategory, forKey: "reader.importShowCategory") } }
    @Published var importOpenAfter: Bool { didSet { defaults.set(importOpenAfter, forKey: "reader.importOpenAfter") } }
    @Published var importNoDuplicate: Bool { didSet { defaults.set(importNoDuplicate, forKey: "reader.importNoDuplicate") } }

    @Published var shelfGridColumns: Int { didSet { defaults.set(shelfGridColumns, forKey: "reader.shelfGridColumns") } }
    @Published var shelfClickAction: String { didSet { defaults.set(shelfClickAction, forKey: "reader.shelfClickAction") } }
    @Published var shelfLongPressMenu: String { didSet { defaults.set(shelfLongPressMenu, forKey: "reader.shelfLongPressMenu") } }
    @Published var shelfTopRightMenu: String { didSet { defaults.set(shelfTopRightMenu, forKey: "reader.shelfTopRightMenu") } }
    @Published var shelfOpenCoverAnimation: Bool { didSet { defaults.set(shelfOpenCoverAnimation, forKey: "reader.shelfOpenCoverAnimation") } }
    @Published var shelfPreferCoverSet: Bool { didSet { defaults.set(shelfPreferCoverSet, forKey: "reader.shelfPreferCoverSet") } }
    @Published var shelfCoverTapAction: String { didSet { defaults.set(shelfCoverTapAction, forKey: "reader.shelfCoverTapAction") } }
    @Published var shelfCoverFillMode: String { didSet { defaults.set(shelfCoverFillMode, forKey: "reader.shelfCoverFillMode") } }
    @Published var shelfCategoryCoverTransparent: Bool { didSet { defaults.set(shelfCategoryCoverTransparent, forKey: "reader.shelfCategoryCoverTransparent") } }
    @Published var shelfShowLikes: Bool { didSet { defaults.set(shelfShowLikes, forKey: "reader.shelfShowLikes") } }
    @Published var shelfTopShowCategories: Bool { didSet { defaults.set(shelfTopShowCategories, forKey: "reader.shelfTopShowCategories") } }
    @Published var shelfTopView: String { didSet { defaults.set(shelfTopView, forKey: "reader.shelfTopView") } }
    @Published var themeApplyOnImport: Bool { didSet { defaults.set(themeApplyOnImport, forKey: "reader.themeApplyOnImport") } }
    @Published var themeUseAssociatedReaderTheme: Bool { didSet { defaults.set(themeUseAssociatedReaderTheme, forKey: "reader.themeUseAssociatedReaderTheme") } }
    @Published var themeDayReaderTheme: String { didSet { defaults.set(themeDayReaderTheme, forKey: "reader.themeDayReaderTheme") } }
    @Published var themeNightReaderTheme: String { didSet { defaults.set(themeNightReaderTheme, forKey: "reader.themeNightReaderTheme") } }
    @Published var themeRandomOnLaunch: Bool { didSet { defaults.set(themeRandomOnLaunch, forKey: "reader.themeRandomOnLaunch") } }
    @Published var themeRandomScope: String { didSet { defaults.set(themeRandomScope, forKey: "reader.themeRandomScope") } }
    @Published var tabIconSize: String { didSet { defaults.set(tabIconSize, forKey: "reader.tabIconSize") } }
    @Published var tabShowText: Bool { didSet { defaults.set(tabShowText, forKey: "reader.tabShowText") } }
    @Published var tabBackgroundStyle: String { didSet { defaults.set(tabBackgroundStyle, forKey: "reader.tabBackgroundStyle") } }
    @Published var tabHiddenItems: String { didSet { defaults.set(tabHiddenItems, forKey: "reader.tabHiddenItems") } }
    @Published var highlightMenuMode: String { didSet { defaults.set(highlightMenuMode, forKey: "reader.highlightMenuMode") } }
    @Published var highlightLineStyle: String { didSet { defaults.set(highlightLineStyle, forKey: "reader.highlightLineStyle") } }
    @Published var highlightUnderlineStyle: String { didSet { defaults.set(highlightUnderlineStyle, forKey: "reader.highlightUnderlineStyle") } }
    @Published var highlightChapterTitle: Bool { didSet { defaults.set(highlightChapterTitle, forKey: "reader.highlightChapterTitle") } }
    @Published var highlightThickness: Double { didSet { defaults.set(highlightThickness, forKey: "reader.highlightThickness") } }
    @Published var highlightTextDistance: Double { didSet { defaults.set(highlightTextDistance, forKey: "reader.highlightTextDistance") } }
    @Published var highlightOpacity: Double { didSet { defaults.set(highlightOpacity, forKey: "reader.highlightOpacity") } }
    @Published var highlightUnderlineFollowText: Bool { didSet { defaults.set(highlightUnderlineFollowText, forKey: "reader.highlightUnderlineFollowText") } }
    @Published var highlightTailMark: Bool { didSet { defaults.set(highlightTailMark, forKey: "reader.highlightTailMark") } }
    @Published var noteHighlightStyle: String { didSet { defaults.set(noteHighlightStyle, forKey: "reader.noteHighlightStyle") } }
    @Published var noteListUnderline: Bool { didSet { defaults.set(noteListUnderline, forKey: "reader.noteListUnderline") } }
    @Published var noteUnderline: Bool { didSet { defaults.set(noteUnderline, forKey: "reader.noteUnderline") } }
    @Published var readerMoreMenuSetting: String { didSet { defaults.set(readerMoreMenuSetting, forKey: "reader.readerMoreMenuSetting") } }
    @Published var readerHighlightMenuSetting: String { didSet { defaults.set(readerHighlightMenuSetting, forKey: "reader.readerHighlightMenuSetting") } }
    @Published var readerSetAsMenuSetting: String { didSet { defaults.set(readerSetAsMenuSetting, forKey: "reader.readerSetAsMenuSetting") } }
    @Published var chapterTitleHeight: String { didSet { defaults.set(chapterTitleHeight, forKey: "reader.chapterTitleHeight") } }
    @Published var chapterTitleAreaNumber: String { didSet { defaults.set(chapterTitleAreaNumber, forKey: "reader.chapterTitleAreaNumber") } }
    @Published var readerMenuShowStatusBar: Bool { didSet { defaults.set(readerMenuShowStatusBar, forKey: "reader.readerMenuShowStatusBar") } }
    @Published var readerStatusBarSetting: String { didSet { defaults.set(readerStatusBarSetting, forKey: "reader.readerStatusBarSetting") } }
    @Published var tapTurnAnimation: String { didSet { defaults.set(tapTurnAnimation, forKey: "reader.tapTurnAnimation") } }
    @Published var markReadAt100: Bool { didSet { defaults.set(markReadAt100, forKey: "reader.markReadAt100") } }
    @Published var volumeUpAction: String { didSet { defaults.set(volumeUpAction, forKey: "reader.volumeUpAction") } }
    @Published var volumeDownAction: String { didSet { defaults.set(volumeDownAction, forKey: "reader.volumeDownAction") } }
    @Published var chapterGenerateStrategy: String { didSet { defaults.set(chapterGenerateStrategy, forKey: "reader.chapterGenerateStrategy") } }

    private let defaults = UserDefaults.standard

    private init() {
        let d = UserDefaults.standard
        fontName = d.string(forKey: "reader.fontName") ?? ""
        fontSize = d.object(forKey: "reader.fontSize") != nil ? CGFloat(d.double(forKey: "reader.fontSize")) : 18
        lineSpacing = d.object(forKey: "reader.lineSpacing") != nil ? CGFloat(d.double(forKey: "reader.lineSpacing")) : 6
        paragraphSpacing = d.object(forKey: "reader.paragraphSpacing") != nil ? CGFloat(d.double(forKey: "reader.paragraphSpacing")) : 12
        letterSpacing = d.object(forKey: "reader.letterSpacing") != nil ? CGFloat(d.double(forKey: "reader.letterSpacing")) : 0
        margin = d.object(forKey: "reader.margin") != nil ? CGFloat(d.double(forKey: "reader.margin")) : 16
        firstLineIndent = d.object(forKey: "reader.firstLineIndent") != nil ? d.bool(forKey: "reader.firstLineIndent") : true
        themeKey = d.string(forKey: "reader.themeKey") ?? "theme1"
        pageTurnStyle = PageTurnStyle(rawValue: d.string(forKey: "reader.pageTurnStyle") ?? "") ?? .slide
        keepScreenOn = d.object(forKey: "reader.keepScreenOn") != nil ? d.bool(forKey: "reader.keepScreenOn") : true
        simplifiedChinese = d.object(forKey: "reader.simplifiedChinese") != nil ? d.bool(forKey: "reader.simplifiedChinese") : true
        tapToTurn = d.object(forKey: "reader.tapToTurn") != nil ? d.bool(forKey: "reader.tapToTurn") : true
        volumeKeyTurn = d.bool(forKey: "reader.volumeKeyTurn")
        dualPageLandscape = d.bool(forKey: "reader.dualPageLandscape")
        readingDirection = ReadingDirection(rawValue: d.string(forKey: "reader.readingDirection") ?? "") ?? .leftToRight
        showStatusBar = d.object(forKey: "reader.showStatusBar") != nil ? d.bool(forKey: "reader.showStatusBar") : false
        showScrollBar = d.object(forKey: "reader.showScrollBar") != nil ? d.bool(forKey: "reader.showScrollBar") : true
        tapZoneRatio = d.object(forKey: "reader.tapZoneRatio") != nil ? d.double(forKey: "reader.tapZoneRatio") : 0.33
        showProfileTab = d.object(forKey: "reader.showProfileTab") != nil ? d.bool(forKey: "reader.showProfileTab") : true
        autoNightTheme = d.bool(forKey: "reader.autoNightTheme")
        nightThemeKey = d.string(forKey: "reader.nightThemeKey") ?? "night2"
        autoOpenLastRead = d.bool(forKey: "reader.autoOpenLastRead")
        textAlignment = ReaderTextAlignment(rawValue: d.string(forKey: "reader.textAlignment") ?? "") ?? .justified
        bottomAlignedPagination = d.bool(forKey: "reader.bottomAlignedPagination")
        speechRate = d.object(forKey: "reader.speechRate") != nil ? d.double(forKey: "reader.speechRate") : 0.5
        speechVoiceID = d.string(forKey: "reader.speechVoiceID") ?? ""
        speechAutoContinue = d.object(forKey: "reader.speechAutoContinue") != nil ? d.bool(forKey: "reader.speechAutoContinue") : true
        autoScreenOffMinutes = d.double(forKey: "reader.autoScreenOffMinutes")
        speechTimerMinutes = d.double(forKey: "reader.speechTimerMinutes")
        speechPlaybackMode = SpeechPlaybackMode(rawValue: d.string(forKey: "reader.speechPlaybackMode") ?? "") ?? .sequential
        speechPitch = d.object(forKey: "reader.speechPitch") != nil ? d.double(forKey: "reader.speechPitch") : 1.0
        ttsParagraphStyle = d.string(forKey: "reader.ttsParagraphStyle") ?? "卡片"
        ttsAudioMode = d.string(forKey: "reader.ttsAudioMode") ?? "独占"
        ttsParagraphInterval = d.object(forKey: "reader.ttsParagraphInterval") != nil ? d.double(forKey: "reader.ttsParagraphInterval") : 0.5
        ttsResumeAfterInterruption = d.object(forKey: "reader.ttsResumeAfterInterruption") != nil ? d.bool(forKey: "reader.ttsResumeAfterInterruption") : true
        ttsTextReplacements = d.string(forKey: "reader.ttsTextReplacements") ?? ""
        ttsSpecialChars = d.string(forKey: "reader.ttsSpecialChars") ?? ""
        ttsProvider = d.string(forKey: "reader.ttsProvider") ?? "系统语音"
        azureSpeechKey = d.string(forKey: "reader.azureSpeechKey") ?? ""
        azureSpeechRegion = d.string(forKey: "reader.azureSpeechRegion") ?? "eastasia"
        azureSpeechVoice = d.string(forKey: "reader.azureSpeechVoice") ?? "zh-CN-XiaoxiaoNeural"
        openAISpeechKey = d.string(forKey: "reader.openAISpeechKey") ?? ""
        openAISpeechModel = d.string(forKey: "reader.openAISpeechModel") ?? "tts-1"
        openAISpeechVoice = d.string(forKey: "reader.openAISpeechVoice") ?? "alloy"
        openAISpeechBaseURL = d.string(forKey: "reader.openAISpeechBaseURL") ?? "https://api.openai.com/v1"

        labHapticFeedback = d.bool(forKey: "reader.labHapticFeedback")
        autoReadInterval = d.object(forKey: "reader.autoReadInterval") != nil ? d.double(forKey: "reader.autoReadInterval") : 20
        showChapterTitle = d.object(forKey: "reader.showChapterTitle") != nil ? d.bool(forKey: "reader.showChapterTitle") : true
        chapterTitleSeparateStyle = d.bool(forKey: "reader.chapterTitleSeparateStyle")
        chapterTitleSize = d.object(forKey: "reader.chapterTitleSize") != nil ? d.double(forKey: "reader.chapterTitleSize") : 30
        chapterTitleSpacing = d.object(forKey: "reader.chapterTitleSpacing") != nil ? d.double(forKey: "reader.chapterTitleSpacing") : 25
        chapterTitleAlignment = d.string(forKey: "reader.chapterTitleAlignment") ?? "居中"
        readerTopLeft = d.string(forKey: "reader.readerTopLeft") ?? "章节名"
        readerBottomLeft = d.string(forKey: "reader.readerBottomLeft") ?? "时间"
        readerBottomRight = d.string(forKey: "reader.readerBottomRight") ?? "页码"
        showReaderProgress = d.object(forKey: "reader.showReaderProgress") != nil ? d.bool(forKey: "reader.showReaderProgress") : true
        showReaderBookTitle = d.bool(forKey: "reader.showReaderBookTitle")
        chapterListFullHeight = d.object(forKey: "reader.chapterListFullHeight") != nil ? d.bool(forKey: "reader.chapterListFullHeight") : true
        chapterListTrailing = d.string(forKey: "reader.chapterListTrailing") ?? "页码"
        bookmarkSortOrder = d.string(forKey: "reader.bookmarkSortOrder") ?? "添加时间"
        sliderShowButtons = d.bool(forKey: "reader.sliderShowButtons")
        scrollShowStatusBar = d.object(forKey: "reader.scrollShowStatusBar") != nil ? d.bool(forKey: "reader.scrollShowStatusBar") : true
        topBarStyle = d.string(forKey: "reader.topBarStyle") ?? "大标题"
        topBarDropdownStyle = d.string(forKey: "reader.topBarDropdownStyle") ?? "现代样式"
        readerMenuStyle = d.string(forKey: "reader.readerMenuStyle") ?? "现代样式"
        headerText = d.string(forKey: "reader.headerText") ?? ""
        footerText = d.string(forKey: "reader.footerText") ?? ""
        shelfAnimation = d.bool(forKey: "reader.shelfAnimation")
        noteSortOrder = d.string(forKey: "reader.noteSortOrder") ?? "添加时间"
        showReaderRemaining = d.object(forKey: "reader.showReaderRemaining") != nil ? d.bool(forKey: "reader.showReaderRemaining") : true
        readerBottomBarAutoHide = d.bool(forKey: "reader.readerBottomBarAutoHide")
        shelfCoverCorner = d.object(forKey: "reader.shelfCoverCorner") != nil ? d.bool(forKey: "reader.shelfCoverCorner") : true
        shelfCoverShadow = d.object(forKey: "reader.shelfCoverShadow") != nil ? d.bool(forKey: "reader.shelfCoverShadow") : true
        showHighlights = d.object(forKey: "reader.showHighlights") != nil ? d.bool(forKey: "reader.showHighlights") : true
        highlightUnderline = d.object(forKey: "reader.highlightUnderline") != nil ? d.bool(forKey: "reader.highlightUnderline") : true
        highlightBackground = d.object(forKey: "reader.highlightBackground") != nil ? d.bool(forKey: "reader.highlightBackground") : true
        importShowCategory = d.bool(forKey: "reader.importShowCategory")
        importOpenAfter = d.bool(forKey: "reader.importOpenAfter")
        importNoDuplicate = d.bool(forKey: "reader.importNoDuplicate")
        shelfGridColumns = d.object(forKey: "reader.shelfGridColumns") != nil ? d.integer(forKey: "reader.shelfGridColumns") : 4
        shelfClickAction = d.string(forKey: "reader.shelfClickAction") ?? "阅读"
        shelfLongPressMenu = d.string(forKey: "reader.shelfLongPressMenu") ?? "默认"
        shelfTopRightMenu = d.string(forKey: "reader.shelfTopRightMenu") ?? "默认"
        shelfOpenCoverAnimation = d.object(forKey: "reader.shelfOpenCoverAnimation") != nil ? d.bool(forKey: "reader.shelfOpenCoverAnimation") : false
        shelfPreferCoverSet = d.object(forKey: "reader.shelfPreferCoverSet") != nil ? d.bool(forKey: "reader.shelfPreferCoverSet") : false
        shelfCoverTapAction = d.string(forKey: "reader.shelfCoverTapAction") ?? "阅读"
        shelfCoverFillMode = d.string(forKey: "reader.shelfCoverFillMode") ?? "保持比例"
        shelfCategoryCoverTransparent = d.object(forKey: "reader.shelfCategoryCoverTransparent") != nil ? d.bool(forKey: "reader.shelfCategoryCoverTransparent") : false
        shelfShowLikes = d.object(forKey: "reader.shelfShowLikes") != nil ? d.bool(forKey: "reader.shelfShowLikes") : false
        shelfTopShowCategories = d.object(forKey: "reader.shelfTopShowCategories") != nil ? d.bool(forKey: "reader.shelfTopShowCategories") : false
        shelfTopView = d.string(forKey: "reader.shelfTopView") ?? "默认"
        themeApplyOnImport = d.object(forKey: "reader.themeApplyOnImport") != nil ? d.bool(forKey: "reader.themeApplyOnImport") : false
        themeUseAssociatedReaderTheme = d.object(forKey: "reader.themeUseAssociatedReaderTheme") != nil ? d.bool(forKey: "reader.themeUseAssociatedReaderTheme") : false
        themeDayReaderTheme = d.string(forKey: "reader.themeDayReaderTheme") ?? ""
        themeNightReaderTheme = d.string(forKey: "reader.themeNightReaderTheme") ?? ""
        themeRandomOnLaunch = d.object(forKey: "reader.themeRandomOnLaunch") != nil ? d.bool(forKey: "reader.themeRandomOnLaunch") : false
        themeRandomScope = d.string(forKey: "reader.themeRandomScope") ?? "全部分类"
        tabIconSize = d.string(forKey: "reader.tabIconSize") ?? "标准"
        tabShowText = d.object(forKey: "reader.tabShowText") != nil ? d.bool(forKey: "reader.tabShowText") : true
        tabBackgroundStyle = d.string(forKey: "reader.tabBackgroundStyle") ?? "原生样式"
        tabHiddenItems = d.string(forKey: "reader.tabHiddenItems") ?? ""
        highlightMenuMode = d.string(forKey: "reader.highlightMenuMode") ?? "简易"
        highlightLineStyle = d.string(forKey: "reader.highlightLineStyle") ?? "实线"
        highlightUnderlineStyle = d.string(forKey: "reader.highlightUnderlineStyle") ?? "实线"
        highlightChapterTitle = d.object(forKey: "reader.highlightChapterTitle") != nil ? d.bool(forKey: "reader.highlightChapterTitle") : false
        highlightThickness = d.object(forKey: "reader.highlightThickness") != nil ? d.double(forKey: "reader.highlightThickness") : 1.5
        highlightTextDistance = d.object(forKey: "reader.highlightTextDistance") != nil ? d.double(forKey: "reader.highlightTextDistance") : 2
        highlightOpacity = d.object(forKey: "reader.highlightOpacity") != nil ? d.double(forKey: "reader.highlightOpacity") : 1.0
        highlightUnderlineFollowText = d.object(forKey: "reader.highlightUnderlineFollowText") != nil ? d.bool(forKey: "reader.highlightUnderlineFollowText") : true
        highlightTailMark = d.object(forKey: "reader.highlightTailMark") != nil ? d.bool(forKey: "reader.highlightTailMark") : false
        noteHighlightStyle = d.string(forKey: "reader.noteHighlightStyle") ?? "实线"
        noteListUnderline = d.object(forKey: "reader.noteListUnderline") != nil ? d.bool(forKey: "reader.noteListUnderline") : true
        noteUnderline = d.object(forKey: "reader.noteUnderline") != nil ? d.bool(forKey: "reader.noteUnderline") : true
        readerMoreMenuSetting = d.string(forKey: "reader.readerMoreMenuSetting") ?? "默认"
        readerHighlightMenuSetting = d.string(forKey: "reader.readerHighlightMenuSetting") ?? "简易"
        readerSetAsMenuSetting = d.string(forKey: "reader.readerSetAsMenuSetting") ?? "默认"
        chapterTitleHeight = d.string(forKey: "reader.chapterTitleHeight") ?? "标准"
        chapterTitleAreaNumber = d.string(forKey: "reader.chapterTitleAreaNumber") ?? "页码"
        readerMenuShowStatusBar = d.object(forKey: "reader.readerMenuShowStatusBar") != nil ? d.bool(forKey: "reader.readerMenuShowStatusBar") : true
        readerStatusBarSetting = d.string(forKey: "reader.readerStatusBarSetting") ?? "默认"
        tapTurnAnimation = d.string(forKey: "reader.tapTurnAnimation") ?? "无动画"
        markReadAt100 = d.object(forKey: "reader.markReadAt100") != nil ? d.bool(forKey: "reader.markReadAt100") : true
        volumeUpAction = d.string(forKey: "reader.volumeUpAction") ?? "下一页"
        volumeDownAction = d.string(forKey: "reader.volumeDownAction") ?? "上一页"
        chapterGenerateStrategy = d.string(forKey: "reader.chapterGenerateStrategy") ?? "自动"
    }

    var theme: ReaderTheme { ReaderThemeStore.shared.theme(for: themeKey) }

    func typography(for theme: ReaderTheme) -> Typography {
        Typography(fontName: fontName,
                   fontSize: fontSize,
                   lineSpacing: lineSpacing,
                   paragraphSpacing: paragraphSpacing,
                   letterSpacing: letterSpacing,
                   firstLineIndent: firstLineIndent,
                   textColor: theme.textUIColor,
                   simplified: simplifiedChinese,
                   alignment: textAlignment.nsAlignment,
                   bottomAligned: bottomAlignedPagination,
                   chapterTitleShow: showChapterTitle,
                   chapterTitleSeparate: chapterTitleSeparateStyle,
                   chapterTitleSize: CGFloat(chapterTitleSize),
                   chapterTitleSpacing: CGFloat(chapterTitleSpacing),
                   chapterTitleAlign: chapterTitleAlignment == "左对齐" ? .left : (chapterTitleAlignment == "右对齐" ? .right : .center),
                   chapterTitleHighlight: highlightChapterTitle)
    }

    var typography: Typography { typography(for: theme) }
}