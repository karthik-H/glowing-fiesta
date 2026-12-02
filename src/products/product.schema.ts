import { z } from "zod";
import { paginationSchema } from "../shared/validation.js";
import type { Entity } from "../shared/repository.js";

const productFields = {
  name: z.string().trim().min(1).max(200),
  description: z.string().max(5000),
  sku: z.string().trim().min(1).max(64),
  /** Price in the smallest currency unit (e.g. cents) to avoid floating-point errors. */
  priceCents: z.number().int().min(0),
  currency: z.string().length(3).toUpperCase(),
  stock: z.number().int().min(0),
  category: z.string().trim().min(1).max(100),
  active: z.boolean(),
};

export const createProductSchema = z.strictObject({
  ...productFields,
  description: productFields.description.default(""),
  currency: productFields.currency.default("USD"),
  stock: productFields.stock.default(0),
  category: productFields.category.optional(),
  active: productFields.active.default(true),
});

// Built from the default-free fields so a PATCH never resets omitted fields to defaults.
export const updateProductSchema = z
  .strictObject(productFields)
  .partial()
  .refine((v) => Object.keys(v).length > 0, { message: "At least one field must be provided" });

export const listProductsQuerySchema = paginationSchema.extend({
  category: z.string().optional(),
  search: z.string().optional(),
  active: z.enum(["true", "false"]).transform((v) => v === "true").optional(),
});

export type CreateProductInput = z.infer<typeof createProductSchema>;
export type UpdateProductInput = z.infer<typeof updateProductSchema>;
export type ListProductsQuery = z.infer<typeof listProductsQuerySchema>;
export type Product = Entity & CreateProductInput;
