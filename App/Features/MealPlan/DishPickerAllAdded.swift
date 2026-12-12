import CoreGraphics
import Foundation

/// 요리 추천 '다 담음' 상태 (Figma `식단표/재료추가/다 담음` `1628:37120`, 사용자 · PM 결정 2026-12-12, 디자이너 명세).
/// 추천 목록을 모두 담아 마지막 카드까지 공책 뒤로 떨어지면(숫자가 다 찬 뒤) 추천 화면 자리를 바꿔 보여 줘요:
/// 안내 글이 "추천 요리를 모두 담았어요!"로 바뀌고(0.25초 겹치며), 연두 버튼 · 카드 · 당기기 화살표가 빠지고,
/// 종이비행기가 비행 자국을 따라 한 번 날아와 둥실 떠 있어요. 아래 그림은 비행기가 자리 잡을 때 한 번, 그 뒤 4.5초마다 반 세기로 들썩여요.
/// 화면과 떨어진 순수 계산이라 테스트로 확인해요. 움직임 값은 모두 임시예요 (`docs/decisions.md` 미정 — 휴대폰에서 정해요).
///
/// 다시 들어올 때 (결정 ⑦ · ⑨)
/// - 같은 화면 안에서 선택한 메뉴 보기에 갔다 오거나 백그라운드에서 돌아오면 다시 날아오지 않아요 (둥실 · 가끔 들썩만 다시).
/// - 선택한 메뉴 보기에서 요리를 빼면 '다 담음'이 끝나요(비행기 0.2초 사라짐). 다시 다 담으면 또 날아와요.
/// - 다른 탭에 갔다 오면 공책부터 새로 열리고(카드 고르기 화면이 없어져요), 추천을 새로 열어 다 담음이면 새 화면이라 날아와요.
struct DishPickerAllAdded: Equatable {
    enum Event: Equatable {
        /// '다 담음'으로 바뀌었어요 — 비행기가 날아오고 VoiceOver 알림을 한 번 읽어요.
        case enter
        /// 요리를 빼서 '다 담음'이 끝났어요 — 비행기를 0.2초에 감추고 보통 추천 화면으로.
        case leave
        case none
    }

    /// 지금 '다 담음'을 보여 주고 있어요.
    private(set) var isShowing = false
    /// '다 담음'에 들어간 횟수 — 늦게 오는 예약(날아오기 · 들썩임)이 지난 번 것인지 가려요.
    private(set) var entries = 0
    /// 이번 '다 담음'에서 첫 들썩임(보통 세기)을 했어요.
    private(set) var firstKickDone = false

    /// '다 담음'이에요: 남은 카드가 없고, 떨어지는 카드도 다 내려앉았어요 (결정 ① 숫자가 다 찬 뒤).
    static func isAllAdded(remaining: Int, flying: Int) -> Bool { remaining == 0 && flying == 0 }

    /// 지금 상태를 알려 주면 바뀐 것만 돌려줘요. 같은 상태면 `.none` (화면을 다시 그리거나 선택한 메뉴 보기에서 돌아와도 다시 날아오지 않아요).
    mutating func update(allAdded: Bool) -> Event {
        guard allAdded != isShowing else { return .none }
        isShowing = allAdded
        if allAdded {
            entries &+= 1
            firstKickDone = false
            return .enter
        }
        return .leave
    }

    /// 다음 아래 그림 들썩임 — 기다릴 시간 · 세기. 첫 번째는 비행기가 자리 잡는 때(보통 세기), 그 뒤는 4.5초마다 반 세기.
    /// 백그라운드 · 선택한 메뉴 보기에서 돌아와 다시 시작해도 첫 들썩임은 한 번만이에요.
    func nextKick() -> (delay: TimeInterval, strength: Double) {
        firstKickDone ? (Self.repeatInterval, Self.repeatStrength) : (Self.flyInDelay + Self.firstKickDelay, 1)
    }

    mutating func didKick() { firstKickDone = true }

    // MARK: 글 · 알림

