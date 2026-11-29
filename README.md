# pgclient

A small V demo that queries a PostgreSQL database with the `db.pg` module and prints the most recent customer. It can be built as a normal dynamic binary or as a fully static musl binary that links PostgreSQL's `libpq` (with OpenSSL, zlib, and zstd) statically.

## Prerequisites

- Docker, for the static release build
- [V](https://vlang.io) installed locally, for the dev build (`v` on your `PATH`)

## 1. Build the builder image

```sh
./build-docker-image.sh
```

This builds `vbuilder:alpine3.24`, an Alpine 3.24 image with V, static OpenSSL 3.5, and static libpq 18. The image's build arguments are:

- `V_REF`: V git ref to build (set to `master` in `build-docker-image.sh`)
- `OPENSSL_VERSION`, `PG_VERSION`: library versions (see `Dockerfile`)

The image build fails if V cannot produce a static libpq binary.

## 2. Compile the demo

Dev build (dynamic, uses your local V):

```sh
./compile.sh dev
```

Release build (static, runs inside `vbuilder:alpine3.24`):

```sh
./compile.sh release
```

The outputs are `pgclient` (dev) and `pgclient.static` (release).

## 3. Run the demo

The program reads its connection settings from environment variables:

| Variable   | Required | Default     | Description            |
|------------|----------|-------------|------------------------|
| `DBHOST`   | no       | `localhost` | Database host          |
| `DBPORT`   | no       | `5432`      | Database port          |
| `DBNAME`   | yes      |             | Database name          |
| `DBUSER`   | yes      |             | Database user          |
| `DBPASSWD` | yes      |             | Database password      |

Example:

```sh
DBHOST=localhost DBPORT=5432 DBNAME=samples DBUSER=postgres DBPASSWD='...' ./pgclient.static
```

The program prints the newest row from the `customers` table, or `No customers found` if the table is empty.

Avoid putting the password directly in shell history. You can load it from a file instead, for example with `read -rs DBPASSWD && export DBPASSWD`.
