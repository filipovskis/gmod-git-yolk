# Образ Pterodactyl для Garry's Mod: стандартный ghcr.io/pterodactyl/games:source
# плюс git и обновление кода из git перед стартом (deploy_update.sh).

FROM ghcr.io/pterodactyl/games:source

USER root
RUN apt-get update \
    && apt-get install -y --no-install-recommends git openssh-client ca-certificates libnss-wrapper \
    && rm -rf /var/lib/apt/lists/*

COPY deploy_update.sh /deploy_update.sh
RUN sed -i 's/\r$//' /deploy_update.sh && chmod 755 /deploy_update.sh

USER container
CMD [ "/bin/bash", "-c", "/bin/bash /deploy_update.sh; exec /bin/bash /entrypoint.sh" ]
