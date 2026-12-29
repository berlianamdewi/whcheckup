FROM mcr.microsoft.com/devcontainers/php:8.4
RUN apt-get update && apt-get install -y libpq-dev postgresql-client \
    && docker-php-ext-install pdo_pgsql pgsql