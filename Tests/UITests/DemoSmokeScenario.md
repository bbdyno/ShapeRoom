# Demo Result smoke scenario v1

The UI test clean-installs then launches with only the deterministic heart
fixture and external services disabled. It first advances onboarding through
welcome/sample/preview using `onboarding.next`, uses onboarding `demo.finish`,
then advances success/privacy using `onboarding.next`. It asserts static text
`tab.create` (it is not a button), then taps `demo.choose`, `demo.candidate`,
`demo.start`, and `demo.finish`; it verifies `result.title` and `privacy.preview`
and captures a screenshot attachment only after Result appears.
