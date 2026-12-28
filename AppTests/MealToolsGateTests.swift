import Foundation
import Testing
@testable import Fridge

@Suite("Meal tools gate")
struct MealToolsGateTests {
    @Test("키보드가 떠 있을 때 닫으면 다 내려간 다음에 도구와 탭 바가 함께 나와요")
    func waitsForKeyboard() {
        var gate = MealToolsGate()
        #expect(gate.showsTools(isWriting: false) && !gate.hidesTabBar(isWritingOnPaper: false))
        gate.startedWriting()
        gate.keyboardShows()
        #expect(!gate.showsTools(isWriting: true) && gate.hidesTabBar(isWritingOnPaper: true))
        gate.stoppedWriting(onPaper: true)
        #expect(!gate.showsTools(isWriting: false) && gate.hidesTabBar(isWritingOnPaper: false))
        gate.keyboardHid()
        #expect(gate.showsTools(isWriting: false) && !gate.hidesTabBar(isWritingOnPaper: false))
    }

    @Test("리스트 뷰: 도구는 기다리고 탭 바는 숨기지 않아요 (키보드 뒤에 가려져요)")
    func listKeepsTabBar() {
        var gate = MealToolsGate()
        gate.keyboardShows()
        gate.stoppedWriting(onPaper: false)
        #expect(!gate.showsTools(isWriting: false) && !gate.hidesTabBar(isWritingOnPaper: false))
    }

    @Test("하드웨어 키보드 · 이미 내려간 키보드면 바로, 내려갔다는 알림이 안 와도 결국 보여요")
    func neverStuck() {
        var gate = MealToolsGate()
        gate.startedWriting()
        gate.stoppedWriting(onPaper: true)
        #expect(gate.showsTools(isWriting: false))
        // 끌어 내려서 키보드가 먼저 사라짐.
        gate.keyboardShows()
        gate.keyboardHid()
        gate.stoppedWriting(onPaper: true)
        #expect(gate.showsTools(isWriting: false))
        gate.keyboardShows()
        gate.stoppedWriting(onPaper: true)
        gate.timedOut()
        #expect(gate.showsTools(isWriting: false) && !gate.hidesTabBar(isWritingOnPaper: false))
        #expect(MealToolsGate.timeout <= .seconds(1))
    }

    @Test("곧바로 다시 써도 앞 기다림이 안 남아요")
    func writesAgain() {
        var gate = MealToolsGate()
        gate.keyboardShows()
        gate.stoppedWriting(onPaper: true)
        let first = gate.wait
        gate.startedWriting()
        #expect(gate.wait == nil && !gate.showsTools(isWriting: true))
        gate.stoppedWriting(onPaper: true)
        #expect(gate.wait != nil && gate.wait != first) // 기다리는 시간도 새로 세요
    }

    @Test("쓰다가 연 메뉴가 떠 있는 동안은 키보드가 다 내려가도 숨어 있고, 메뉴가 닫히면 나와요")
    func waitsForMenu() {
        for onPaper in [true, false] {
            var gate = MealToolsGate()
            gate.keyboardShows()
            gate.stoppedWriting(onPaper: onPaper)
            gate.menuOpened()
            gate.keyboardHid()
            #expect(!gate.showsTools(isWriting: false) && gate.hidesTabBar(isWritingOnPaper: false) == onPaper)
            gate.menuClosed()
            #expect(gate.showsTools(isWriting: false) && !gate.hidesTabBar(isWritingOnPaper: false))
        }
        // 화면 키보드가 없었으면 도구가 벌써 나와 있어요.
        var gate = MealToolsGate()
        gate.stoppedWriting(onPaper: true)
        gate.menuOpened()
        #expect(gate.showsTools(isWriting: false))
    }

    @Test("입력 칸 ↔ 이름 줄은 바로 바꾸고, 쓰는 것과 상관없는 줄은 전처럼 서서히")
    func swapsInstantly() {
        let written = UUID(), other = UUID()
        #expect(MealPaperSwap.isInstant(written, isWriting: true, settledID: nil))
        #expect(MealPaperSwap.isInstant(written, isWriting: false, settledID: written))
        #expect(!MealPaperSwap.isInstant(other, isWriting: false, settledID: written))
        #expect(!MealPaperSwap.isInstant(other, isWriting: false, settledID: nil))
    }
}
