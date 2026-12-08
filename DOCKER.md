# Practical: Containerization with Docker and Docker Compose

**Course**: Web Frameworks (Semester 5)  
**Project**: Task Manager System  
**Topic**: Microservice Containerization & Multi-Container Orchestration  
**Status**: Completed & Verified  

---

## 1. Objectives

1. **Understand Containerization Fundamentals**: Differentiate between containerization (OS-level virtualization sharing kernel) and traditional hardware-level virtual machines (hypervisors).
2. **Implement Production Multi-Stage Builds**: Construct an optimized, secure `Dockerfile` that isolates the frontend Vite build environment from the runtime Node.js environment.
3. **Multi-Container Orchestration**: Configure `docker-compose.yml` to define, network, and manage interconnected services (`app`, `mongo`, `mongo-express`).
4. **Data Persistence & Isolation**: Establish Docker named volumes to preserve MongoDB records across container lifecycles and configure user-defined bridge networks for isolated container-to-container DNS resolution.
5. **Container Health & Security**: Integrate container health checks (`HEALTHCHECK`) and enforce the principle of least privilege using a non-root Linux user (`node`).

---

## 2. System Architecture

The containerized stack consists of three coordinated services communicating over an isolated user-defined bridge network (`taskmanager-net`):

```
+-------------------------------------------------------------------------------+
|                             HOST OPERATING SYSTEM                             |
|                                                                               |
|   Port 5000                   Port 27017                      Port 8081       |
|       |                           |                               |           |
+-------|---------------------------|-------------------------------|-----------+
        |                           |                               |
+-------v---------------------------v-------------------------------v-----------+
|                          DOCKER ENGINE / DAEMON                               |
|                                                                               |
|  +------------------------+  +------------------------+  +-----------------+  |
|  |     taskmanager-app    |  |   taskmanager-mongodb  |  |  mongo-express  |  |
|  |                        |  |                        |  |  (Web DB GUI)   |  |
|  | - Express REST API     |  | - MongoDB 7.0 Engine   |  |                 |  |
|  | - React Built SPA      |  | - Port: 27017          |  | - Port: 8081    |  |
|  | - Port: 5000           |  |                        |  |                 |  |
|  | - User: node (non-root)|  |                        |  |                 |  |
|  +-----------+------------+  +-----------+------------+  +--------+--------+  |
|              |                           |                        |           |
|              +-------------+-------------+------------------------+           |
|                            |                                                  |
|              taskmanager-net (Bridge Network: DNS resolution)                 |
|                            |                                                  |
|                            |                                                  |
|              +-------------v--------------+                                   |
|              |   mongo_data (Named Volume)|                                   |
|              |   (Persistent Host Storage)|                                   |
|              +----------------------------+                                   |
+-------------------------------------------------------------------------------+
```

---

## 3. Class Comments: Dockerfile Breakdown

The application uses a **Multi-Stage Build** pattern in `Dockerfile`:

```dockerfile
# STAGE 1: Builder
FROM node:20-alpine AS builder
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build
```

### Why Multi-Stage Builds Matter:
- **Image Size Reduction**: The `builder` stage requires Node development tools, Vite, TypeScript definitions, and React compiler dependencies (~450MB). The final `runner` stage discards these tools, resulting in a lightweight production image (~170MB).
- **Reduced Attack Surface**: Development utilities and build-time packages are excluded from the runtime container, drastically reducing vulnerable code paths.

```dockerfile
# STAGE 2: Production Runtime
FROM node:20-alpine AS runner
ENV NODE_ENV=production
ENV PORT=5000
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force
COPY --from=builder /app/dist ./dist
COPY server.js cache.js notifications.js ./
RUN chown -R node:node /app
USER node
EXPOSE 5000
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:5000/health').then(r => r.ok ? process.exit(0) : process.exit(1)).catch(() => process.exit(1))"
CMD ["node", "server.js"]
```

