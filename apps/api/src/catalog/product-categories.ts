/**
 * Product categories are lookups owned by the platform (spec: التصنيفات تُدار من
 * الإدارة). Both the supplier endpoints and the restaurant directory read this
 * single list, so an imported sheet can never invent a category.
 */
export interface ProductCategory {
  id: string;
  nameAr: string;
  nameEn: string;
  group: 'FOOD' | 'SUPPLIES' | 'EQUIPMENT' | 'OTHER';
}

export const PRODUCT_CATEGORIES: ProductCategory[] = [
  { id: 'pcat_food', nameAr: 'أغذية ومشروبات', nameEn: 'Food & Beverages', group: 'FOOD' },
  { id: 'pcat_vegetables', nameAr: 'خضروات وفاكهة', nameEn: 'Vegetables & Fruits', group: 'FOOD' },
  { id: 'pcat_dairy', nameAr: 'ألبان', nameEn: 'Dairy', group: 'FOOD' },
  { id: 'pcat_cleaning', nameAr: 'منظفات ومستهلكات', nameEn: 'Cleaning & Consumables', group: 'SUPPLIES' },
  { id: 'pcat_packaging', nameAr: 'مستلزمات تغليف', nameEn: 'Packaging Supplies', group: 'SUPPLIES' },
  { id: 'pcat_kitchen_equipment', nameAr: 'معدات مطابخ', nameEn: 'Kitchen Equipment', group: 'EQUIPMENT' },
  { id: 'pcat_coffee_equipment', nameAr: 'معدات قهوة ومشروبات', nameEn: 'Coffee & Beverage Equipment', group: 'EQUIPMENT' },
  { id: 'pcat_refrigeration', nameAr: 'معدات تبريد', nameEn: 'Refrigeration Equipment', group: 'EQUIPMENT' },
  { id: 'pcat_prep_equipment', nameAr: 'معدات تحضير', nameEn: 'Food Preparation Equipment', group: 'EQUIPMENT' },
  { id: 'pcat_furniture', nameAr: 'أثاث مطاعم', nameEn: 'Restaurant Furniture', group: 'EQUIPMENT' },
  { id: 'pcat_pos', nameAr: 'كاشير وتقنية', nameEn: 'POS & Technology', group: 'EQUIPMENT' },
  { id: 'pcat_other', nameAr: 'معدات وخدمات أخرى', nameEn: 'Other Equipment & Supplies', group: 'OTHER' },
];

/**
 * Units the catalogue understands. The Arabic labels match what the app shows,
 * so a supplier copying a product from the app into the sheet gets it right;
 * common synonyms are accepted as aliases.
 */
export const PRODUCT_UNITS: Array<{ code: string; nameAr: string; nameEn: string; aliases?: string[] }> = [
  { code: 'KG', nameAr: 'كيلو', nameEn: 'kg', aliases: ['كجم', 'كيلوجرام', 'kilo'] },
  { code: 'GRAM', nameAr: 'جرام', nameEn: 'gram', aliases: ['جم', 'g'] },
  { code: 'LITER', nameAr: 'لتر', nameEn: 'liter', aliases: ['لترات', 'l'] },
  { code: 'ML', nameAr: 'مللي', nameEn: 'ml', aliases: ['مل', 'مللي لتر'] },
  { code: 'PIECE', nameAr: 'قطعة', nameEn: 'piece', aliases: ['قطع', 'حبة', 'pcs'] },
  { code: 'PACK', nameAr: 'عبوة', nameEn: 'pack', aliases: ['باكيت', 'باكو', 'packet'] },
  { code: 'BOX', nameAr: 'كرتونة صغيرة', nameEn: 'box', aliases: ['علبة', 'صندوق'] },
  { code: 'CARTON', nameAr: 'كرتونة', nameEn: 'carton', aliases: ['كرتون', 'كراتين'] },
  { code: 'SACK', nameAr: 'شيكارة', nameEn: 'sack', aliases: ['شوال', 'جوال'] },
  { code: 'DOZEN', nameAr: 'دستة', nameEn: 'dozen', aliases: ['دست'] },
];

const normalize = (value: unknown): string =>
  String(value ?? '')
    .replace(/\u200f|\u200e/g, '')
    .replace(/\s+/g, ' ')
    .trim()
    .toLowerCase();

export function findCategory(raw: unknown): ProductCategory | undefined {
  const needle = normalize(raw);
  if (!needle) return undefined;
  return PRODUCT_CATEGORIES.find(
    (category) =>
      normalize(category.id) === needle ||
      normalize(category.nameAr) === needle ||
      normalize(category.nameEn) === needle,
  );
}

export function findUnit(raw: unknown): string | undefined {
  const needle = normalize(raw);
  if (!needle) return undefined;
  const found = PRODUCT_UNITS.find(
    (unit) =>
      normalize(unit.code) === needle ||
      normalize(unit.nameAr) === needle ||
      normalize(unit.nameEn) === needle ||
      (unit.aliases ?? []).some((alias) => normalize(alias) === needle),
  );
  return found?.code;
}

export function categoryName(categoryId: string, languageCode = 'ar'): string {
  const category = PRODUCT_CATEGORIES.find((option) => option.id === categoryId);
  if (!category) return categoryId;
  return languageCode === 'ar' ? category.nameAr : category.nameEn;
}
