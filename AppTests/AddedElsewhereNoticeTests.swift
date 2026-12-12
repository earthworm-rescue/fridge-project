import Testing
@testable import Fridge

@Suite("재료 추가 · 다른 공간에 넣었어요 토스트")
struct AddedElsewhereNoticeTests {
    let catalog = IngredientCatalog.bundled

    @Test("은/는: 받침 있으면 은, 없으면 는, 한글 아니면 은(는)")
    func topicParticle() {
        #expect(AddedElsewhereNotice.topicParticle(after: "우유") == "는")
        #expect(AddedElsewhereNotice.topicParticle(after: "계란") == "은")
        #expect(AddedElsewhereNotice.topicParticle(after: "소고기") == "는")
        #expect(AddedElsewhereNotice.topicParticle(after: "딸기우유") == "는")
        #expect(AddedElsewhereNotice.topicParticle(after: "생크림") == "은")
        #expect(AddedElsewhereNotice.topicParticle(after: "바나나 우유") == "는")
        #expect(AddedElsewhereNotice.topicParticle(after: "HAM") == "은(는)")
        #expect(AddedElsewhereNotice.topicParticle(after: "") == "은(는)")
    }

    @Test("모두 지금 공간이면 토스트 없음")
    func noneElsewhere() {
        #expect(AddedElsewhereNotice.message(addedKeys: ["milk", "egg"], currentSpace: .fridge, catalog: catalog) == nil)
        #expect(AddedElsewhereNotice.message(addedKeys: [], currentSpace: .pantry, catalog: catalog) == nil)
    }

    @Test("한 개: \"우유는 냉장에 넣었어요\" / 받침 있으면 \"은\"")
    func single() {
        #expect(AddedElsewhereNotice.message(addedKeys: ["milk"], currentSpace: .pantry, catalog: catalog)
                == "우유는 냉장에 넣었어요")
        #expect(AddedElsewhereNotice.message(addedKeys: ["egg"], currentSpace: .pantry, catalog: catalog)
                == "계란은 냉장에 넣었어요")
        // 지금 공간에 들어간 것은 세지 않아요.
        #expect(AddedElsewhereNotice.message(addedKeys: ["frozen_strawberry", "milk"], currentSpace: .freezer,
                                             catalog: catalog) == "우유는 냉장에 넣었어요")
    }

    @Test("여러 개, 한 공간: \"2개는 냉장에 넣었어요\"")
    func severalOneSpace() {
        #expect(AddedElsewhereNotice.message(addedKeys: ["milk", "egg"], currentSpace: .pantry, catalog: catalog)
                .map(CountText.visible) == "2개는 냉장에 넣었어요")
    }

    @Test("두 공간 이상: \"3개는 다른 공간에 넣었어요\"")
    func severalSpaces() {
        #expect(AddedElsewhereNotice.message(addedKeys: ["milk", "egg", "frozen_strawberry"], currentSpace: .pantry,
                                             catalog: catalog).map(CountText.visible) == "3개는 다른 공간에 넣었어요")
    }

    @Test("공간 이름은 표시 이름(바꾼 이름)을 써요")
    func usesDisplayName() {
        let message = AddedElsewhereNotice.message(addedKeys: ["milk"], currentSpace: .pantry, catalog: catalog,
                                                   spaceName: { $0 == .fridge ? "큰 냉장고" : $0.defaultName })
        #expect(message == "우유는 큰 냉장고에 넣었어요")
    }

    @Test("공간 시트 토스트 자리: 토스트만 있으면 아래에서 40 (Figma 삭제 토스트), 정보 바가 있으면 20")
    func sheetToastBottomInset() {
        #expect(SpaceSheetView.bottomInset(hasToast: true, hasInfoBar: false) == 40)
        #expect(SpaceSheetView.bottomInset(hasToast: false, hasInfoBar: true) == 20)
        #expect(SpaceSheetView.bottomInset(hasToast: true, hasInfoBar: true) == 20)
    }
}