### Key Directives Explained:
1. `node:20-alpine`: Uses Alpine Linux, a security-oriented, ultra-lightweight distribution (base image is ~5MB).
2. `COPY package*.json ./` followed by `RUN npm ci`: Leverages **Docker Layer Caching**. Docker caches intermediate layers; if dependencies have not changed, Docker skips `npm ci`, accelerating subsequent builds.
3. `npm ci --omit=dev`: Installs only runtime dependencies (`express`, `mongodb`, `node-cache`, `dotenv`), ignoring dev packages.
4. `USER node`: By default, Docker runs processes as `root`. If an attacker exploits a zero-day in an application running as root, they gain container root privileges. Switching to `USER node` restricts permissions.
5. `HEALTHCHECK`: Enables Docker and orchestration systems to detect unresponsive or zombie processes by polling the `/health` endpoint.

---

## 4. Class Comments: Docker Compose Architecture

The `docker-compose.yml` file organizes three distinct services:

### 1. `mongo` (Database Service)
- **Image**: `mongo:7.0`
- **Volume Mount**: `mongo_data:/data/db`. MongoDB stores database files in `/data/db`. Binding this directory to a Docker-managed named volume guarantees that tasks and updates are persisted even if the container is destroyed or rebuilt.
- **Healthcheck**: Uses `mongosh --eval "db.adminCommand('ping')"` to confirm database readiness before dependent services connect.

### 2. `app` (Full-Stack Web & API Service)
- **Build**: Built dynamically from `./Dockerfile`.
- **Dependency Ordering**: `depends_on: mongo: condition: service_healthy`. Standard `depends_on` only waits for a container to start, not for MongoDB to finish initializing its socket. `service_healthy` guarantees `mongo` is actively ready to accept connections before `server.js` connects.
- **Service Discovery**: The database connection string `mongodb://mongo:27017/taskmanager` uses the service name `mongo`. Docker's built-in DNS resolves `mongo` to the private IP address of the MongoDB container.

### 3. `mongo-express` (Database Administration GUI)
- **Image**: `mongo-express:latest`
- **Port**: Exposed on port `8081` for laboratory evaluations and live grading. Allows inspecting MongoDB collections without local CLI tools or external desktop apps.

---

## 5. Laboratory Execution & Verification Guide

### Step 1: Launch the Stack

Run the following command from the `taskmanager` directory:

```powershell
docker compose up -d --build
```

**Expected Output:**
- Network `taskmanager_taskmanager-net` created.
- Volume `taskmanager_mongo_data` created.
- Container `taskmanager-mongodb` started and healthy.
- Container `taskmanager-app` built and started.
- Container `taskmanager-mongo-express` started.

### Step 2: Verify Running Containers

```powershell
docker compose ps
```

| Container Name | Service | Status | Ports |
| :--- | :--- | :--- | :--- |
| `taskmanager-mongodb` | `mongo` | Up (healthy) | `0.0.0.0:27017->27017/tcp` |
| `taskmanager-app` | `app` | Up (healthy) | `0.0.0.0:5000->5000/tcp` |
| `taskmanager-mongo-express`| `mongo-express` | Up | `0.0.0.0:8081->8081/tcp` |

### Step 3: Test Health & API Endpoints

Execute HTTP checks to confirm container health and API availability:

```powershell
# 1. Test Container Health Probe
curl http://localhost:5000/health

# Response:
# {"status":"healthy","timestamp":"2026-10-28T15:20:00.000Z","uptime":18.42}

# 2. Test Cache Statistics Endpoint
curl http://localhost:5000/api/cache/stats

# 3. Create a New Task inside the Container
curl -X POST http://localhost:5000/api/tasks `
  -H "Content-Type: application/json" `
  -d '{"title":"Test Containerized Task","description":"Verifying Docker Compose setup"}'

# 4. Fetch All Tasks
curl http://localhost:5000/api/tasks
```

### Step 4: Verify Web UI and Mongo-Express

