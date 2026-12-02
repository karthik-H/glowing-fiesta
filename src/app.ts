import express, { type ErrorRequestHandler, type Express } from "express";
import { productRouter } from "./products/product.routes.js";
import type { Product } from "./products/product.schema.js";
import { ProductService } from "./products/product.service.js";
import { AppError } from "./shared/errors.js";
import { InMemoryRepository, type Repository } from "./shared/repository.js";
import { userRouter } from "./users/user.routes.js";
import type { UserRecord } from "./users/user.schema.js";
import { UserService } from "./users/user.service.js";

export interface AppDeps {
  productRepo?: Repository<Product>;
  userRepo?: Repository<UserRecord>;
}

const errorHandler: ErrorRequestHandler = (err, _req, res, _next) => {
  if (err instanceof AppError) {
    res.status(err.status).json({ error: { code: err.code, message: err.message, details: err.details } });
    return;
  }
  // Malformed JSON body from express.json()
  if (err?.type === "entity.parse.failed") {
    res.status(400).json({ error: { code: "INVALID_JSON", message: "Request body is not valid JSON" } });
    return;
  }
  console.error(err);
  res.status(500).json({ error: { code: "INTERNAL_ERROR", message: "Internal server error" } });
};

export function createApp(deps: AppDeps = {}): Express {
  const products = new ProductService(deps.productRepo ?? new InMemoryRepository<Product>());
  const users = new UserService(deps.userRepo ?? new InMemoryRepository<UserRecord>());

  const app = express();
  app.use(express.json());

  app.get("/health", (_req, res) => {
    res.json({ status: "ok" });
  });
  app.use("/api/products", productRouter(products));
  app.use("/api/users", userRouter(users));

  app.use((_req, res) => {
    res.status(404).json({ error: { code: "NOT_FOUND", message: "Route not found" } });
  });
  app.use(errorHandler);

  return app;
}
