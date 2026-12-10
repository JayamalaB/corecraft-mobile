import { Category, ICategory } from './category.model.js';
import { Service, IService } from './service.model.js';

export async function getActiveCategories(): Promise<ICategory[]> {
  return Category.find({ active: true }).sort({ order: 1, name: 1 });
}

export async function getServicesByCategory(categorySlug: string): Promise<{
  category: ICategory;
  services: IService[];
}> {
  const category = await Category.findOne({ slug: categorySlug, active: true });
  if (!category) throw new Error('Category not found');
  const services = await Service.find({ categoryId: category._id, active: true });
  return { category, services };
}

export async function getAllCatalogueWithServices(): Promise<
  Array<{ category: ICategory; services: IService[] }>
> {
  const categories = await getActiveCategories();
  return Promise.all(
    categories.map(async (cat) => ({
      category: cat,
      services: await Service.find({ categoryId: cat._id, active: true }),
    })),
  );
}