    /// Figma `1628:37245` — 띄어쓰기는 사용자 결정 "확인해 볼까요?" (Figma는 "확인해볼까요?", 사용자가 맞춰요).
    static let guideText = "추천 요리를 모두 담았어요!\n담은 요리를 확인해 볼까요?"
    static let announcement = "추천 요리를 모두 담았어요"
    /// 안내 글이 겹치며 바뀌는 시간 (결정 ①).
    static let guideCrossfade: Double = 0.25
    /// 요리를 빼서 끝날 때 비행기 · 자국이 사라지는 시간 (결정 ⑦).
    static let leaveFade: Double = 0.2

    // MARK: 자리 (Figma, 위 바 아래 끝 y 118 기준)

    /// 종이비행기 `1638:40078` 233.299×177.546, 위 끝 = 위 바 아래 193.35, 가로 가운데(+0.65는 무시).
    static let planeSize = CGSize(width: 233.299, height: 177.546)
    static let planeTop: CGFloat = 193.35
    /// 비행 자국 `1639:40410` — 31.06° 돌린 감싸개 78.163×104.391를 그대로 받은 PDF. 중심 = 위 바 아래 409.20, 화면 가운데 −68.6 (Figma 화면에서 보이는 자국 x 96–167; 노드 x 147.31은 돌리기 전 모서리라 쓰지 않아요 — QA 2026-12-12 버그 A).
    static let trailSize = CGSize(width: 78.163, height: 104.391)
    static let trailCenterY: CGFloat = 409.20
    static let trailCenterXFromMiddle: CGFloat = -68.6

    // MARK: (임시) 움직임 — 디자이너 명세 5장

    /// '다 담음'으로 바뀐 뒤 비행기가 출발하기까지.
    static let flyInDelay: Double = 0.15
    /// 출발 자리: 끝 자리에서 왼쪽 아래(자국 방향) · 코가 조금 더 위 · 조금 작게 · 투명.
    static let flyInStartOffset = CGSize(width: -72, height: 56)
    static let flyInStartDegrees: Double = -8
    static let flyInStartScale: CGFloat = 0.88
    /// 날아오기 스프링 (약 1초 안에 자리 잡고 끝에 아주 살짝 넘었다 돌아와요).
    static let flyInResponse: Double = 0.9
    static let flyInDamping: Double = 0.82
    /// 비행기 투명도 0 → 1 (easeOut).
    static let flyInFade: Double = 0.25
    /// 비행 자국: 비행기 출발 뒤 이만큼 있다가 이 시간에 나타나 고정 (결정 ⑥).
    static let trailDelay: Double = 0.2
    static let trailFade: Double = 0.35
    /// 비행기 출발 뒤 둥실을 시작하는 때 (자리 잡음).
    static let settleTime: Double = 1.0
    /// 비행기 출발 뒤 아래 그림 첫 들썩임 (보통 세기, 결정 ⑤).
    static let firstKickDelay: Double = 0.7
    /// 그 뒤 가끔 들썩임: 간격 · 세기.
    static let repeatInterval: Double = 4.5
    static let repeatStrength: Double = 0.5
    /// 둥실: 위아래 ±5pt · 한 주기 3.2초 · 기울기 ±1.5°. 기울기는 위아래와 1/4 주기 어긋나 **올라가는 동안 코가 들리고**(반시계),
    /// 내려가는 동안 숙여요 (명세 "올라갈 때 코가 살짝 들림"을 따름 — 위치보다는 1/4 주기 앞, 움직이는 방향과 같은 박자).
    static let floatAmplitude: Double = 5
    static let floatPeriod: Double = 3.2
    static let floatTilt: Double = 1.5

    /// 둥실 모양 — 자리 잡은 뒤 지난 시간으로 계산해요. 0초에 정확히 제자리(0, 0°)에서 위로 출발해 끊기지 않아요.
    /// 기울기는 1/4 주기 어긋나 0초에 −1.5°(코 듦)가 되므로, 첫 1/4 주기 동안 크기를 0 → 1로 부드럽게 키워요.
    static func floatPose(elapsed: TimeInterval) -> DecorPose {
        guard elapsed > 0 else { return DecorPose() }
        let phase = 2 * Double.pi * elapsed / floatPeriod
        let quarter = floatPeriod / 4
        let ramp = min(1, elapsed / quarter)
        let ease = ramp * ramp * (3 - 2 * ramp)
        return DecorPose(y: CGFloat(-floatAmplitude * sin(phase)),
                         degrees: floatTilt * sin(phase - Double.pi / 2) * ease)
    }
}
