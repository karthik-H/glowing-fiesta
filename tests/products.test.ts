import request from "supertest";
import { beforeEach, describe, expect, it } from "vitest";
import { createApp } from "../src/app.js";

const valid = { name: "Mug", sku: "MUG-1", priceCents: 1299, stock: 10, category: "Kitchen" };

describe("products API", () => {
  let app: ReturnType<typeof createApp>;
  beforeEach(() => {
    app = createApp();
  });

  it("creates a product with defaults applied", async () => {
    const res = await request(app).post("/api/products").send(valid).expect(201);
    expect(res.body).toMatchObject({ ...valid, description: "", currency: "USD", active: true });
    expect(res.body.id).toEqual(expect.any(String));
    expect(res.body.createdAt).toEqual(res.body.updatedAt);
  });

  it("gets a product by id and 404s for unknown ids", async () => {
    const { body } = await request(app).post("/api/products").send(valid);
    await request(app).get(`/api/products/${body.id}`).expect(200, body);
    const res = await request(app).get("/api/products/nope").expect(404);
    expect(res.body.error.code).toBe("NOT_FOUND");
  });

  it("rejects invalid input with field details", async () => {
    const res = await request(app)
      .post("/api/products")
      .send({ name: "", sku: "X", priceCents: -1, extra: true })
      .expect(400);
    expect(res.body.error.code).toBe("VALIDATION_ERROR");
    const paths = res.body.error.details.map((d: { path: string }) => d.path);
    expect(paths).toEqual(expect.arrayContaining(["name", "priceCents"]));
  });

  it("rejects non-integer prices", async () => {
    await request(app).post("/api/products").send({ ...valid, priceCents: 12.5 }).expect(400);
  });

  it("rejects duplicate SKUs case-insensitively, on create and update", async () => {
    await request(app).post("/api/products").send(valid).expect(201);
    await request(app).post("/api/products").send({ ...valid, sku: "mug-1" }).expect(409);
    const { body: other } = await request(app).post("/api/products").send({ ...valid, sku: "MUG-2" });
    await request(app).patch(`/api/products/${other.id}`).send({ sku: "MUG-1" }).expect(409);
  });

  it("partially updates without resetting omitted fields", async () => {
    const { body } = await request(app)
      .post("/api/products")
      .send({ ...valid, active: false, currency: "EUR" });
    const res = await request(app).patch(`/api/products/${body.id}`).send({ priceCents: 999 }).expect(200);
    expect(res.body).toMatchObject({ priceCents: 999, stock: 10, active: false, currency: "EUR" });
    // Updating a product's own SKU to itself is allowed
    await request(app).patch(`/api/products/${body.id}`).send({ sku: "MUG-1" }).expect(200);
  });

  it("rejects an empty update and updates to unknown ids", async () => {
    const { body } = await request(app).post("/api/products").send(valid);
    await request(app).patch(`/api/products/${body.id}`).send({}).expect(400);
    await request(app).patch("/api/products/nope").send({ stock: 1 }).expect(404);
  });

  it("deletes a product", async () => {
    const { body } = await request(app).post("/api/products").send(valid);
    await request(app).delete(`/api/products/${body.id}`).expect(204);
    await request(app).get(`/api/products/${body.id}`).expect(404);
    await request(app).delete(`/api/products/${body.id}`).expect(404);
  });

  it("lists with pagination and filters", async () => {
    await request(app).post("/api/products").send(valid);
    await request(app).post("/api/products").send({ ...valid, sku: "T-1", name: "Teapot", category: "kitchen" });
    await request(app).post("/api/products").send({ ...valid, sku: "S-1", name: "Sock", category: "Apparel", active: false });

    const all = await request(app).get("/api/products").expect(200);
    expect(all.body).toMatchObject({ total: 3, limit: 20, offset: 0 });

    const page = await request(app).get("/api/products?limit=1&offset=1").expect(200);
    expect(page.body.items).toHaveLength(1);
    expect(page.body.total).toBe(3);

    const kitchen = await request(app).get("/api/products?category=KITCHEN").expect(200);
    expect(kitchen.body.total).toBe(2);

    const search = await request(app).get("/api/products?search=tea").expect(200);
    expect(search.body.items.map((p: { name: string }) => p.name)).toEqual(["Teapot"]);

    const inactive = await request(app).get("/api/products?active=false").expect(200);
    expect(inactive.body.items.map((p: { name: string }) => p.name)).toEqual(["Sock"]);

    await request(app).get("/api/products?limit=0").expect(400);
  });

  it("returns 400 for malformed JSON", async () => {
    const res = await request(app)
      .post("/api/products")
      .set("Content-Type", "application/json")
      .send("{bad")
      .expect(400);
    expect(res.body.error.code).toBe("INVALID_JSON");
  });
});
