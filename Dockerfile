FROM node:22-alpine
ENV NODE_ENV=production PORT=3000
WORKDIR /app
COPY servidor/package.json servidor/package-lock.json ./
RUN npm ci --omit=dev
COPY servidor/*.js ./
COPY servidor/baralhos ./baralhos
COPY servidor/public ./public
RUN node comprimir.js public
RUN mkdir dados && chown node:node dados
VOLUME /app/dados
USER node
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s CMD wget -qO- http://127.0.0.1:3000/saude || exit 1
CMD ["node", "server.js"]
