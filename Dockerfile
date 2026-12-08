# ==============================================================================
# CLASS COMMENTS: DOCKERFILE CONFIGURATION
# Course: Web Frameworks (Sem 5)
# Practical: Containerization with Docker and Docker Compose
# Component: Full-Stack Task Manager Container (Express API + Built React Client)
#
# PEDAGOGICAL CONCEPTS DEMONSTRATED:
# 1. Multi-Stage Builds: Separates the build environment (Node + Vite compiler)
#    from the production runtime environment, keeping the final image lightweight
#    (~170MB vs >1GB) and minimizing security vulnerabilities.
# 2. Docker Layer Caching: Copies package manifests (`package*.json`) before
#    source code so `npm ci` is re-run only when dependencies change.
# 3. Principle of Least Privilege: Executes the application under the non-root
#    `node` system user instead of default `root`, protecting the host OS.
# 4. Built-in Healthchecks: Configures continuous health probes to verify that
#    the application process is actively answering HTTP requests.
# ==============================================================================

# ------------------------------------------------------------------------------
# STAGE 1: Frontend & Application Builder
# ------------------------------------------------------------------------------
FROM node:20-alpine AS builder

# Set the working directory inside the build container
WORKDIR /app

# Copy dependency manifests first to leverage Docker layer caching
COPY package.json package-lock.json ./

# Install ALL dependencies (including Vite, React compiler, and plugins)
RUN npm ci

# Copy application source code for the build
COPY . .

# Compile and bundle the React SPA into static production assets in /app/dist
RUN npm run build

# ------------------------------------------------------------------------------
# STAGE 2: Production Runtime
# ------------------------------------------------------------------------------
FROM node:20-alpine AS runner

# Set production environment flags
ENV NODE_ENV=production
ENV PORT=5000

# Set working directory for the runtime container
WORKDIR /app

# Copy dependency manifests for clean production-only dependency install
COPY package.json package-lock.json ./

# Install ONLY production dependencies to keep the runtime footprint small
RUN npm ci --omit=dev && npm cache clean --force

# Copy pre-compiled frontend bundle from the builder stage
COPY --from=builder /app/dist ./dist

# Copy backend server modules and utilities
COPY server.js ./
COPY cache.js ./
COPY notifications.js ./

# Assign ownership of application files to the built-in non-root 'node' user
RUN chown -R node:node /app

# Switch to the non-root user for security compliance
USER node

# Document the port that the container listens on at runtime
EXPOSE 5000

# Configure container health check using Node 20 native fetch (no curl/wget dependency)
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:5000/health').then(r => r.ok ? process.exit(0) : process.exit(1)).catch(() => process.exit(1))"

# Define the default command to start the Express server
CMD ["node", "server.js"]
