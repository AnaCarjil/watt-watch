# Stage 1: Build the Flutter web application
FROM debian:bookworm-slim AS builder

ARG FLUTTER_VERSION=3.41.8

RUN apt-get update && apt-get install -y \
    curl \
    git \
    unzip \
    xz-utils \
    zip \
    libglu1-mesa \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Install Flutter SDK
RUN git clone --depth 1 \
    --branch ${FLUTTER_VERSION} \
    https://github.com/flutter/flutter.git \
    /opt/flutter

ENV PATH="/opt/flutter/bin:${PATH}"

RUN flutter config --enable-web
RUN flutter precache --web

WORKDIR /app

# Install project dependencies
COPY pubspec.yaml pubspec.lock ./

RUN flutter pub get

# Copy the application source code
COPY . .

# Build configuration
ARG HOME_ID

# Compile the web application
RUN flutter build web --release \
    --dart-define=HOME_ID=${HOME_ID}

# Stage 2: Serve the application with Nginx
FROM nginx:alpine

COPY nginx.conf /etc/nginx/conf.d/default.conf

COPY --from=builder /app/build/web /usr/share/nginx/html

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]