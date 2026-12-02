import { ConflictError, NotFoundError } from "../shared/errors.js";
import type { Page, Repository } from "../shared/repository.js";
import type {
  CreateProductInput,
  ListProductsQuery,
  Product,
  UpdateProductInput,
} from "./product.schema.js";

export class ProductService {
  constructor(private readonly repo: Repository<Product>) {}

  list({ limit, offset, category, search, active }: ListProductsQuery): Promise<Page<Product>> {
    const term = search?.toLowerCase();
    return this.repo.list({
      limit,
      offset,
      filter: (p) =>
        (category === undefined || p.category?.toLowerCase() === category.toLowerCase()) &&
        (active === undefined || p.active === active) &&
        (term === undefined ||
          p.name.toLowerCase().includes(term) ||
          p.description.toLowerCase().includes(term)),
    });
  }

  async get(id: string): Promise<Product> {
    const product = await this.repo.findById(id);
    if (!product) throw new NotFoundError("Product", id);
    return product;
  }

  async create(input: CreateProductInput): Promise<Product> {
    await this.assertSkuAvailable(input.sku);
    return this.repo.create(input);
  }

  async update(id: string, input: UpdateProductInput): Promise<Product> {
    await this.get(id);
    if (input.sku !== undefined) await this.assertSkuAvailable(input.sku, id);
    const updated = await this.repo.update(id, input);
    if (!updated) throw new NotFoundError("Product", id);
    return updated;
  }

  async delete(id: string): Promise<void> {
    if (!(await this.repo.delete(id))) throw new NotFoundError("Product", id);
  }

  private async assertSkuAvailable(sku: string, exceptId?: string): Promise<void> {
    const existing = await this.repo.findOne(
      (p) => p.sku.toLowerCase() === sku.toLowerCase() && p.id !== exceptId,
    );
    if (existing) throw new ConflictError(`A product with SKU '${sku}' already exists`);
  }
}
