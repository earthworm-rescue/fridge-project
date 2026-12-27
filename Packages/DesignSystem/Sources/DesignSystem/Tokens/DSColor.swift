// 자동 생성 파일 — 직접 고치지 마세요. tools/gen_tokens.py로 docs/tokens.json에서 만들어요.

import SwiftUI

/// Figma `Colors` 컬렉션. 화면에서는 `DSColor.Text`, `DSColor.Background` 같은 의미 색만 써요.
public enum DSColor {
    /// 기본 팔레트. 의미 색이 없을 때만 직접 써요.
    public enum Primitive {
        public static let white = Color(hex: 0xFFFFFF)  // primitive/white
        public static let black = Color(hex: 0x000000)  // primitive/black
        public static let gray100 = Color(hex: 0xF5F5F5)  // primitive/gray/100
        public static let gray200 = Color(hex: 0xEAEAEA)  // primitive/gray/200
        public static let gray300 = Color(hex: 0xCECECE)  // primitive/gray/300
        public static let gray400 = Color(hex: 0xB4B4B4)  // primitive/gray/400
        public static let gray500 = Color(hex: 0x989898)  // primitive/gray/500
        public static let gray600 = Color(hex: 0x7D7D7D)  // primitive/gray/600
        public static let gray700 = Color(hex: 0x636363)  // primitive/gray/700
        public static let gray800 = Color(hex: 0x484848)  // primitive/gray/800
        public static let gray900 = Color(hex: 0x2E2E2E)  // primitive/gray/900
        public static let amber100 = Color(hex: 0xFAF4EC)  // primitive/amber/100
        public static let amber200 = Color(hex: 0xEFDFC8)  // primitive/amber/200
        public static let amber300 = Color(hex: 0xE1C299)  // primitive/amber/300
        public static let amber400 = Color(hex: 0xD3A563)  // primitive/amber/400
        public static let amber500 = Color(hex: 0xCA8A10)  // primitive/amber/500
        public static let amber600 = Color(hex: 0xA67110)  // primitive/amber/600
        public static let amber700 = Color(hex: 0x845A0F)  // primitive/amber/700
        public static let amber800 = Color(hex: 0x5F4110)  // primitive/amber/800
        public static let amber900 = Color(hex: 0x3C2A0E)  // primitive/amber/900
        public static let yellow100 = Color(hex: 0xFFFCEF)  // primitive/yellow/100
        public static let yellow200 = Color(hex: 0xFFF8D6)  // primitive/yellow/200
        public static let yellow300 = Color(hex: 0xFFF1B4)  // primitive/yellow/300
        public static let yellow400 = Color(hex: 0xFFE885)  // primitive/yellow/400
        public static let yellow500 = Color(hex: 0xFFDD34)  // primitive/yellow/500
        public static let yellow600 = Color(hex: 0xDBBD1E)  // primitive/yellow/600
        public static let yellow700 = Color(hex: 0xB09713)  // primitive/yellow/700
        public static let yellow800 = Color(hex: 0x816E08)  // primitive/yellow/800
        public static let yellow900 = Color(hex: 0x544703)  // primitive/yellow/900
        public static let lime100 = Color(hex: 0xF8FEEB)  // primitive/lime/100
        public static let lime200 = Color(hex: 0xF0FDD0)  // primitive/lime/200
        public static let lime300 = Color(hex: 0xE4FCA5)  // primitive/lime/300
        public static let lime400 = Color(hex: 0xD8F96E)  // primitive/lime/400
        public static let lime500 = Color(hex: 0xCBF302)  // primitive/lime/500
        public static let lime600 = Color(hex: 0xBBE01A)  // primitive/lime/600
        public static let lime700 = Color(hex: 0x90AD17)  // primitive/lime/700
        public static let lime800 = Color(hex: 0x677C12)  // primitive/lime/800
        public static let lime900 = Color(hex: 0x414F08)  // primitive/lime/900
        public static let orange100 = Color(hex: 0xFFF2EE)  // primitive/orange/100
        public static let orange200 = Color(hex: 0xFFDCD1)  // primitive/orange/200
        public static let orange300 = Color(hex: 0xFFBBA7)  // primitive/orange/300
        public static let orange400 = Color(hex: 0xFF9272)  // primitive/orange/400
        public static let orange500 = Color(hex: 0xFF4E00)  // primitive/orange/500
        public static let orange600 = Color(hex: 0xD84100)  // primitive/orange/600
        public static let orange700 = Color(hex: 0xAD3200)  // primitive/orange/700
        public static let orange800 = Color(hex: 0x802200)  // primitive/orange/800
        public static let orange900 = Color(hex: 0x551400)  // primitive/orange/900
        public static let rose100 = Color(hex: 0xFFF0F9)  // primitive/rose/100
        public static let rose200 = Color(hex: 0xFFD7EF)  // primitive/rose/200
        public static let rose300 = Color(hex: 0xFFB2E3)  // primitive/rose/300
        public static let rose400 = Color(hex: 0xFF70D3)  // primitive/rose/400
        public static let rose500 = Color(hex: 0xEE4EC1)  // primitive/rose/500
        public static let rose600 = Color(hex: 0xCE2BA4)  // primitive/rose/600
        public static let rose700 = Color(hex: 0xA52083)  // primitive/rose/700
        public static let rose800 = Color(hex: 0x78195F)  // primitive/rose/800
        public static let rose900 = Color(hex: 0x4D123D)  // primitive/rose/900
        public static let cyan100 = Color(hex: 0xE1FBFF)  // primitive/cyan/100
        public static let cyan200 = Color(hex: 0xBCF5FF)  // primitive/cyan/200
        public static let cyan300 = Color(hex: 0x7BECFF)  // primitive/cyan/300
        public static let cyan400 = Color(hex: 0x3FE3FC)  // primitive/cyan/400
        public static let cyan500 = Color(hex: 0x03D5EE)  // primitive/cyan/500
        public static let cyan600 = Color(hex: 0x02B2C7)  // primitive/cyan/600
        public static let cyan700 = Color(hex: 0x018D9E)  // primitive/cyan/700
        public static let cyan800 = Color(hex: 0x016470)  // primitive/cyan/800
        public static let cyan900 = Color(hex: 0x004048)  // primitive/cyan/900
        public static let blue100 = Color(hex: 0xEFF6FF)  // primitive/blue/100
        public static let blue200 = Color(hex: 0xD4E6FF)  // primitive/blue/200
        public static let blue300 = Color(hex: 0xADD1FF)  // primitive/blue/300
        public static let blue400 = Color(hex: 0x7FB7FF)  // primitive/blue/400
        public static let blue500 = Color(hex: 0x4599FF)  // primitive/blue/500
        public static let blue600 = Color(hex: 0x0079EB)  // primitive/blue/600
        public static let blue700 = Color(hex: 0x0161BE)  // primitive/blue/700
        public static let blue800 = Color(hex: 0x084689)  // primitive/blue/800
        public static let blue900 = Color(hex: 0x082D58)  // primitive/blue/900
        public static let green100 = Color(hex: 0xF1FCF2)  // primitive/green/100
        public static let green200 = Color(hex: 0xDBF7DE)  // primitive/green/200
        public static let green300 = Color(hex: 0xBEF1C3)  // primitive/green/300
        public static let green400 = Color(hex: 0x8BE798)  // primitive/green/400
        public static let green500 = Color(hex: 0x29DA5E)  // primitive/green/500
        public static let green600 = Color(hex: 0x1DB64C)  // primitive/green/600
        public static let green700 = Color(hex: 0x108C38)  // primitive/green/700
        public static let green800 = Color(hex: 0x0A6125)  // primitive/green/800
        public static let green900 = Color(hex: 0x023912)  // primitive/green/900
        public static let red100 = Color(hex: 0xFFEDEA)  // primitive/red/100
        public static let red200 = Color(hex: 0xFFBAAD)  // primitive/red/200
        public static let red300 = Color(hex: 0xFF8671)  // primitive/red/300
        public static let red400 = Color(hex: 0xFF563E)  // primitive/red/400
        public static let red500 = Color(hex: 0xFF2200)  // primitive/red/500
        public static let red600 = Color(hex: 0xDC1C00)  // primitive/red/600
        public static let red700 = Color(hex: 0xAF1400)  // primitive/red/700
        public static let red800 = Color(hex: 0x7E1003)  // primitive/red/800
        public static let red900 = Color(hex: 0x4F0B04)  // primitive/red/900
        public static let brown100 = Color(hex: 0xFDF2F0)  // primitive/brown/100
        public static let brown200 = Color(hex: 0xF1DCD6)  // primitive/brown/200
        public static let brown300 = Color(hex: 0xDCB7AD)  // primitive/brown/300
        public static let brown400 = Color(hex: 0xBF897B)  // primitive/brown/400
        public static let brown500 = Color(hex: 0xA8513B)  // primitive/brown/500
        public static let brown600 = Color(hex: 0x87402E)  // primitive/brown/600
        public static let brown700 = Color(hex: 0x673022)  // primitive/brown/700
        public static let brown800 = Color(hex: 0x472218)  // primitive/brown/800
        public static let brown900 = Color(hex: 0x2A130D)  // primitive/brown/900
        public static let black6 = Color(hex: 0x000000, opacity: 0.06)  // primitive/black-6
        public static let black8 = Color(hex: 0x000000, opacity: 0.08)  // primitive/black-8
        public static let black12 = Color(hex: 0x000000, opacity: 0.12)  // primitive/black-12
        public static let black20 = Color(hex: 0x000000, opacity: 0.2)  // primitive/black-20
        public static let black50 = Color(hex: 0x000000, opacity: 0.5)  // primitive/black-50
    }

