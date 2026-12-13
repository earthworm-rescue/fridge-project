import SwiftUI
import Testing
import UIKit
import DesignSystem
@testable import Fridge

/// 두 문장 토스트는 첫 문장 끝에서 줄을 바꿔요 — 문장 중간에서 자동 줄바꿈하지 않게 (사용자 결정 2026-12-13 "문장 끝에서 바꾸기").
/// VoiceOver는 줄 바꿈 없이 두 문장을 이어 읽어요.
@MainActor
@Suite("Toast sentence break")
struct ToastSentenceBreakTests {
    @Test("Toast.sentences: 문장마다 한 줄, 빈 문장은 빼요 · 한 문장이면 그대로")
    func sentencesHelper() {
        #expect(Toast.sentences(["가.", "나."]) == "가.\n나.")
        #expect(Toast.sentences(["가.", ""]) == "가.")
        #expect(Toast.sentences(["가."]) == "가.")
        #expect(Toast.spokenText("가.\n나.") == "가. 나.")
        #expect(Toast.spokenText("3\u{2060}개\u{2060}는\n나.") == "3개는 나.")
    }

    /// 두 문장이 될 수 있는 토스트 — 지금은 식단표 도착 토스트(담았어요 + 같이 알릴 말) 하나예요.
    private var twoSentenceMessages: [(message: String, first: String, second: String)] {
        [(9, 3), (1, 12), (12, 99), (2, 0)].map { count, skipped in
            let extra = skipped > 0 ? MealPlanView.movePartlyFullMessage(skipped: skipped) : MealPlanView.pageFullMessage
            return (MealPlanView.movedMessage(count: count, extra: extra),
                    "요리 \(count)개를 담았어요.",
                    CountText.visible(extra))
        }
    }

    @Test("도착 + 꽉 참 토스트: 화면은 '요리 n개를 담았어요.' / '99개가 다 차서 N개는 못 옮겼어요.' 두 줄, VoiceOver는 띄어 이어 읽기")
    func arrivalWithCapBreaksAtSentenceEnd() {
        for item in twoSentenceMessages {
            let shown = CountText.visible(item.message).components(separatedBy: "\n")
            #expect(shown == [item.first, item.second], "\(shown)")
            #expect(Toast.spokenText(item.message) == "\(item.first) \(item.second)")
        }
        let combined = MealPlanView.movedMessage(count: 9, extra: MealPlanView.movePartlyFullMessage(skipped: 3))
        #expect(CountText.visible(combined) == "요리 9개를 담았어요.\n99개가 다 차서 3개는 못 옮겼어요.")
        #expect(Toast.spokenText(combined) == "요리 9개를 담았어요. 99개가 다 차서 3개는 못 옮겼어요.")
    }

    @Test("한 문장 토스트는 줄 바꿈 문자가 없어요")
    func singleSentenceMessagesUnchanged() {
        let singles = [
            MealPlanView.movedMessage(count: 3),
            MealPlanView.movePartlyFullMessage(skipped: 3),
            MealPlanView.pageFullMessage,
            MealPlanView.deletedMessage,
            MealPlanView.completedMessage(count: 1),
            MealPlanView.completedMessage(count: 4),
            MealPlanView.erasedMessage(count: 5),
            MealPlanView.doneLockedMessage,
            MealPlanView.pencilEmptyHint,
            MealPlanView.pencilShortHint,
            AddIngredientView.addedToastMessage,
            SpaceSheetView.SheetToast.deleteMessage,
            AddedElsewhereNotice.message(addedKeys: ["milk", "egg"], currentSpace: .pantry) ?? "",
            AddedElsewhereNotice.message(addedKeys: ["milk", "egg", "frozen_strawberry"], currentSpace: .pantry) ?? "",
        ]
        for message in singles {
            #expect(!message.isEmpty)
            #expect(!message.contains("\n"), "\(message)")
        }
        #expect(MealPlanView.movedMessage(count: 3) == MealPlanView.movedMessage(count: 3, extra: nil))
    }

    /// 실행취소 토스트(체크 동그라미 + 문구 + 실행취소)의 높이 — 토스트 폭 `width`(화면 폭 − 양옆 20)에 놓았을 때.
    private func toastHeight(_ message: String, width: CGFloat) -> CGFloat {
        let host = UIHostingController(rootView: Toast(message: message, icon: .icon(.checkCircle), actionTitle: "실행취소", action: {}))
        return host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
    }

    @Test("기본 글자 크기 · iPhone 17 폭(토스트 362)에서 두 문장 토스트는 딱 두 줄 — 문장 중간에서 안 갈라져요")
    func fitsTwoLinesOnIPhone17() {
        let twoLines = toastHeight("가.\n나.", width: 362)
        let oneLine = toastHeight("가.", width: 362)
        // Figma: 한 줄 12 + 28 + 12 = 52, 두 줄 12 + 28×2 + 12 = 80 (디자인 QA 2026-12-13)
        #expect(oneLine == 52, "\(oneLine)")
        #expect(twoLines == 80, "\(twoLines)")
        for item in twoSentenceMessages {
            #expect(toastHeight(item.message, width: 362) == twoLines, "\(CountText.visible(item.message))")
        }
    }

    @Test("가장 좁은 폭(375pt 화면 → 토스트 335): 못 옮긴 수가 한 자리면 두 줄 그대로")
    func fitsTwoLinesOnSmallestWidth() {
        let twoLines = toastHeight("가.\n나.", width: 335)
        #expect(twoLines == 80, "\(twoLines)")
        #expect(toastHeight("가.", width: 335) == 52)
        for skipped in 1...9 {
            let message = MealPlanView.movedMessage(count: 99, extra: MealPlanView.movePartlyFullMessage(skipped: skipped))
            #expect(toastHeight(message, width: 335) == twoLines, "\(CountText.visible(message))")
        }
    }
}