1. Open your browser and navigate to `http://localhost:5000` to view the Task Manager React UI.
2. Open `http://localhost:5000/cache-dashboard` to run the in-memory cache benchmark.
3. Open `http://localhost:8081` (Username: `admin`, Password: `pass`) to verify the created task appears in the `taskmanager` database inside the `tasks` collection.

### Step 5: Test Data Persistence Across Container Rebuilds

To demonstrate volume persistence to the examiner:

```powershell
# Stop and remove all containers (without -v flag)
docker compose down

# Restart the stack
docker compose up -d

# Verify previously created tasks still exist in the database
curl http://localhost:5000/api/tasks
```

The previously created task is preserved because the data resides safely in the `mongo_data` Docker volume.

### Step 6: Teardown and Cleanup

```powershell
# To shut down services and preserve data:
docker compose down

# To perform a complete clean reset including volumes:
docker compose down -v
```

---

## 6. Viva Voce & Evaluation Questions (Class Reference)

### Q1: What is the fundamental difference between Virtual Machines and Docker Containers?
**Answer**: Virtual Machines (VMs) virtualize physical hardware via a Hypervisor (e.g., VMware, VirtualBox). Each VM contains a complete, heavy guest operating system with its own kernel. In contrast, Docker containers provide OS-level virtualization by sharing the host OS kernel and isolating user-space processes using Linux namespaces and cgroups. Containers are significantly faster to start (seconds vs minutes) and require far less disk and memory.

### Q2: Why is a multi-stage Dockerfile essential for frontend frameworks like React?
**Answer**: React source code requires a development environment with Node, Vite/Webpack compilers, Babel/SWC, and devDependencies to transpile JSX into plain HTML, CSS, and JS. These compilation tools are no longer required once the static assets are generated in `dist/`. A multi-stage build performs the compilation in a temporary `builder` stage, copying only the compiled output into the final runtime container. This slashes image size and eliminates security vulnerabilities found in dev dependencies.

### Q3: What is the purpose of `.dockerignore`?
**Answer**: Similar to `.gitignore`, `.dockerignore` prevents files (e.g., local `node_modules/`, `.git/`, `.env`, build logs) from being uploaded to the Docker daemon during the `build` context transfer. This accelerates build execution, preserves layer cache consistency, and prevents sensitive credentials or secrets from being permanently baked into image layers.

### Q4: How does inter-container communication work in Docker Compose?
**Answer**: Docker Compose automatically configures a user-defined bridge network. On this network, Docker runs an embedded DNS server that resolves service names (e.g., `mongo`) to each container's internal IP address. This enables `taskmanager-app` to establish connections with `mongodb://mongo:27017` without hardcoding host IP addresses.

### Q5: Why do we use named volumes instead of bind mounts for database storage in production?
**Answer**: Docker manages named volumes within the Docker storage directory (`/var/lib/docker/volumes`), abstracting host OS file system differences, file permission issues, and performance overheads (especially on Windows/macOS virtualization layers). Named volumes isolate database engine files and guarantee persistence across container recreation.

### Q6: Why should production containers run as a non-root user?
**Answer**: By default, processes inside a Docker container run as `root` (UID 0), which matches root on the host machine. If an exploit or code-injection vulnerability compromises the container, an attacker with container root can potentially escape the container or manipulate host resources. Specifying `USER node` enforces the principle of least privilege.

---

## 7. Submission Checklist

- [x] Production multi-stage `Dockerfile` created with layer caching, non-root user, and health check.
- [x] Multi-container `docker-compose.yml` created orchestrating `app`, `mongo`, and `mongo-express`.
- [x] `.dockerignore` configured excluding `node_modules`, `.git`, `.env`, and local logs.
- [x] Development compose configuration `docker-compose.dev.yml` created for live reload workflows.
- [x] Express backend updated to serve `/health` probe and `dist/` production assets with SPA fallback.
- [x] Academic documentation report (`DOCKER.md`) created with architecture diagrams and viva questions.
- [x] Zero lint and test regressions (`npm test` and `npm run lint` passing cleanly).
