import UIKit

/// 让单页 / 双页内容 VC 统一被数据源识别
protocol ReaderPageIdentifying: AnyObject {
    var chapterIndex: Int { get }
    var pageIndex: Int { get }
}

/// 双页并排内容 VC（iPad 横屏）
final class ReaderSpreadViewController: UIViewController, ReaderPageIdentifying {
    let chapterIndex: Int
    let pageIndex: Int

    private let leftPage: PageModel
    private let rightPage: PageModel?
    private let leftRect: CGRect
    private let rightRect: CGRect
    private let pageBackground: UIColor
    private let leftView = ReaderPageView()
    private var rightView: ReaderPageView?

    init(chapterIndex: Int, startPage: Int, leftPage: PageModel, rightPage: PageModel?,
         leftRect: CGRect, rightRect: CGRect, pageBackground: UIColor) {
        self.chapterIndex = chapterIndex
        self.pageIndex = startPage
        self.leftPage = leftPage
        self.rightPage = rightPage
        self.leftRect = leftRect
        self.rightRect = rightRect
        self.pageBackground = pageBackground
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = pageBackground

        leftView.backgroundColor = pageBackground
        leftView.content = leftPage.content
        view.addSubview(leftView)

        if let rightPage {
            let v = ReaderPageView()
            v.backgroundColor = pageBackground
            v.content = rightPage.content
            view.addSubview(v)
            rightView = v
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        leftView.frame = leftRect
        rightView?.frame = rightRect
    }
}
