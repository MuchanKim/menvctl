# menvctl

## 릴리즈 전 CHANGELOG
`menvctl release`는 `## [X.Y.Z]` 섹션이 없으면 변경된 파일·스킬·에이전트만 나열한 초안을 자동 생성한다. 이를 막으려고 릴리즈 요청을 받으면 먼저 아래를 한다.

1. `git diff`와 `git status`로 이번 릴리즈의 실제 변경을 읽는다.
2. `CHANGELOG.md`에 `## [X.Y.Z] - YYYY-MM-DD` 섹션을 직접 쓴다. 파일명이 아니라 무엇이 어떻게 바뀌었는지를 적는다. 형식은 Keep a Changelog(Added, Changed, Removed, Fixed)를 따른다.
3. 작성한 섹션을 사용자에게 보여 주고 승인을 받은 뒤에 `menvctl release`를 실행한다.

버전을 따로 안 정하면 다음 minor(예: v2.0.0 → v2.1.0)다. 섹션이 이미 있으면 `release`가 그 내용을 그대로 릴리즈 노트로 쓴다.
