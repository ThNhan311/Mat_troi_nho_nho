FROM ghcr.io/cirruslabs/flutter:stable AS build
WORKDIR /src
RUN FLUTTER_DIR="$(dirname "$(dirname "$(which flutter)")")" && \
    git -C "$FLUTTER_DIR" fetch --depth=1 https://github.com/flutter/flutter.git stable && \
    git -C "$FLUTTER_DIR" checkout -B stable FETCH_HEAD && \
    flutter --version

COPY frontend/fitcenter_member frontend/fitcenter_member
RUN cd frontend/fitcenter_member && flutter pub get && flutter build web --no-web-resources-cdn \
    --dart-define=API_BASE_URL=http://localhost:18086/api/v1 \
    --dart-define=KEEP_SESSION_ON_RELOAD=true

COPY frontend/fitcenter_pt frontend/fitcenter_pt
RUN cd frontend/fitcenter_pt && flutter pub get && flutter build web --no-web-resources-cdn \
    --dart-define=API_BASE_URL=http://localhost:18086/api/v1 \
    --dart-define=KEEP_SESSION_ON_RELOAD=true

COPY frontend/fitcenter_ad frontend/fitcenter_ad
RUN cd frontend/fitcenter_ad && flutter pub get && flutter build web --no-web-resources-cdn \
    --dart-define=API_BASE_URL=http://localhost:18086/api/v1 \
    --dart-define=KEEP_SESSION_ON_RELOAD=true \
    --dart-define=FACE_KIOSK=true

FROM nginx:alpine
COPY frontend/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /src/frontend/fitcenter_member/build/web /usr/share/nginx/html/member
COPY --from=build /src/frontend/fitcenter_pt/build/web /usr/share/nginx/html/pt
COPY --from=build /src/frontend/fitcenter_ad/build/web /usr/share/nginx/html/ad

EXPOSE 3000 3001 3002
