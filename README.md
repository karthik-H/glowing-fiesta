# glowing-fiesta

E-commerce REST service in TypeScript (Express 5 + Zod) with CRUD for **products** and **users**.

## Run

```bash
npm install
npm run dev        # watch mode on http://localhost:3000 (PORT to override)
npm test           # vitest + supertest
npm run build && npm start
```

Data is kept in memory and reset on restart. Storage sits behind the `Repository<T>` interface
(`src/shared/repository.ts`); pass your own implementation to `createApp({ productRepo, userRepo })`
to plug in a database.

## API

| Method | Path | Description |
| --- | --- | --- |
| GET | `/health` | Liveness check |
| GET | `/api/products` | List: `limit` (1–100, default 20), `offset`, `category`, `search`, `active` |
| GET | `/api/products/:id` | Get one |
| POST | `/api/products` | Create |
| PATCH | `/api/products/:id` | Partial update |
| DELETE | `/api/products/:id` | Delete (204) |
| GET | `/api/users` | List: `limit`, `offset`, `role`, `search` |
| GET | `/api/users/:id` | Get one |
| POST | `/api/users` | Create |
| PATCH | `/api/users/:id` | Partial update |
| DELETE | `/api/users/:id` | Delete (204) |

**Product**: `name`, `sku` (unique, case-insensitive), `priceCents` (integer), `currency` (default `USD`),
`stock` (default 0), `description` (default `""`), `category` (optional), `active` (default `true`).

**User**: `email` (unique, stored lower-case), `name`, `password` (8–128 chars, stored as a scrypt hash and
never returned), `role` (`customer` | `admin`, default `customer`).

Lists return `{ items, total, limit, offset }`. Errors return `{ error: { code, message, details? } }` with
`400 VALIDATION_ERROR` / `INVALID_JSON`, `404 NOT_FOUND`, or `409 CONFLICT`. Unknown fields are rejected.

> The API has no authentication yet: any caller can create, change or delete users and products.
