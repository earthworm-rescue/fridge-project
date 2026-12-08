// 자동 생성 파일 — 직접 고치지 마세요. tools/gen_tokens.py로 docs/tokens.json에서 만들어요.

import SwiftUI

/// Figma 로컬 텍스트 스타일. 글자에는 `.dsFont(DSFont.body)`처럼 써요 (`TextStyle.swift`).
public enum DSFont {
    /// `Round/Title` — mr_round Medium 24/32, 자간 0%
    public static let title = DSTextStyle(figmaName: "Round/Title", fontName: "mr_round-Medium", size: 24, lineHeight: 32, tracking: 0, relativeTo: .title2)
    /// `Round/Headline` — mr_round Medium 20/32, 자간 0%
    public static let headline = DSTextStyle(figmaName: "Round/Headline", fontName: "mr_round-Medium", size: 20, lineHeight: 32, tracking: 0, relativeTo: .title3)
    /// `Round/Body Large` — mr_round Medium 18/28, 자간 0%
    public static let bodyLarge = DSTextStyle(figmaName: "Round/Body Large", fontName: "mr_round-Medium", size: 18, lineHeight: 28, tracking: 0, relativeTo: .body)
    /// `Round/Body` — mr_round Medium 16/20, 자간 0%
    public static let body = DSTextStyle(figmaName: "Round/Body", fontName: "mr_round-Medium", size: 16, lineHeight: 20, tracking: 0, relativeTo: .callout)
    /// `Round/Label` — mr_round Medium 14/20, 자간 0%
    public static let label = DSTextStyle(figmaName: "Round/Label", fontName: "mr_round-Medium", size: 14, lineHeight: 20, tracking: 0, relativeTo: .subheadline)
    /// `Round/Caption` — mr_round Medium 12/16, 자간 0%
    public static let caption = DSTextStyle(figmaName: "Round/Caption", fontName: "mr_round-Medium", size: 12, lineHeight: 16, tracking: 0, relativeTo: .caption)
    /// `Mono/Label` — IBM Plex Mono Medium 14/24, 자간 0%
    public static let monoLabel = DSTextStyle(figmaName: "Mono/Label", fontName: "IBMPlexMono-Medium", size: 14, lineHeight: 24, tracking: 0, relativeTo: .subheadline)
    /// `Mono/Body` — IBM Plex Mono Regular 12/20, 자간 0%
    public static let monoBody = DSTextStyle(figmaName: "Mono/Body", fontName: "IBMPlexMono-Regular", size: 12, lineHeight: 20, tracking: 0, relativeTo: .caption)
    /// `Mono/Caption` — IBM Plex Mono Medium 10/16, 자간 0%
    public static let monoCaption = DSTextStyle(figmaName: "Mono/Caption", fontName: "IBMPlexMono-Medium", size: 10, lineHeight: 16, tracking: 0, relativeTo: .caption2)

    public static let all: [DSTextStyle] = [title, headline, bodyLarge, body, label, caption, monoLabel, monoBody, monoCaption]
}
