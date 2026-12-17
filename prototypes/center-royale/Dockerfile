# 센터 로얄 온라인 서버 — 설치할 패키지가 없어서 파일만 복사하면 끝
#   docker build -t center-royale prototypes/center-royale
#   docker run --rm -p 8787:8787 center-royale     → http://localhost:8787/?online
FROM node:22-alpine
WORKDIR /app
COPY package.json index.html ./
COPY server ./server
ENV NODE_ENV=production PORT=8787
USER node
EXPOSE 8787
HEALTHCHECK --interval=30s --timeout=3s CMD wget -qO- http://127.0.0.1:$PORT/health >/dev/null || exit 1
CMD ["node", "server/server.js"]
