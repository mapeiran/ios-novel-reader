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
        shelfCoverCorner = d.bool(forKey: "reader.shelfCoverCorner")
        shelfCoverShadow = d.bool(forKey: "reader.shelfCoverShadow")
        showHighlights = d.object(forKey: "reader.showHighlights") != nil ? d.bool(forKey: "reader.showHighlights") : true
        highlightUnderline = d.object(forKey: "reader.highlightUnderline") != nil ? d.bool(forKey: "reader.highlightUnderline") : true
        highlightBackground = d.object(forKey: "reader.highlightBackground") != nil ? d.bool(forKey: "reader.highlightBackground") : true
        importShowCategory = d.bool(forKey: "reader.importShowCategory")
        importOpenAfter = d.bool(forKey: "reader.importOpenAfter")
        importNoDuplicate = d.bool(forKey: "reader.importNoDuplicate")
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
                   chapterTitleAlign: chapterTitleAlignment == "左对齐" ? .left : (chapterTitleAlignment == "右对齐" ? .right : .center))
    }

    var typography: Typography { typography(for: theme) }
}
