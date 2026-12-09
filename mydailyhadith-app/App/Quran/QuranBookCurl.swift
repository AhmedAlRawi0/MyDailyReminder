import SwiftUI
import UIKit

/// Slides between facing pages in single-page mode and curls when turning to another spread.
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
        controller.overrideUserInterfaceStyle = context.environment.colorScheme == .dark ? .dark : .light
        controller.view.semanticContentAttribute = .forceLeftToRight
        controller.view.backgroundColor = UIColor(MDHColor.paper)
        controller.isDoubleSided = facing
        let coordinator = context.coordinator
        coordinator.update(self, context.environment)
        controller.dataSource = coordinator
        controller.delegate = coordinator
        controller.setViewControllers(coordinator.visiblePages, direction: .reverse, animated: false)
        if !facing { coordinator.installSpreadSlide(in: controller) }
        return controller
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func updateUIViewController(_ controller: UIPageViewController, context: Context) {
        let coordinator = context.coordinator
        coordinator.update(self, context.environment)
        controller.overrideUserInterfaceStyle = context.environment.colorScheme == .dark ? .dark : .light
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

    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate, UIGestureRecognizerDelegate {
        @MainActor private struct Slide {
            let overlay: UIView
            let outgoing: UIView
            let incoming: HostedPage
            let direction: CGFloat

            func move(_ distance: CGFloat) {
                outgoing.transform = CGAffineTransform(translationX: direction * distance, y: 0)
                incoming.view.transform = CGAffineTransform(translationX: direction * (distance - overlay.bounds.width), y: 0)
            }
        }

        private var book: QuranBookCurl?
        private var environment = EnvironmentValues()
        private weak var controller: UIPageViewController?
        private var slide: Slide?
        private(set) var isTurning = false

        func update(_ book: QuranBookCurl, _ environment: EnvironmentValues) {
            self.book = book
            self.environment = environment
        }

        func installSpreadSlide(in controller: UIPageViewController) {
            self.controller = controller
            let gesture = UIPanGestureRecognizer(target: self, action: #selector(moveAcrossSpread))
            gesture.maximumNumberOfTouches = 1
            gesture.delegate = self
            for curl in controller.gestureRecognizers where curl is UIPanGestureRecognizer {
                curl.require(toFail: gesture)
            }
            controller.view.addGestureRecognizer(gesture)
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let gesture = gestureRecognizer as? UIPanGestureRecognizer, !isTurning,
                  let book, !book.zoomed else { return false }
            let velocity = gesture.velocity(in: gesture.view)
            guard abs(velocity.x) > abs(velocity.y) else { return false }
            return spreadDestination(for: velocity.x) != nil
        }

        private func spreadDestination(for horizontalVelocity: CGFloat) -> Int? {
            guard let book else { return nil }
            let destination = book.selected + (horizontalVelocity > 0 ? 1 : -1)
            guard (0..<book.count).contains(destination), destination / 2 == book.selected / 2 else { return nil }
            return destination
        }

        @objc private func moveAcrossSpread(_ gesture: UIPanGestureRecognizer) {
            guard let controller else { return }
            let velocity = gesture.velocity(in: controller.view).x
            if gesture.state == .began {
                guard let destination = spreadDestination(for: velocity),
                      let outgoing = controller.viewControllers?.first?.view.snapshotView(afterScreenUpdates: false)
                else { return }
                isTurning = true
                let overlay = UIView(frame: controller.view.bounds)
                overlay.clipsToBounds = true
                overlay.backgroundColor = controller.view.backgroundColor
                overlay.accessibilityElementsHidden = true
                overlay.isUserInteractionEnabled = false
                outgoing.frame = overlay.bounds
                let incoming = host(destination)
                controller.addChild(incoming)
                incoming.view.frame = overlay.bounds
                overlay.addSubview(outgoing)
                overlay.addSubview(incoming.view)
                controller.view.addSubview(overlay)
                incoming.didMove(toParent: controller)
                slide = Slide(overlay: overlay, outgoing: outgoing, incoming: incoming,
                              direction: velocity > 0 ? 1 : -1)
            }
            guard let slide else { return }
            let width = slide.overlay.bounds.width
            let distance = min(width, max(0, gesture.translation(in: controller.view).x * slide.direction))
            slide.move(distance)
            if gesture.state == .ended || gesture.state == .cancelled {
                let finish = gesture.state == .ended &&
                    (distance > width * 0.35 || (distance > MDHSpacing.space3 && velocity * slide.direction > 425))
                UIView.animate(withDuration: 0.2, delay: 0, options: .curveEaseOut) {
                    slide.move(finish ? width : 0)
                } completion: { _ in
                    slide.incoming.willMove(toParent: nil)
                    slide.incoming.view.removeFromSuperview()
                    slide.incoming.removeFromParent()
                    if finish {
                        let index = slide.incoming.index
                        controller.setViewControllers([self.host(index)], direction: .reverse, animated: false)
                        self.book?.didTurn(index)
                    }
                    slide.overlay.removeFromSuperview()
                    self.slide = nil
                    self.isTurning = false
                }
            }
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
