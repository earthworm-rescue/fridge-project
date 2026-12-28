import SwiftUI

/// `Sheet Header` `814:1230` — 바텀시트 머리.
/// 위에 `SheetHandle`(Grabber 34), 아래 Title Row (높이 48, 좌우 20 `Spacing/5`, 위아래 8 `Spacing/2`, 간격 8 `Spacing/2`).
/// Title Row: [뒤로 `Button/Icon` Subtle] · 제목 `Round/Title` · [Extra Action] · [Actions].
/// - Figma `Show back` → `onBack`을 주면 보여요.
/// - Figma `Show extra action` + `Actions`(교체) → `actions` `@ViewBuilder` 하나로 받아요
///   (휴지통 `IconButton`, `IconPair` 등을 순서대로 넣어요).
/// - Figma `Show title row` → `showsTitleRow`.
/// - `titleSuffix`: 제목 뒤에 늘 다 보이는 글자. 자리가 모자라면 앞의 `title`만 "…"로 줄어요 (장보기 정리 시트의 칸 고르기 "곤드레나물 칸 고르기 · 1/2").
public struct SheetHeader<Actions: View>: View {
    let title: String
    let titleSuffix: String?
    let showsTitleRow: Bool
    let backLabel: String
    let onBack: (() -> Void)?
    let actions: Actions

    public init(_ title: String, titleSuffix: String? = nil, showsTitleRow: Bool = true, backLabel: String = "뒤로",
                onBack: (() -> Void)? = nil, @ViewBuilder actions: () -> Actions) {
        self.title = title
        self.titleSuffix = titleSuffix
        self.showsTitleRow = showsTitleRow
        self.backLabel = backLabel
        self.onBack = onBack
        self.actions = actions()
    }

    public var body: some View {
        VStack(spacing: 0) {
            SheetHandle()
            if showsTitleRow {
                HStack(spacing: DSSpacing.s2) {
                    if let onBack {
                        IconButton(.back, label: backLabel, action: onBack)
                            .padding(.horizontal, -Self.touchOutset) // 그리는 28pt 기준으로 줄 맞추기
                    }
                    titleText
                        .dsFont(DSFont.title)
                        .foregroundStyle(DSColor.Text.primary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                    actions
                }
                .padding(.horizontal, DSSpacing.s5)
                .frame(minHeight: DSSize.s12)
            }
        }
        .background(DSColor.Background.default)
    }

    @ViewBuilder
    private var titleText: some View {
        if let titleSuffix {
            HStack(spacing: 0) {
                Text(title)
                Text(titleSuffix).fixedSize().layoutPriority(1)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title + titleSuffix)
        } else {
            Text(title)
        }
    }

    /// `IconButton`은 터치 영역이 44pt라 그리는 원(28pt)보다 양옆 8pt씩 넓어요.
    /// 뒤로 버튼을 Figma 위치(왼쪽 여백 20, 제목과 간격 8)에 두려고 그만큼 당겨요.
    public static var touchOutset: CGFloat { (DSSize.s11 - IconButton.diameter) / 2 }
}

extension SheetHeader where Actions == EmptyView {
    /// 오른쪽 버튼이 없는 머리.
    public init(_ title: String, showsTitleRow: Bool = true, backLabel: String = "뒤로", onBack: (() -> Void)? = nil) {
        self.init(title, showsTitleRow: showsTitleRow, backLabel: backLabel, onBack: onBack) { EmptyView() }
    }
}

#Preview("Sheet Header") {
    VStack(spacing: DSSpacing.s6) {
        // 공간 시트 (`SpaceSheetView`) — 제목 + Icon Pair
        SheetHeader("내 재료 보기") {
            IconPair {
                Button {} label: { IconPairLabel(.plus) }
                    .buttonStyle(PressDimStyle()).accessibilityLabel("재료 추가")
            } trailing: {
                Button {} label: { IconPairLabel(.close) }
                    .buttonStyle(PressDimStyle()).accessibilityLabel("닫기")
            }
        }
        // 재료 추가 (`AddIngredientView`) — 뒤로 + 제목
        SheetHeader("재료 추가", onBack: {})
        // 재료 정보 바 (`InfoBar`) — 제목 + Extra Action(휴지통) + Icon Pair
        SheetHeader("우유") {
            IconButton(.trash, label: "삭제") {}
            IconPair {
                Button {} label: { IconPairLabel(.move) }
                    .buttonStyle(PressDimStyle()).accessibilityLabel("칸 옮기기")
            } trailing: {
                Button {} label: { IconPairLabel(.close) }
                    .buttonStyle(PressDimStyle()).accessibilityLabel("닫기")
            }
        }
        // 손잡이만 (`Show title row` 끔)
        SheetHeader("", showsTitleRow: false)
    }
    .padding(.vertical)
    .background(DSColor.Background.subtle)
}
