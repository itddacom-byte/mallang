# 보안 규칙 테스트

Java 25 이상과 Node.js가 필요합니다.

```bash
cd rules_test && npm install && cd ..
npx --prefix rules_test firebase emulators:exec --only firestore,storage --project demo-mallang "node rules_test/rules.test.mjs"
```
