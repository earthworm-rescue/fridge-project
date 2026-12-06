import SwiftUI

/// 토큰을 눈으로 확인하는 카탈로그. Xcode 캔버스(#Preview)에서 봐요.
struct TokenCatalog: View {
    private let semantic: [(String, Color)] = [
        ("Text.primary", DSColor.Text.primary),
        ("Text.secondary", DSColor.Text.secondary),
        ("Text.accent", DSColor.Text.accent),
        ("Background.default", DSColor.Background.default),
        ("Background.card", DSColor.Background.card),
        ("Background.tinted", DSColor.Background.tinted),
        ("Background.filled", DSColor.Background.filled),
        ("Border.selected", DSColor.Border.selected),
        ("Border.added", DSColor.Border.added),
    ]

    private let shelfUnits: [(String, CGFloat)] = [
        ("unit1", DSSize.Shelf.unit1),
        ("unit1_5", DSSize.Shelf.unit1_5),
        ("unit2", DSSize.Shelf.unit2),
        ("unit3", DSSize.Shelf.unit3),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s6) {
                Text("Text styles").dsFont(DSFont.headline)
                ForEach(DSFont.all, id: \.self) { style in
                    VStack(alignment: .leading, spacing: DSSpacing.s1) {
                        Text("냉장고 재료 Fridge 123").dsFont(style)
                        Text("\(style.figmaName) · \(style.fontName) \(Int(style.size))/\(Int(style.lineHeight))")
                            .dsFont(DSFont.monoBody)
                            .foregroundStyle(DSColor.Text.secondary)
                    }
                }
                Text("Semantic colors").dsFont(DSFont.headline)
                ForEach(semantic, id: \.0) { name, color in
                    HStack(spacing: DSSpacing.s3) {
                        RoundedRectangle(cornerRadius: DSRadius.s2)
                            .fill(color)
                            .overlay(RoundedRectangle(cornerRadius: DSRadius.s2).stroke(DSColor.Border.default, lineWidth: DSBorderWidth.s1))
                            .frame(width: DSSize.s11, height: DSSize.s11)
                        Text(name).dsFont(DSFont.monoBody)
                    }
                }
                Text("Shelf cells").dsFont(DSFont.headline)
                HStack(alignment: .bottom, spacing: DSSpacing.s2) {
                    ForEach(shelfUnits, id: \.0) { name, size in
                        VStack(spacing: DSSpacing.s1) {
                            Rectangle().fill(DSColor.Background.muted).frame(width: size, height: size)
                            Text(name).dsFont(DSFont.monoBody)
                        }
                    }
                }
            }
            .padding(DSSpacing.s4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(DSColor.Background.default)
    }
}

#Preview("Tokens") {
    TokenCatalog()
}
