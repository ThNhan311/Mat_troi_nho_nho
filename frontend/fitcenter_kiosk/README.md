# FitCenter kiosk — local prototype only

This app is outside the accepted fresh Web Core admission flow. Backend kiosk and real Face admission stay **OFF by default**. Current PR10 validation covers Web compile, synthetic client/state tests and trusted-loopback Backend scan HTTP/PostgreSQL; it does not validate native camera operation, biometric accuracy or PAD/liveness.

The client uses legacy Face `/v1/identify`/`/v1/enroll` contracts. Do not assume [service_v2](../../face/service_v2/openapi.json) implements those legacy routes or that the old source comment pointing to docs/face/API_CONTRACT.md supplies a tracked contract. A separately reviewed compatible legacy runtime is still required for that optional prototype; no server/model is silently replaced by a mock.

No real participant images/embeddings were collected in this PR. `NOT_PERFORMED` is not liveness success. UI labels mark check-in as experimental/no real door; missing Core connection raises an error. One request is in-flight, existing cooldown/stale-result behavior remains. Backend30minute dedupe is a separate rule.

Never build service/Admin secrets into Member/PT/Admin Web apps. The kiosk's optional development token defines are extractable from its build and are unsuitable for production distribution. Tested Web builds did not embed credentials. Native deployment/authentication and camera crash history remain unverified; do not enable admission from these tests.

[PR10 contract/guarded test runner](../../docs/PR10_REMEDIATION.md), [Face operator consent/evaluation quickstart](../../docs/backend-handover/25_FACE_CAMERA_EVALUATION_QUICKSTART.md). Dataset/calibration/evaluation human study remains deferred.
