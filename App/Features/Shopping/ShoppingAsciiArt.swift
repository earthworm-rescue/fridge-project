import SwiftUI
import DesignSystem

/// 영수증 아래 아스키 그림 (명세 3-2 · 8, Figma `Weekly Note` `1688:32566` 사과 · `32569` 당근 · `32572` 우유 · `32575` 주먹밥 · `32578` 버섯).
/// 주마다 다음 그림으로 바뀌고 같은 주엔 같은 그림 (`ShoppingRules.asciiArtIndex`, 저장 없음).
/// (임시 — `docs/decisions.md` 미정) Figma 글꼴 B612 Mono 5pt는 앱에 없어서(글꼴 추가는 `project.yml` 손대야 함) 앱 글꼴
/// IBM Plex Mono Regular로 글자 폭(약 3.26)이 Figma와 같게 크기를 맞춰 그려요. 줄 높이 6 · 21줄 = 126 (Figma와 같음).
/// 꾸밈이라 VoiceOver에서 숨겨요. 글자 크기 설정을 따르지 않아요 (그림이라 커지면 깨져요).
struct ShoppingAsciiArt: View {
    let index: Int

    /// Figma 줄 높이 6 (126 ÷ 21줄).
    static let lineHeight: CGFloat = 6
    /// B612 Mono 5pt의 글자 폭 (Figma 당근 27자 = 88).
    static let advance: CGFloat = 88.0 / 27.0
    /// IBM Plex Mono 글자 폭은 크기의 0.6.
    static var fontSize: CGFloat { advance / 0.6 }
    static var height: CGFloat { lineHeight * 21 }

    static var count: Int { arts.count }

    static func lines(_ index: Int) -> [String] {
        let art = arts[((index % arts.count) + arts.count) % arts.count]
        return art.replacingOccurrences(of: "\r", with: "").components(separatedBy: "\n")
    }

    var body: some View {
        let lines = Self.lines(index)
        let width = CGFloat(lines.map(\.count).max() ?? 0) * Self.advance
        Canvas { context, _ in
            for (row, line) in lines.enumerated() {
                let text = Text(line)
                    .font(.custom("IBMPlexMono-Regular", fixedSize: Self.fontSize))
                    .foregroundColor(DSColor.Text.primary)
                context.draw(text, at: CGPoint(x: 0, y: CGFloat(row) * Self.lineHeight + Self.lineHeight / 2),
                             anchor: .leading)
            }
        }
        .frame(width: width, height: Self.height)
        .accessibilityHidden(true)
    }

    // 사과 · 당근 · 우유 · 주먹밥 · 버섯 (Figma 글자 그대로).
    static let arts: [String] = [
        #"""
                        d888P
              d8b d8888P:::P
            d:::888b::::::P
           d:::dP8888b:d8P
          d:::dP 88b  Yb   .d8888b.
         d::::P  88Yb  Yb .P::::::Y8b
         8:::8   88`Yb  YbP::::   :::b
         8:::P   88 `8   8!:::::::::::b
         8:dP    88  Yb d!!!::::::::::8
         8P    ..88   Yb8!!!::::::::::P
          .d8:::::Yb  d888VKb:!:!::!:8
         d::::::  ::dP:::::::::b!!!!8
        8!!::::::::P::::::::::::b!8P
        8:!!::::::d::::::: ::::::b
        8:!:::::::8!:::::::  ::::8
        8:!!!:::::8!:::::::::::::8
        Yb:!!:::::8!!::::::::::::8
         8b:!!!:!!8!!!:!:::::!!:dP
          `8b:!!!:Yb!!!!:::::!d88
              """  Y88!!!!!!!d8P
                      """""""
        """#,
        #"""
                    Yb   d8   dP   
                     Yb  88  dP    
                 Yb.  Yb 88 dP  .dP
                  `Yb. Y8888P .dP' 
                    `Y8b8888d8P'   
                  .d888888888888b. 
                 d8!!:::::::::::!8b
                 8!!:::::::::::::!8
                 Y8!!:::-:::::::!8P
                  8!!::::::::-::!8 
                  Y8!!:::::::::!8P 
                   8!!::-::::::!8  
                   Y8!!::::::-!8P  
                    8!!:::::::!8   
                    Y8!!:-::::8P   
                     8!!:::::!8    
                     Y8!!::::8P    
                      8!!::!8      
                      Y8!!:8P      
                       Y8!8P       
                        Y8P        
        """#,
        #"""
                    .d8888b.         
                    8::::::8         
                 .d8P::::::Y8b.      
               .d8P::::::::::Y8b.    
             .d8P::::::::::::::Y8b.  
            d88888888888888888888888b
            8!!::::::::::::::::::::!8
            8!!::::::::::::::::::::!8
            8!!::.d888888888888b.::!8
            8!!::8              8::!8
            8!!::8     MILK     8::!8
            8!!::8              8::!8
            8!!::Y88888888888888P::!8
            8!!::::::::::::::::::::!8
            8!!:::::::.d8888b.:::::!8
            8!!:::::::8 :::: 8:::::!8
            8!!:::::::Y8888P:::::::!8
            8!!::::::::::::::::::::!8
            8!!::::::::::::::::::::!8
            8!!::::::::::::::::::::!8
            Y8888888888888888888888P 
        """#,
        #"""
                                          
                                          
                       .d8b.              
                     .d8:::8b.            
                    d8:::::::8b           
                   d8:::o:::::8b          
                  d8:::::::::::8b         
                 d8:::::::::::::8b        
                d8:::::::::::::::8b       
               d8:::::::::::::::::8b      
              d8:::::::::::::::::::8b     
             d8:::::::::::::::::::::8b    
            d8:::::::.d88888b.:::::::8b   
           d8:::::::d8!!!!!!!8b:::::::8b  
          d8::::::::8!!!!!!!!!8::::::::8b 
         d8:::::::::8!!!!!!!!!8:::::::::8b
         8::::::::::8!!!!!!!!!8::::::::::8
         Y8b::::::::8!!!!!!!!!8::::::::d8P
          `Y8b::::::8!!!!!!!!!8::::::d8P' 
             `Y8888888888888888888888P'   
                                          
        """#,
        #"""
                                           
                    .d88888888b.           
                .d88P::::::::::Y88b.       
              .d8P:::::o::::::::::Y8b.     
             d8P::::::::::::::o::::::Y8b   
            d8::::o:::::::::::::::::::::8b 
           d8::::::::::::o:::::::::o:::::8b
           8:::o:::::::::::::::::::::::::!8
           8!!::::::::o:::::::o::::::::!!!8
           Y8b!!!!:::::::::::::::::::!!!d8P
             `Y888888888888888888888888P'  
                     8!!!::::!8            
                     8!!!:::::8            
                    d8!!!:::::8b           
                    8!!!!::::::8           
                    8!!!!::::::8           
                    8!!!!::::::8           
                    8!!!!::::::8           
                    Y8!!!!::::d8           
                     Y8b!!!::d8P           
                      `Y88888P'            
        """#,
    ]
}

#Preview("ASCII Art") {
    HStack(alignment: .top, spacing: DSSpacing.s4) {
        ForEach(0..<ShoppingAsciiArt.count, id: \.self) { ShoppingAsciiArt(index: $0) }
    }
    .padding()
}
