FROM node:24-alpine

ENV NODE_ENV=production \
    APP_PORT=3000

WORKDIR /app

COPY --chmod=a+rX package.json package-lock.json ./
RUN npm ci --omit=dev \
 && npm install --no-save --omit=dev aws-sdk@2 \
 && npm cache clean --force

COPY --chmod=a+rX . .

USER node

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD ["wget", "-q", "-O", "/dev/null", "http://127.0.0.1:3000/"]

CMD ["node", "index.js"]
