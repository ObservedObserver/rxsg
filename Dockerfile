FROM php:7.1-apache

# Buster reached EOL; point apt at the Debian archive mirrors
RUN echo "deb http://archive.debian.org/debian buster main" > /etc/apt/sources.list \
    && echo "deb http://archive.debian.org/debian buster-updates main" >> /etc/apt/sources.list \
    && echo "deb http://archive.debian.org/debian-security buster/updates main" >> /etc/apt/sources.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        libcurl4-openssl-dev \
        libpng-dev \
        libjpeg62-turbo-dev \
        libfreetype6-dev \
    && docker-php-ext-configure gd --with-freetype-dir=/usr/include/ --with-jpeg-dir=/usr/include/ --with-png-dir=/usr/include/ \
    && docker-php-ext-install -j"$(nproc)" mysqli pdo pdo_mysql mbstring curl gd \
    && rm -rf /var/lib/apt/lists/*

RUN a2enmod rewrite

# Auto-prepend the mysql_* compatibility shim + enable short open tags
COPY docker/php-shim.ini /usr/local/etc/php/conf.d/zz-shim.ini

WORKDIR /var/www/html
