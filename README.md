# Docker Container Proxy by Traefik

A dynamic reverse proxy setup that automatically routes traffic to any Docker container on your host based on their name and port. Powered by Traefik and a Ruby-based configuration generator.

## Features

- **True Zero-Config Routing**: Access any container via `http://<container-name>-<port>.localhost/`. No `networks` or `labels` required in your containers!
- **Automatic Detection**: Automatically detects new containers and their exposed ports.
- **Dynamic Networking**: The proxy automatically connects itself to your target container's networks.
- **Traefik Dashboard**: Built-in dashboard available at `http://localhost/`.
- **Lightweight**: Powered by Traefik v3.8.3 and Ruby 4.0.2 (Alpine).

## Getting Started

### Prerequisites

- Docker and Docker Compose

### Launch the Proxy

Clone this repository and run:

```bash
docker compose up -d
```

This will start:
1. **Traefik**: The edge router (bound to `127.0.0.1:80`).
2. **Generator**: A Ruby script that watches Docker events and dynamically manages routing and networking.

### Usage

Once started, you can access your containers using the following URL pattern:
`http://<container-name>-<port>.localhost/`

> [!NOTE]
> If the container name contains underscores (`_`), they will be automatically replaced with hyphens (`-`).
> For example, a container named `my_web_app` will be accessible at `http://my-web-app-80.localhost/`.

For example, if you run a standalone nginx:
```bash
docker run --name my-nginx -d nginx:alpine
```
It will be automatically available at: [http://my-nginx-80.localhost/](http://my-nginx-80.localhost/)

To see the Traefik Dashboard:
- [http://localhost/](http://localhost/)

## Configuration

### Customizing the Proxy Port

By default, Traefik binds to port `80` on `127.0.0.1`. You can change this using an environment variable:

```bash
DOCKER_CONTAINER_PROXY_BY_TRAEFIK_PORT=8000 docker compose up -d
```
Then access it via `http://localhost:8000/`.

### Keeping Routes on Transient Errors

If the Generator fails to inspect a running container (e.g. a transient Docker API error), it keeps the routes from the last successful scan. The routes are removed only after the scans keep failing for `DOCKER_CONTAINER_PROXY_BY_TRAEFIK_EXPIRE_SEC` seconds (default: `300`). Routes of stopped or removed containers are removed immediately.

```bash
DOCKER_CONTAINER_PROXY_BY_TRAEFIK_EXPIRE_SEC=600 docker compose up -d
```

### How it Works

To make a container accessible through the proxy, it only needs to meet one condition:
- It must have one or more ports defined in `expose` (or `ports`).

The proxy will handle the rest:
1. The **Generator** detects the new container.
2. It instructs **Traefik** to connect to the target container's network.
3. It generates a routing rule for `http://<container-name>-<port>.localhost/`.

### Port Ranges

A container that exposes 10 or more consecutive ports, for example with `expose: ["3000-3999"]`, gets one router and one service for the whole run instead of one of each per port, which keeps the Traefik Dashboard readable. Every port in the run is still reachable at `http://<container-name>-<port>.localhost/`.

| Port | Router | Service |
| --- | --- | --- |
| A single port, or a run of fewer than 10 | `<container-name>-<port>-router` | `<container-name>-<port>` |
| A run of 10 or more | `<container-name>-<first>-<last>-router` | `<container-name>-<first>-<last>` |

The router of a run matches the host of each port in it with `HostRegexp`, and its `portproxy` middleware, a local Traefik plugin in `plugins-local/`, proxies the request to the port in the host. The service only shows the run in the dashboard: it points at the first port, and requests never go through it. As the plugin does the proxying, Traefik's service options, such as health checks, do not apply to a run.

Traefik loads the plugin when it starts, so restart it after changing the plugin:

```bash
docker compose restart traefik
```

## Architecture

- **Generator (Ruby 4.0.2)**: Watches `/var/run/docker.sock`, manages Traefik's network connections, and writes dynamic configuration to `/config/dynamic_conf.yml`.
- **Traefik (v3.8.3)**: Watches the `/config` directory and applies routing rules in real-time.
- **`portproxy` plugin (Go, run by Traefik's Yaegi interpreter)**: Proxies the requests of a port range to the port in their host.

The `/config` directory is a named volume (`config`) shared by both containers, so nothing is written to the host's working tree.

### Inspecting the Generated Configuration

To see the dynamic configuration currently generated:

```bash
docker compose exec traefik cat /config/dynamic_conf.yml
```

The routers and services loaded by Traefik can also be checked in the Traefik Dashboard.

The volume persists across `docker compose down`, but the Generator rewrites the configuration right after it starts. To remove the volume as well:

```bash
docker compose down --volumes
```

## Development

Run the tests of the Generator, which use [test-unit](https://github.com/test-unit/test-unit), with:

```bash
cd generator
bundle install
bundle exec ruby test/port_range_test.rb
```
