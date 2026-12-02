import { Router } from "express";
import { parse } from "../shared/validation.js";
import { createUserSchema, listUsersQuerySchema, updateUserSchema } from "./user.schema.js";
import type { UserService } from "./user.service.js";

export function userRouter(service: UserService): Router {
  const router = Router();

  router.get("/", async (req, res) => {
    res.json(await service.list(parse(listUsersQuerySchema, req.query)));
  });

  router.get("/:id", async (req, res) => {
    res.json(await service.get(req.params.id));
  });

  router.post("/", async (req, res) => {
    res.status(201).json(await service.create(parse(createUserSchema, req.body)));
  });

  router.patch("/:id", async (req, res) => {
    res.json(await service.update(req.params.id, parse(updateUserSchema, req.body)));
  });

  router.delete("/:id", async (req, res) => {
    await service.delete(req.params.id);
    res.status(204).end();
  });

  return router;
}
