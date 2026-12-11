// 재료 그림 PDF → PNG (docs/assets-ingredients.md 4장). tools/export_ingredients.py가 iOS 시뮬레이터용으로 빌드해서
// `xcrun simctl spawn`으로 불러요. 혼자 쓰지 않아요.
//
// 사용: render_ingredients <Assets.car가 든 폴더> <작업 파일>
//   작업 파일 한 줄 = "<에셋 이름>\t<출력.png>\t<가로 px>\t<세로 px>\t<배율>"
//
// 왜 이렇게 그리나: 벡터 PDF 시절 앱은 PDF 에셋을 SwiftUI `Image`로 그렸고, 그 결과는 CoreGraphics로 PDF를
// 직접 그린 것과 가장자리 픽셀이 조금 달라요. 그래서 PDF를 그때와 똑같이 에셋 카탈로그(벡터 보존)에 넣고,
// `IngredientIllustration`과 같은 SwiftUI 코드(resizable · scaledToFit · 바닥 맞춤)를 ImageRenderer로 그려요.
// → 앱이 PDF로 그리던 픽셀과 PNG가 똑같아요. 같은 시뮬레이터 런타임이면 같은 PNG가 나와요.
import SwiftUI
import UIKit

let args = CommandLine.arguments
guard args.count == 3, let bundle = Bundle(path: args[1]) else {
    fatalError("사용: render_ingredients <Assets.car 폴더> <작업 파일>")
}
let lines = try! String(contentsOfFile: args[2], encoding: .utf8).split(separator: "\n").map(String.init)

MainActor.assumeIsolated {
    for line in lines {
        let f = line.split(separator: "\t").map(String.init)
        guard f.count == 5, let pw = Int(f[2]), let ph = Int(f[3]), let s = Double(f[4]) else {
            fatalError("줄 형식이 달라요: \(line)")
        }
        let scale = CGFloat(s)
        let view = Image(f[0], bundle: bundle)
            .resizable()
            .scaledToFit()
            .frame(width: CGFloat(pw) / scale, height: CGFloat(ph) / scale, alignment: .bottom)
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        renderer.isOpaque = false
        guard let image = renderer.cgImage, image.width == pw, image.height == ph,
              let data = UIImage(cgImage: image).pngData() else {
            fatalError("못 그렸어요: \(line)")
        }
        try! data.write(to: URL(fileURLWithPath: f[1]))
    }
    print("PNG \(lines.count)장")
}
