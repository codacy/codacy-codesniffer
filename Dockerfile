FROM sbtscala/scala-sbt:eclipse-temurin-alpine-25.0.3_9_1.12.13_3.8.4 AS doc-generator

WORKDIR /app

# phpDocumentor is a PHP script: the base image has no PHP, and phpDocumentor needs these extensions
RUN apk add --no-cache php85 php85-phar php85-tokenizer php85-ctype php85-dom php85-xml php85-xmlwriter \
        php85-simplexml php85-mbstring php85-iconv php85-fileinfo php85-xmlreader && \
    ln -s /usr/bin/php85 /usr/local/bin/php

RUN wget https://github.com/phpDocumentor/phpDocumentor/releases/download/v3.10.0/phpDocumentor.phar && \
    mv phpDocumentor.phar /usr/local/bin/phpdoc && \
    chmod +x /usr/local/bin/phpdoc

COPY build.sbt .
COPY docs /docs
COPY project project
COPY doc-generator doc-generator
COPY composer.json /app/composer.json

RUN sbt 'doc-generator/runMain codacy.codesniffer.docsgen.GeneratorMain'

FROM sbtscala/scala-sbt:graalvm-ce-22.3.3-b1-java17_1.12.11_3.8.4 AS builder

WORKDIR /app

COPY build.sbt .
COPY project project
COPY src src

RUN --mount=type=cache,target=/root/.cache/coursier \
    sbt nativeImage

FROM php:8.5-cli

WORKDIR /app

# Set environment variables
ENV COMPOSER_HOME=/app/.composer
ENV COMPOSER_ALLOW_SUPERUSER=1 
ENV PATH=${COMPOSER_HOME}/vendor/bin:${PATH}

# Update package manager and install necessary packages
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    git \
    unzip \
    zlib1g \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Install Composer and packages
RUN curl -sS https://getcomposer.org/installer | php
COPY composer.* ${COMPOSER_HOME}
RUN php composer.phar global install

# Cleanup and miscellaneous
RUN rm -rf /tmp/* && \
    useradd -m -u 2004 docker

# Copy codacy-codesniffer and docs
COPY --chown=docker:docker --from=builder /app/target/native-image/codacy-codesniffer bin/codacy-codesniffer
COPY --chown=docker:docker --from=doc-generator /docs/ /docs/
COPY --chown=docker:docker --from=doc-generator app/docs/ /docs/

WORKDIR /src

USER docker
ENTRYPOINT ["/app/bin/codacy-codesniffer"]
