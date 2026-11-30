# FitCenter kiosk — local prototype only

Màn hình check-in bằng khuôn mặt, chạy trên Windows. Cài và chạy theo [README gốc](../../README.md): `setup.ps1` rồi `start.ps1`.

This app is outside the accepted fresh Web Core admission flow. Backend kiosk and real Face admission stay **OFF by default**. PR10 validation covers Web compile, synthetic client/state tests and trusted-loopback Backend scan HTTP/PostgreSQL; it does not validate native camera operation, biometric accuracy or PAD/liveness.

The client uses the `/v1/identify` and `/v1/enroll` contract in [docs/face/API_CONTRACT.md](../../docs/face/API_CONTRACT.md), served by [face/service](../../face/service). [service_v2](../../face/service_v2/openapi.json) does not implement these routes.

`NOT_PERFORMED` is not liveness success. The line "Thanh chắn cửa đã được mở." on the success screen is display text only: nothing controls a door. Missing Core connection raises an error. One request is in-flight, existing cooldown/stale-result behavior remains. Backend 30 minute dedupe is a separate rule.

Never build service/Admin secrets into Member/PT/Admin Web apps. The kiosk's development token defines (set by `setup.ps1`) are extractable from its build and are unsuitable for production distribution. Native deployment/authentication and camera crash history remain unverified; do not use this to admit people through a real door.

[PR10 contract/guarded test runner](../../docs/PR10_REMEDIATION.md), [Face operator consent/evaluation quickstart](../../docs/backend-handover/25_FACE_CAMERA_EVALUATION_QUICKSTART.md). Dataset/calibration/evaluation human study remains deferred.
