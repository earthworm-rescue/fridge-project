import Testing
@testable import Fridge

@Suite("Fairy typing script")
struct FairyTypingTests {
    @Test("글자마다 한 단계 + 끝에 입 다묾")
    func oneStepPerCharacterPlusClose() {
        let steps = FairyTyping.script(for: "눌러 봐", startDelay: 0.44, interval: 0.06)
        #expect(steps.count == 5)
        #expect(steps.map(\.revealed) == [1, 2, 3, 4, 4])
        #expect(steps.first?.delay == 0.44)
        #expect(steps.dropFirst().allSatisfy { $0.delay == 0.06 })
        #expect(steps.last?.mouth == .closed)
    }

    @Test("입은 벌림 ↔ 동그라미를 번갈아 하고 띄어쓰기에서 다물어요")
    func mouthAlternatesAndClosesOnSpace() {
        let mouths = FairyTyping.script(for: "눌러 봐요").map(\.mouth)
        #expect(mouths == [.open, .round, .closed, .open, .round, .closed])
    }

    @Test("빈 문장은 단계가 없어요")
    func emptyText() {
        #expect(FairyTyping.script(for: "").isEmpty)
    }

    @Test("글자 속도는 명세 범위(0.05~0.07초) 안이에요")
    func intervalInSpecRange() {
        #expect((0.05...0.07).contains(FairyTyping.characterInterval))
    }
}

@MainActor
@Suite("Fairy speech")
struct FairySpeechTests {
    @Test("기다림 없이 끝까지 말하면 글자가 다 나오고 입을 다물고 끝 알림을 한 번 불러요")
    func typesToEnd() async {
        let speech = FairySpeech(sleep: { _ in await Task.yield() })
        var finished = 0
        speech.onFinished = { finished += 1 }
        speech.say("안녕 요정", animated: true)
        #expect(speech.revealed == 0)
        #expect(speech.hopCount == 1)
        #expect(speech.isTyping)
        while speech.isTyping { await Task.yield() }
        #expect(speech.revealed == 5)
        #expect(speech.mouth == .closed)
        #expect(finished == 1)
    }

    @Test("카드를 누르면 남은 글자가 한 번에 나와요")
    func skipRevealsAll() async {
        let speech = FairySpeech(sleep: { _ in try await Task.sleep(for: .seconds(60)) })
        var finished = 0
        speech.onFinished = { finished += 1 }
        speech.say("움직이는 곳을 눌러보세요!", animated: true)
        speech.skip()
        #expect(!speech.isTyping)
        #expect(speech.revealed == "움직이는 곳을 눌러보세요!".count)
        #expect(speech.mouth == .closed)
        #expect(finished == 1)
        // 다 나온 뒤에 또 누르면 아무 일도 없어요.
        speech.skip()
        #expect(finished == 1)
    }

    @Test("동작 줄이기면 폴짝 없이 한 번에 나와요")
    func reduceMotionShowsAtOnce() {
        let speech = FairySpeech()
        var finished = 0
        speech.onFinished = { finished += 1 }
        speech.say("쉿, 불 껐어요", animated: false)
        #expect(speech.revealed == "쉿, 불 껐어요".count)
        #expect(speech.hopCount == 0)
        #expect(!speech.isTyping)
        #expect(finished == 1)
    }

    @Test("말하는 중에 새 멘트가 오면 앞 멘트는 멈추고 새로 폴짝해요")
    func newMessageInterrupts() async {
        let speech = FairySpeech(sleep: { _ in try await Task.sleep(for: .seconds(60)) })
        speech.say("하나", animated: true)
        speech.say("둘", animated: true)
        #expect(speech.message == "둘")
        #expect(speech.revealed == 0)
        #expect(speech.hopCount == 2)
    }

    @Test("카드 글자: 아직 안 나온 글자도 자리를 차지해요 (높이 고정)")
    func typedTextKeepsFullLength() {
        let text = FairyGuideCard.typedText("안녕하세요", revealed: 2)
        #expect(String(text.characters) == "안녕하세요")
    }
}
