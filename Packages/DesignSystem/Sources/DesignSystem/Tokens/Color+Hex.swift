import SwiftUI

extension Color {
    /// `0xRRGGBB` 정수로 sRGB 색을 만들어요. 토큰 파일에서만 써요.
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
