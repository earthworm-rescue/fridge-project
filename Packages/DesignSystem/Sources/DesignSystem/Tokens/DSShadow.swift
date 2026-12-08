// 자동 생성 파일 — 직접 고치지 마세요. tools/gen_tokens.py로 docs/tokens.json에서 만들어요.

import SwiftUI

/// Figma 효과 스타일 (그림자). 뷰에는 `.dsShadow(DSShadow.float)`처럼 써요 (`ShadowStyle.swift`).
public enum DSShadow {
    /// `Shadow/Float` — x0 y0 blur16, semantic/shadow/ambient
    public static let float = DSShadowStyle(color: DSColor.Shadow.ambient, radius: 8, x: 0, y: 0)
    /// `Shadow/Toast` — x0 y8 blur14, semantic/shadow/ambient
    public static let toast = DSShadowStyle(color: DSColor.Shadow.ambient, radius: 7, x: 0, y: 8)
    /// `Shadow/Bar` — x0 y8 blur40, #0000001f
    public static let bar = DSShadowStyle(color: Color(hex: 0x000000, opacity: 0.12), radius: 20, x: 0, y: 8)
}
