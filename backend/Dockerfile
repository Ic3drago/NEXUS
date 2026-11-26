# Multi-stage Production Dockerfile for Re:Amino Dart Modular Backend
# Compiles to a tiny, fast AOT native binary (~15MB runtime image)

FROM dart:stable AS build
WORKDIR /app

COPY pubspec.* ./
RUN dart pub get

COPY . .
RUN dart pub get --offline
RUN dart compile exe bin/server.dart -o bin/reamino_server

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates && rm -rf /var/lib/apt/lists/*
WORKDIR /app

COPY --from=build /runtime/ /
COPY --from=build /app/bin/reamino_server /app/bin/reamino_server

ENV REAMINO_HOST=0.0.0.0
ENV REAMINO_PORT=8080
EXPOSE 8080

CMD ["/app/bin/reamino_server"]
