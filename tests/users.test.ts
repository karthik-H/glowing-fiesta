import request from "supertest";
import { beforeEach, describe, expect, it } from "vitest";
import { createApp } from "../src/app.js";
import { InMemoryRepository } from "../src/shared/repository.js";
import type { UserRecord } from "../src/users/user.schema.js";

const valid = { email: "Ada@Example.com", name: "Ada", password: "correct-horse" };

describe("users API", () => {
  let app: ReturnType<typeof createApp>;
  let repo: InMemoryRepository<UserRecord>;
  beforeEach(() => {
    repo = new InMemoryRepository<UserRecord>();
    app = createApp({ userRepo: repo });
  });

  it("creates a user, normalizes email, defaults role, never returns the password", async () => {
    const res = await request(app).post("/api/users").send(valid).expect(201);
    expect(res.body).toMatchObject({ email: "ada@example.com", name: "Ada", role: "customer" });
    expect(res.body).not.toHaveProperty("password");
    expect(res.body).not.toHaveProperty("passwordHash");

    const stored = await repo.findById(res.body.id);
    expect(stored?.passwordHash).toMatch(/^scrypt\$/);
    expect(stored?.passwordHash).not.toContain(valid.password);
  });

  it("rejects invalid email, short password and unknown roles", async () => {
    const res = await request(app)
      .post("/api/users")
      .send({ email: "nope", name: "A", password: "short", role: "god" })
      .expect(400);
    const paths = res.body.error.details.map((d: { path: string }) => d.path);
    expect(paths).toEqual(expect.arrayContaining(["email", "password", "role"]));
  });

  it("rejects duplicate emails case-insensitively, on create and update", async () => {
    await request(app).post("/api/users").send(valid).expect(201);
    await request(app).post("/api/users").send({ ...valid, email: "ADA@example.com" }).expect(409);
    const { body: bob } = await request(app).post("/api/users").send({ ...valid, email: "bob@example.com" });
    await request(app).patch(`/api/users/${bob.id}`).send({ email: "ada@EXAMPLE.com" }).expect(409);
  });

  it("gets, updates and deletes a user", async () => {
    const { body } = await request(app).post("/api/users").send({ ...valid, role: "admin" });
    const got = await request(app).get(`/api/users/${body.id}`).expect(200);
    expect(got.body).toEqual(body);

    const updated = await request(app).patch(`/api/users/${body.id}`).send({ name: "Ada L." }).expect(200);
    expect(updated.body).toMatchObject({ name: "Ada L.", role: "admin", email: "ada@example.com" });
    expect(updated.body).not.toHaveProperty("passwordHash");

    await request(app).delete(`/api/users/${body.id}`).expect(204);
    await request(app).get(`/api/users/${body.id}`).expect(404);
    await request(app).delete(`/api/users/${body.id}`).expect(404);
  });

  it("re-hashes the password when it is changed", async () => {
    const { body } = await request(app).post("/api/users").send(valid);
    const before = (await repo.findById(body.id))?.passwordHash;
    await request(app).patch(`/api/users/${body.id}`).send({ password: "another-secret" }).expect(200);
    const after = (await repo.findById(body.id))?.passwordHash;
    expect(after).not.toBe(before);
    expect(after).not.toContain("another-secret");
  });

  it("lists users with filters and without password hashes", async () => {
    await request(app).post("/api/users").send(valid);
    await request(app).post("/api/users").send({ ...valid, email: "root@example.com", name: "Root", role: "admin" });

    const all = await request(app).get("/api/users").expect(200);
    expect(all.body.total).toBe(2);
    for (const u of all.body.items) expect(u).not.toHaveProperty("passwordHash");

    const admins = await request(app).get("/api/users?role=admin").expect(200);
    expect(admins.body.items.map((u: { name: string }) => u.name)).toEqual(["Root"]);

    const search = await request(app).get("/api/users?search=ADA").expect(200);
    expect(search.body.total).toBe(1);
  });
});
