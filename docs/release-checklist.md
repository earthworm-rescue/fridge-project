# 출시 체크리스트

👤 = 직접 해야 하는 일 (계정·결제·법적 확인). 나머지는 에이전트가 도울 수 있어요.

## 개발 환경

- [ ] 👤 Xcode 설치 (지금 이 Mac에는 Command Line Tools만 있어요) 후 `sudo xcode-select -s /Applications/Xcode.app`
- [ ] Xcode 프로젝트와 `DesignSystem` 패키지 만들기
- [ ] 👤 GitHub 등 원격 저장소 연결 (선택)

## 계정·법적

- [ ] 👤 Apple Developer Program 가입 (연 $99, 개인 / 사업자 선택)
- [ ] 👤 앱 이름 정하고 App Store Connect에서 중복 확인
- [ ] 개인정보처리방침 초안 → 👤 공개 URL에 게시
- [ ] App Store Connect 개인정보 항목(수집 데이터) 작성
- [ ] 👤 손글씨 한글 폰트 `mr_round`(mr_round-Medium.ttf, 저작권 표시 "THE SLOW MIND")의 앱 임베딩·상업 배포 허용 여부 확인 — 앱 번들 `App/Resources/Fonts`에 들어가 있어요
- [ ] 👤 재료 일러스트·아이콘 권리 확인 (직접 제작 / 외부 소스)
- [ ] 오픈 소스 폰트 고지 (IBM Plex Mono, Noto Sans KR 등 OFL) — IBM Plex Mono OFL 원문은 `App/Resources/Fonts/IBMPlexMono-OFL.txt`

## 제품

- [ ] `docs/decisions.md`의 "개발 전에 정해야 함" 항목 모두 결정
- [ ] 첫 출시 범위 확정 (화면 목록, 재료 범위)

## 품질

- [ ] 접근성: 터치 영역 44pt, VoiceOver 라벨, Dynamic Type 범위
- [ ] 기기 크기별 확인: iPhone SE / 일반 / Pro Max
- [ ] 👤 TestFlight 베타 (기간, 테스터)
- [ ] 크래시 확인 (Xcode Organizer)

## 스토어 자료

- [ ] 앱 아이콘
- [ ] 스크린샷 (6.9", 6.5")
- [ ] 앱 설명, 부제, 키워드
- [ ] 지원 URL
