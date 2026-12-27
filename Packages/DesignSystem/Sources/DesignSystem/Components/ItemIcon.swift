import SwiftUI

/// 탭·내비 항목 아이콘. 앱 그림(`Icon/illust/*`)은 `.image`, 미리보기·임시용은 `.system`.
public enum ItemIcon {
    /// SF Symbol 이름. 템플릿이라 글자색을 따라가요.
    case system(String)
    /// 컬러 그림 (예: `Image("icon_space_fridge")`). 원래 색을 그대로 써요.
    case image(Image)
    /// 컬러 그림 위에 같은 판의 한 부분(`part`, 템플릿)만 `color`로 덮어 칠해요.
    case recolored(Image, part: Image, color: Color)
}

extension ItemIcon {
    /// Figma 아이콘 자리 `DSSize.s5`(20×20). 그림은 원래 색, SF Symbol은 `symbolSize` 글꼴로 그려요.
    @ViewBuilder
    func view(symbolSize: CGFloat, symbolWeight: Font.Weight = .regular) -> some View {
        switch self {
        case .system(let name):
            Image(systemName: name)
                .font(.system(size: symbolSize, weight: symbolWeight))
                .frame(width: DSSize.s5, height: DSSize.s5)
        case .image(let image):
            image
                .renderingMode(.original)
                .resizable()
                .scaledToFit()
                .frame(width: DSSize.s5, height: DSSize.s5)
                .accessibilityHidden(true)
        case .recolored(let image, let part, let color):
            ZStack {
                image.renderingMode(.original).resizable().scaledToFit()
                part.renderingMode(.template).resizable().scaledToFit().foregroundStyle(color)
            }
            .frame(width: DSSize.s5, height: DSSize.s5)
            .accessibilityHidden(true)
        }
    }
}
