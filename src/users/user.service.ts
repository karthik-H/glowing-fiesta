import { ConflictError, NotFoundError } from "../shared/errors.js";
import type { Entity, Page, Repository } from "../shared/repository.js";
import { hashPassword } from "./password.js";
import type {
  CreateUserInput,
  ListUsersQuery,
  PublicUser,
  UpdateUserInput,
  UserRecord,
} from "./user.schema.js";

function toPublic({ passwordHash: _omit, ...user }: UserRecord): PublicUser {
  return user;
}

export class UserService {
  constructor(private readonly repo: Repository<UserRecord>) {}

  async list({ limit, offset, role, search }: ListUsersQuery): Promise<Page<PublicUser>> {
    const term = search?.toLowerCase();
    const page = await this.repo.list({
      limit,
      offset,
      filter: (u) =>
        (role === undefined || u.role === role) &&
        (term === undefined || u.name.toLowerCase().includes(term) || u.email.includes(term)),
    });
    return { ...page, items: page.items.map(toPublic) };
  }

  async get(id: string): Promise<PublicUser> {
    return toPublic(await this.getRecord(id));
  }

  async create({ password, ...input }: CreateUserInput): Promise<PublicUser> {
    await this.assertEmailAvailable(input.email);
    const user = await this.repo.create({ ...input, passwordHash: await hashPassword(password) });
    return toPublic(user);
  }

  async update(id: string, { password, ...input }: UpdateUserInput): Promise<PublicUser> {
    await this.getRecord(id);
    if (input.email !== undefined) await this.assertEmailAvailable(input.email, id);
    const changes: Partial<Omit<UserRecord, keyof Entity>> = { ...input };
    if (password !== undefined) changes.passwordHash = await hashPassword(password);
    const updated = await this.repo.update(id, changes);
    if (!updated) throw new NotFoundError("User", id);
    return toPublic(updated);
  }

  async delete(id: string): Promise<void> {
    if (!(await this.repo.delete(id))) throw new NotFoundError("User", id);
  }

  private async getRecord(id: string): Promise<UserRecord> {
    const user = await this.repo.findById(id);
    if (!user) throw new NotFoundError("User", id);
    return user;
  }

  private async assertEmailAvailable(email: string, exceptId?: string): Promise<void> {
    const existing = await this.repo.findOne((u) => u.email === email && u.id !== exceptId);
    if (existing) throw new ConflictError(`A user with email '${email}' already exists`);
  }
}
