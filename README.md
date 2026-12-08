# Task Manager System

Full-stack Task Manager application built with **React + Vite** on the frontend and an **Express.js** REST API with **MongoDB** persistence, **in-memory caching (`node-cache`)**, and decoupled **event-driven notifications**.

---

## Architecture Overview

- **Frontend**: React 19 SPA built with Vite, featuring route lazy-loading, responsive UI, cache benchmarking dashboard, and AI assistance.
- **Backend**: Express REST API exposing CRUD endpoints for tasks, health checks, and cache statistics.
- **Database**: MongoDB (Atlas cloud cluster or containerized MongoDB 7.0 engine).
- **Caching**: `node-cache` in-memory caching with automatic write-invalidation and cache statistics.
- **Notifications**: Decoupled asynchronous `EventEmitter` listening for task lifecycle events.
- **Containerization**: Production multi-stage `Dockerfile` and `docker-compose.yml` multi-container orchestration.

---

## Running with Docker & Docker Compose (Recommended)

Make sure [Docker](https://www.docker.com/) is installed and running on your system.

### 1. Start the Complete Stack with Docker Compose

To launch the full stack (App + MongoDB + Mongo-Express UI):

```bash
docker compose up -d --build
```

### 2. Access the Running Services

- **Task Manager App**: [http://localhost:5000](http://localhost:5000)
- **Container Health Check**: [http://localhost:5000/health](http://localhost:5000/health)
- **Cache Dashboard**: [http://localhost:5000/cache-dashboard](http://localhost:5000/cache-dashboard)
- **Mongo-Express Database GUI**: [http://localhost:8081](http://localhost:8081)
  - Username: `admin`
  - Password: `pass`

### 3. Check Container Status and Logs

```bash
# Check running containers
docker compose ps

# View real-time logs
docker compose logs -f

# View logs specifically for the app service
docker compose logs -f app
```

### 4. Stop the Containers

```bash
# Stop containers while preserving database volume
docker compose down

# Stop containers and remove volumes (clean reset)
docker compose down -v
```

---

## Building and Running with Standalone Dockerfile

To build and run just the application container:

```bash
# Build the production Docker image
docker build -t taskmanager:latest .

# Run the container (connecting to your MongoDB instance)
docker run -d \
  --name taskmanager \
  -p 5000:5000 \
  -e MONGODB_URI="mongodb+srv://<user>:<password>@<cluster>/taskmanager" \
  taskmanager:latest
```

---

## Local Development (Without Docker)

### Prerequisites

- Node.js 20+
- npm 10+
- MongoDB URI configured in `.env`

### Installation & Execution

```bash
# Install dependencies
npm install

# Start Express API server (port 5000)
npm run server

# In a separate terminal, start Vite frontend dev server (port 5173)
npm run dev
```

Run tests and linter:

```bash
# Run automated tests
npm test

# Run ESLint check
npm run lint

# Build production bundle
npm run build
```

---

## API Endpoints

| Method | Endpoint | Description | Cache Policy |
| :--- | :--- | :--- | :--- |
| `GET` | `/health` | Container health probe | No cache |
| `GET` | `/api/tasks` | Retrieve all tasks | Cached (`tasks:all`, TTL 60s) |
| `GET` | `/api/tasks/:id` | Retrieve single task | Cached (`tasks:<id>`, TTL 60s) |
| `POST` | `/api/tasks` | Create task `{ title, description, assignedUser }` | Invalidates cache |
| `PUT` | `/api/tasks/:id` | Update task fields | Invalidates cache |
| `DELETE` | `/api/tasks/:id` | Delete task | Invalidates cache |
| `GET` | `/api/cache/stats` | Cache hit/miss/invalidation statistics | Real-time stats |
| `POST` | `/api/ai/task-description` | Generate description with OpenAI | Live API proxy |

---

## AI Task Descriptions (Optional)

Configure `OPENAI_API_KEY` in your `.env` or pass it in `docker-compose.yml`. `OPENAI_MODEL` defaults to `gpt-4o-mini`. If unconfigured, the UI continues to function smoothly with manual descriptions.

---

## Academic Documentation

- [DOCKER.md](DOCKER.md) - Containerization with Docker & Docker Compose (Lab Report & Class Notes)
- [CACHE-PERFORMANCE.md](CACHE-PERFORMANCE.md) - In-Memory Caching Benchmarks (`node-cache`)
- [PERFORMANCE.md](PERFORMANCE.md) - Route Lazy-Loading Performance Measurements
- [MATURITY.md](MATURITY.md) - Richardson Maturity Model (RMM) Evaluation
