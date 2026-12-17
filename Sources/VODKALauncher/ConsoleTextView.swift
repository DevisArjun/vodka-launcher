import AppKit
import SwiftUI

struct ConsoleTextView: NSViewRepresentable {
    let text: String
    let version: UInt64

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = NSColor(calibratedRed: 0.08, green: 0.09, blue: 0.11, alpha: 1.0)

        let textView = NSTextView()
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = false
        textView.usesFindBar = true
        textView.allowsUndo = false
        textView.drawsBackground = true
        textView.backgroundColor = NSColor(calibratedRed: 0.08, green: 0.09, blue: 0.11, alpha: 1.0)
        textView.textColor = NSColor(calibratedRed: 0.88, green: 0.90, blue: 0.94, alpha: 1.0)
        textView.font = NSFont.monospacedSystemFont(ofSize: 11.5, weight: .regular)
        textView.textContainerInset = NSSize(width: 10, height: 10)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)

        scrollView.documentView = textView
        context.coordinator.textView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard context.coordinator.lastVersion != version,
              let textView = context.coordinator.textView
        else { return }
        context.coordinator.lastVersion = version

        let clipView = scrollView.contentView
        let docHeight = textView.bounds.height
        let visibleBottom = clipView.bounds.origin.y + clipView.bounds.height
        let shouldStickToBottom = docHeight <= clipView.bounds.height || (docHeight - visibleBottom) < 40

        let cleaned = Self.stripANSI(text)
        textView.string = cleaned

        if shouldStickToBottom {
            textView.scrollToEndOfDocument(nil)
        }
    }

    private static func stripANSI(_ input: String) -> String {
        guard input.contains("\u{1B}") else { return input }
        let pattern = "\u{1B}\\[[0-9;?]*[ -/]*[@-~]"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return input }
        let range = NSRange(input.startIndex..., in: input)
        return regex.stringByReplacingMatches(in: input, range: range, withTemplate: "")
    }

    final class Coordinator {
        weak var textView: NSTextView?
        var lastVersion: UInt64 = .max
    }
}