    public enum Text {
        public static let primary = Primitive.black  // semantic/text
        public static let secondary = Primitive.gray600  // semantic/text
        public static let tertiary = Primitive.gray500  // semantic/text
        public static let placeholder = Primitive.gray400  // semantic/text
        public static let disabled = Primitive.gray200  // semantic/text
        public static let inverse = Primitive.white  // semantic/text
        public static let inverseSubtle = Primitive.gray100  // semantic/text
        public static let category = Primitive.brown500  // semantic/text
        public static let accent = Primitive.orange500  // semantic/text
        public static let danger = Primitive.red500  // semantic/text
        public static let success = Primitive.green600  // semantic/text
        public static let warning = Primitive.yellow600  // semantic/text
        public static let info = Primitive.cyan300  // semantic/text
        public static let onInfo = Primitive.cyan800  // semantic/text
        public static let onDisabled = Primitive.gray500  // semantic/text
        public static let onTinted = Primitive.red500  // semantic/text
        public static let onChip = Primitive.green500  // semantic/text
    }

    public enum Background {
        public static let `default` = Primitive.white  // semantic/bg
        public static let subtle = Primitive.gray100  // semantic/bg
        public static let muted = Primitive.gray200  // semantic/bg
        public static let inverse = Primitive.gray900  // semantic/bg
        public static let inverseStrong = Primitive.black  // semantic/bg
        public static let inverseMuted = Primitive.gray800  // semantic/bg
        public static let card = Primitive.orange100  // semantic/bg
        public static let cardChip = Primitive.orange200  // semantic/bg
        public static let accent = Primitive.rose300  // semantic/bg
        public static let accentSubtle = Primitive.rose200  // semantic/bg
        public static let info = Primitive.cyan300  // semantic/bg
        public static let infoStrong = Primitive.cyan400  // semantic/bg
        public static let success = Primitive.green500  // semantic/bg
        public static let successSubtle = Primitive.green200  // semantic/bg
        public static let danger = Primitive.red500  // semantic/bg
        public static let dangerSubtle = Primitive.red100  // semantic/bg
        public static let accentPressed = Primitive.rose400  // semantic/bg
        public static let tintedPressed = Primitive.rose300  // semantic/bg
        public static let subtlePressed = Primitive.gray200  // semantic/bg
        public static let disabled = Primitive.gray200  // semantic/bg
        public static let selected = Primitive.black  // semantic/bg
        public static let filled = Primitive.lime500  // semantic/bg
        public static let filledPressed = Primitive.lime600  // semantic/bg
        public static let tinted = Primitive.rose200  // semantic/bg
        public static let warningSubtle = Primitive.yellow200  // semantic/bg
        public static let warning = Primitive.yellow500  // semantic/bg
        public static let chip = Primitive.brown600  // semantic/bg
        public static let indicator = Primitive.orange500  // semantic/bg
        public static let dim = Color(hex: 0x000000, opacity: 0.5)  // semantic/bg
        public static let dimSheet = Primitive.black50  // semantic/bg
        public static let inversePressed = Primitive.black  // semantic/bg
        public static let infoPressed = Primitive.cyan400  // semantic/bg
    }

    public enum Border {
        public static let `default` = Primitive.gray200  // semantic/border
        public static let card = Primitive.orange300  // semantic/border
        public static let info = Primitive.cyan200  // semantic/border
        public static let strong = Primitive.black  // semantic/border
        public static let selected = Primitive.rose300  // semantic/border
        public static let added = Primitive.cyan300  // semantic/border
    }

    public enum Icon {
        public static let secondary = Primitive.gray600  // semantic/icon
        public static let inverse = Primitive.white  // semantic/icon
        public static let danger = Primitive.red500  // semantic/icon
        public static let primary = Primitive.black  // semantic/icon
        public static let onTinted = Primitive.red500  // semantic/icon
        public static let onDisabled = Primitive.gray500  // semantic/icon
    }

    public enum Shadow {
        public static let tinted = Primitive.rose300  // semantic/shadow
        public static let neutral = Primitive.gray300  // semantic/shadow
        public static let filled = Primitive.lime600  // semantic/shadow
        public static let ambient = Color(hex: 0x000000, opacity: 0.08)  // semantic/shadow
        public static let bar = Primitive.black12  // semantic/shadow
    }
}
