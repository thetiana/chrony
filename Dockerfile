FROM alpine:3.21

RUN apk add --no-cache chrony bash

COPY chrony.template.conf /etc/chrony/chrony.template.conf
COPY entrypoint.sh /entrypoint.sh

RUN chmod +x /entrypoint.sh \
    && mkdir -p /var/lib/chrony

VOLUME ["/var/lib/chrony"]

ENTRYPOINT ["/entrypoint.sh"]
