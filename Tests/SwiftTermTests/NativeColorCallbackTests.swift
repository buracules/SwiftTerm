#if os(macOS)
import AppKit
import Testing
@testable import SwiftTerm

/// A native color set on the main thread stays what the view reports, and
/// what OSC 10 and 11 answer with, while older color callbacks still land.
@Suite(.serialized)
@MainActor
struct NativeColorCallbackTests {
    private final class SilentDelegate: TerminalDelegate {
        func send(source: Terminal, data: ArraySlice<UInt8>) {}
    }

    private let foreground = NSColor(srgbRed: 0x22 / 255.0, green: 0x22 / 255.0, blue: 0x1f / 255.0, alpha: 1)
    private let background = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)

    /// The view starts on the default colors and is given its own in the
    /// same main-thread turn, as a host does. Work queued for the main thread
    /// in between runs after the default colors' callbacks and before the
    /// host's: a query answered there gets the host's colors.
    @Test func nativeColorsSetRightAfterCreationAreAnsweredWhileOlderCallbacksLand() async {
        let probe = Terminal(delegate: SilentDelegate())
        var answers: [[Color]] = []
        let view = TerminalView(frame: CGRect(x: 0, y: 0, width: 400, height: 200))
        DispatchQueue.main.async {
            let colors = view.getColors(source: probe)
            answers.append([colors.foreground, colors.background])
        }
        view.nativeForegroundColor = foreground
        view.nativeBackgroundColor = background
        await withCheckedContinuation { done in
            DispatchQueue.main.async {
                let colors = view.getColors(source: probe)
                answers.append([colors.foreground, colors.background])
                done.resume()
            }
        }

        let set = [foreground.getTerminalColor(), background.getTerminalColor()]
        #expect(answers == [set, set])
        #expect(view.nativeBackgroundColor.getTerminalColor() == background.getTerminalColor())
    }

    /// Two colors set in one turn: the first one's callback lands after the
    /// second was set, and leaves the second in place.
    @Test func anEarlierColorsCallbackLeavesTheLaterColorInPlace() async {
        let probe = Terminal(delegate: SilentDelegate())
        let view = TerminalView(frame: CGRect(x: 0, y: 0, width: 400, height: 200))
        view.nativeBackgroundColor = .black
        await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }

        var answers: [Color] = []
        view.nativeBackgroundColor = .red
        DispatchQueue.main.async { answers.append(view.getColors(source: probe).background) }
        view.nativeBackgroundColor = background
        await withCheckedContinuation { done in
            DispatchQueue.main.async {
                answers.append(view.getColors(source: probe).background)
                done.resume()
            }
        }

        #expect(answers == [background.getTerminalColor(), background.getTerminalColor()])
    }
}
#endif
