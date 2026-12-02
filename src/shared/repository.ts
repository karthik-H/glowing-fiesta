import { randomUUID } from "node:crypto";

export interface Entity {
  id: string;
  createdAt: string;
  updatedAt: string;
}

export interface Page<T> {
  items: T[];
  total: number;
  limit: number;
  offset: number;
}

export interface ListOptions<T> {
  limit: number;
  offset: number;
  filter?: (item: T) => boolean;
}

/** Storage abstraction so the in-memory store can be swapped for a database later. */
export interface Repository<T extends Entity> {
  list(options: ListOptions<T>): Promise<Page<T>>;
  findById(id: string): Promise<T | undefined>;
  findOne(predicate: (item: T) => boolean): Promise<T | undefined>;
  create(data: Omit<T, keyof Entity>): Promise<T>;
  update(id: string, data: Partial<Omit<T, keyof Entity>>): Promise<T | undefined>;
  delete(id: string): Promise<boolean>;
}

export class InMemoryRepository<T extends Entity> implements Repository<T> {
  private readonly items = new Map<string, T>();

  async list({ limit, offset, filter }: ListOptions<T>): Promise<Page<T>> {
    const all = [...this.items.values()].filter(filter ?? (() => true));
    return { items: all.slice(offset, offset + limit), total: all.length, limit, offset };
  }

  async findById(id: string): Promise<T | undefined> {
    return this.items.get(id);
  }

  async findOne(predicate: (item: T) => boolean): Promise<T | undefined> {
    for (const item of this.items.values()) if (predicate(item)) return item;
    return undefined;
  }

  async create(data: Omit<T, keyof Entity>): Promise<T> {
    const now = new Date().toISOString();
    const item = { ...data, id: randomUUID(), createdAt: now, updatedAt: now } as T;
    this.items.set(item.id, item);
    return item;
  }

  async update(id: string, data: Partial<Omit<T, keyof Entity>>): Promise<T | undefined> {
    const existing = this.items.get(id);
    if (!existing) return undefined;
    const updated = { ...existing, ...data, id, updatedAt: new Date().toISOString() } as T;
    this.items.set(id, updated);
    return updated;
  }

  async delete(id: string): Promise<boolean> {
    return this.items.delete(id);
  }
}
