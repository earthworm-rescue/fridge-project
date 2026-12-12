import Testing
@testable import DesignSystem

@Suite("Toast spoken text")
struct ToastSpokenTextDSTests {
    @Test("VoiceOver 글자: 줄 바꿈용 단어 이음표(U+2060)만 빼고 그대로")
    func stripsWordJoiner() {
        #expect(Toast.spokenText("요리 3\u{2060}개\u{2060}를 담았어요.") == "요리 3개를 담았어요.")
        #expect(Toast.spokenText("요리를 삭제했어요.") == "요리를 삭제했어요.")
    }
}
