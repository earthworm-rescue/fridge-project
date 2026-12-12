# QA: IconButton 꺼진 아이콘 gray/300 (커밋 a9eddad, 기준 ecc6127)

결과: 통과 (확인 못 한 항목: 아래 참고)

## 1. 변경 범위
- 바뀐 파일: IconButton.swift, ComponentSpecTests.swift, IconButtonDisabledRenderTests.swift(새), decisions.md, 스크린샷 2장. 스타일 변경은 비활성 아이콘 색뿐이에요.
- Subtle · Plain: `primitive/gray/300`(#CECECE) 100%, 0.4 투명도 코드(`iconOpacity`, `disabledIconOpacity`) 삭제. Accent · Tinted · Muted: `icon/on-disabled` 그대로.
- 생성된 토큰 파일 손편집 없음. `motion_curve_arrow.json`은 커밋에 없음(추적 안 되는 파일로만 남음).
- 통과.

## 2. Figma 대조 (읽기만, 숫자 비교)
- Subtle Disabled `1032:1315`: 변수 primitive/gray/300 = #cecece (앱 DSColor.Primitive.gray300과 같음). 아이콘에 투명도 설정 없음(100%).
- Plain Disabled `1061:1807`: primitive/gray/300 = #cecece, 투명도 설정 없음(100%).
- Button/Icon `1032:1331` 전체 변수에 semantic/icon/on-disabled = #989898(gray/500, 앱 값과 같음)이 있어요. Accent · Tinted 비활성 아이콘이 이 변수에 묶인 것은 변수 목록으로만 확인했고, 노드별 바인딩은 따로 열지 않았어요(확인 못 함).
- 통과.

## 3. 화면 비교
- fig-G before/after (subtle, plain): 눈으로 거의 같아요. Subtle은 구분이 안 되고, Plain은 after가 아주 조금 또렷해요.
- 새 스크린샷 dgray-subtle · dgray-plain: 테스트가 아이콘 픽셀 #CECECE(±2)를 확인해요 (앱 테스트 통과 보고).
- 통과.

## 확인 못 함
- 시뮬레이터는 켜지 않았어요(지시). 테스트 통과는 PM 보고를 믿었어요.
