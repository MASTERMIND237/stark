FROM dart:stable AS build

WORKDIR /app
COPY docker/backend_pubspec.yaml pubspec.yaml
RUN dart pub get

COPY bin/server.dart bin/server.dart
COPY lib/backend lib/backend
RUN dart compile exe bin/server.dart -o /out/stark-server

FROM debian:bookworm-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates libsqlite3-0 \
    && rm -rf /var/lib/apt/lists/*

COPY --from=build /out/stark-server /usr/local/bin/stark-server
RUN mkdir -p /data
EXPOSE 8080
ENTRYPOINT ["/usr/local/bin/stark-server"]
