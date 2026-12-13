import Foundation
import DesignSystem

/// 토스트 문구 속 "n개"를 한 덩이로 묶어요 (QA 2026-12-13 "3 / 개는"으로 갈라짐).
/// 한글은 음절 사이 어디서나 줄이 바뀌어서, 띄어 쓰지 않은 "3개는"도 숫자와 '개' 사이에서 갈라질 수 있어요.
/// 숫자와 뒤 글자(단위 + 조사) 사이사이에 단어 이음표(U+2060 WORD JOINER — 폭 0, 안 보임)를 넣어 그 사이에선 줄이 안 바뀌게 해요.
/// 줄 바꿈 없는 띄어쓰기(U+00A0)는 띄어쓰기가 없는 곳이라 못 써요. 보이는 글자 · 읽는 말은 그대로예요.
enum CountText {
    static let joiner = "\u{2060}"

    /// 숫자 + 뒤 글자를 줄이 안 바뀌게 이어요. 예: `count(3, "개는")` → "3개는" (사이에 이음표).
    static func count(_ number: Int, _ suffix: String = "개") -> String {
        suffix.reduce(String(number)) { $0 + joiner + String($1) }
    }

    /// 화면에 보이는 글자 (이음표만 뺀 — 문장 사이 줄 바꿈 `Toast.sentenceBreak`는 그대로).
    /// VoiceOver가 읽는 글자는 DS `Toast.spokenText` (이음표를 빼고 줄 바꿈은 띄어쓰기로) — 토스트 라벨 · `Toast.announce`가 써요.
    static func visible(_ text: String) -> String {
        text.replacingOccurrences(of: joiner, with: "")
    }
}
