import SwiftUI
import UIKit

/// Turns individual leaves with UIKit, including the back of each leaf in a facing-page spread.
struct QuranBookCurl<Page: View>: UIViewControllerRepresentable {
    let selected: Int
    let count: Int
    let facing: Bool
    let zoomed: Bool
    let didTurn: (Int) -> Void
    @ViewBuilder let page: (Int) -> Page

    func makeUIViewController(context: Context) -> UIPageViewController {
        let spine: UIPageViewController.SpineLocation = facing ? .mid : .max
        let controller = UIPageViewController(transitionStyle: .pageCurl, navigationOrientation: .horizontal,
                                              options: [.spineLocation: spine.rawValue])
        controller.view.semanticContentAttribute = .forceLeftToRight
        controller.view.backgroundColor = UIColor(MDHColor.paper)
        controller.isDoubleSided = facing
        let coordinator = context.coordinator
        coordinator.update(self, context.environment)
        controller.dataSource = coordinator
        controller.delegate = coordinator
        controller.setViewControllers(coordinator.visiblePages, direction: .reverse, animated: false)
        return controller
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func updateUIViewController(_ controller: UIPageViewController, context: Context) {
        let coordinator = context.coordinator
        coordinator.update(self, context.environment)
        controller.view.backgroundColor = UIColor(MDHColor.paper)
        for gesture in controller.gestureRecognizers {
            if let pan = gesture as? UIPanGestureRecognizer {
                pan.maximumNumberOfTouches = 1
                pan.isEnabled = !zoomed
            } else if gesture is UITapGestureRecognizer {
                gesture.isEnabled = false
            }
        }
        guard !coordinator.isTurning else { return }
        let visible = controller.viewControllers?.compactMap { $0 as? HostedPage } ?? []
        let first = visible.map(\.index).min()
        if first == selected && visible.count == (facing ? 2 : 1) {
            for leaf in visible { leaf.rootView = coordinator.view(for: leaf.index) }
        } else {
            let direction: UIPageViewController.NavigationDirection = selected > (first ?? 0) ? .reverse : .forward
            controller.setViewControllers(coordinator.visiblePages, direction: direction, animated: false)
        }
    }

    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        private var book: QuranBookCurl?
        private var environment = EnvironmentValues()
        private(set) var isTurning = false

        func update(_ book: QuranBookCurl, _ environment: EnvironmentValues) {
            self.book = book
            self.environment = environment
        }

        func view(for index: Int) -> AnyView {
            AnyView(book?.page(index)
                .environment(\.colorScheme, environment.colorScheme)
                .environment(\.locale, environment.locale)
                .environment(\.dynamicTypeSize, environment.dynamicTypeSize)
                .environment(\.layoutDirection, .rightToLeft))
        }

        fileprivate var visiblePages: [HostedPage] {
            guard let book else { return [] }
            // UIKit takes its left leaf first. The Madani edition starts each spread on the right.
            return book.facing ? [host(book.selected + 1), host(book.selected)] : [host(book.selected)]
        }

        private func host(_ index: Int) -> HostedPage {
            HostedPage(index: index, root: view(for: index))
        }

        func pageViewController(_ pageViewController: UIPageViewController,
                                viewControllerBefore viewController: UIViewController) -> UIViewController? {
            guard let current = viewController as? HostedPage, let book, current.index + 1 < book.count else { return nil }
            return host(current.index + 1)
        }

        func pageViewController(_ pageViewController: UIPageViewController,
                                viewControllerAfter viewController: UIViewController) -> UIViewController? {
            guard let current = viewController as? HostedPage, current.index > 0 else { return nil }
            return host(current.index - 1)
        }

        func pageViewController(_ pageViewController: UIPageViewController,
                                willTransitionTo pendingViewControllers: [UIViewController]) {
            isTurning = true
        }

        func pageViewController(_ pageViewController: UIPageViewController, didFinishAnimating finished: Bool,
                                previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
            isTurning = false
            guard completed,
                  let current = pageViewController.viewControllers?.compactMap({ ($0 as? HostedPage)?.index }).min() else { return }
            book?.didTurn(current)
        }
    }
}

private final class HostedPage: UIHostingController<AnyView> {
    let index: Int

    init(index: Int, root: AnyView) {
        self.index = index
        super.init(rootView: root)
        safeAreaRegions = []
        view.backgroundColor = UIColor(MDHColor.paper)
    }

    @MainActor required dynamic init?(coder: NSCoder) { nil }
}
