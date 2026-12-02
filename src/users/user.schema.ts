import { z } from "zod";
import { paginationSchema } from "../shared/validation.js";
import type { Entity } from "../shared/repository.js";

export const userRoles = ["customer", "admin"] as const;

const userFields = {
  email: z.email().trim().toLowerCase(),
  name: z.string().trim().min(1).max(200),
  password: z.string().min(8).max(128),
  role: z.enum(userRoles),
};

export const createUserSchema = z.strictObject({
  ...userFields,
  role: userFields.role.default("customer"),
});

// Built from the default-free fields so a PATCH never resets omitted fields to defaults.
export const updateUserSchema = z
  .strictObject(userFields)
  .partial()
  .refine((v) => Object.keys(v).length > 0, { message: "At least one field must be provided" });

export const listUsersQuerySchema = paginationSchema.extend({
  role: z.enum(userRoles).optional(),
  search: z.string().optional(),
});

export type CreateUserInput = z.infer<typeof createUserSchema>;
export type UpdateUserInput = z.infer<typeof updateUserSchema>;
export type ListUsersQuery = z.infer<typeof listUsersQuerySchema>;

/** Stored shape: the plain password is never kept. */
export type UserRecord = Entity & Omit<CreateUserInput, "password"> & { passwordHash: string };
/** Shape returned by the API. */
export type PublicUser = Omit<UserRecord, "passwordHash">;
