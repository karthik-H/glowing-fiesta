import { Router } from "express";
import { parse } from "../shared/validation.js";
import {
  createProductSchema,
  listProductsQuerySchema,
  updateProductSchema,
} from "./product.schema.js";
import type { ProductService } from "./product.service.js";

export function productRouter(service: ProductService): Router {
  const router = Router();

  router.get("/", async (req, res) => {
    res.json(await service.list(parse(listProductsQuerySchema, req.query)));
  });

  router.get("/:id", async (req, res) => {
    res.json(await service.get(req.params.id));
  });

  router.post("/", async (req, res) => {
    res.status(201).json(await service.create(parse(createProductSchema, req.body)));
  });

  router.patch("/:id", async (req, res) => {
    res.json(await service.update(req.params.id, parse(updateProductSchema, req.body)));
  });

  router.delete("/:id", async (req, res) => {
    await service.delete(req.params.id);
    res.status(204).end();
  });

  return router;
}
