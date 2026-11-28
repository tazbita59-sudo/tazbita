import * as XLSX from 'xlsx';
import {
  PRODUCT_CATEGORIES,
  PRODUCT_UNITS,
  findCategory,
  findUnit,
} from '../catalog/product-categories';

/** The exact sheet shape suppliers must follow; the template and the parser share it. */
export const IMPORT_COLUMNS = [
  { key: 'name', headerAr: 'اسم المنتج', headerEn: 'Product name', required: true },
  { key: 'category', headerAr: 'التصنيف', headerEn: 'Category', required: true },
  { key: 'unit', headerAr: 'وحدة البيع', headerEn: 'Unit', required: true },
  { key: 'price', headerAr: 'السعر', headerEn: 'Price', required: false },
  { key: 'minOrderQuantity', headerAr: 'أقل كمية', headerEn: 'Min order', required: false },
  { key: 'availability', headerAr: 'التوافر', headerEn: 'Availability', required: false },
  { key: 'description', headerAr: 'الوصف', headerEn: 'Description', required: false },
] as const;

export type ImportKey = (typeof IMPORT_COLUMNS)[number]['key'];

export interface ParsedRow {
  rowNumber: number;
  name?: string;
  categoryId?: string;
  unit?: string;
  priceMinor?: number | null;
  contactForPrice?: boolean;
  minOrderQuantity?: number;
  availability?: 'AVAILABLE' | 'OUT_OF_STOCK';
  description?: string;
  errors: string[];
}

const MAX_ROWS = 500;

const normalizeHeader = (value: string): string =>
  String(value ?? '')
    .replace(/\u200f|\u200e/g, '')
    .replace(/[\s_]+/g, '')
    .trim()
    .toLowerCase();

const HEADER_LOOKUP = new Map<string, ImportKey>();
for (const column of IMPORT_COLUMNS) {
  HEADER_LOOKUP.set(normalizeHeader(column.headerAr), column.key);
  HEADER_LOOKUP.set(normalizeHeader(column.headerEn), column.key);
  HEADER_LOOKUP.set(normalizeHeader(column.key), column.key);
}

const CONTACT_WORDS = ['اتفاق', 'اتفاق سعري', 'حسب الطلب', 'contact', 'contact for price', 'negotiable'];

function parsePrice(raw: unknown): { priceMinor?: number | null; contactForPrice?: boolean; error?: string } {
  const text = String(raw ?? '').replace(/,/g, '').replace(/\u066c/g, '').replace(/\s/g, '').trim();
  if (!text) return { priceMinor: null, contactForPrice: true };
  if (CONTACT_WORDS.includes(text.toLowerCase())) return { priceMinor: null, contactForPrice: true };
  const value = Number(text);
  if (!Number.isFinite(value) || value <= 0) {
    return { error: 'السعر لازم يكون رقم أكبر من صفر أو كلمة «اتفاق سعري».' };
  }
  return { priceMinor: Math.round(value * 100), contactForPrice: false };
}

function parseAvailability(raw: unknown): 'AVAILABLE' | 'OUT_OF_STOCK' {
  const text = String(raw ?? '').trim().toLowerCase();
  return ['غير متوفر', 'غيرمتوفر', 'out of stock', 'out_of_stock', 'oos'].includes(text)
    ? 'OUT_OF_STOCK'
    : 'AVAILABLE';
}

export class SheetFormatError extends Error {}

export function parseProductSheet(buffer: Buffer): ParsedRow[] {
  let workbook: XLSX.WorkBook;
  try {
    workbook = XLSX.read(buffer, { type: 'buffer' });
  } catch {
    throw new SheetFormatError('الملف مش مقروء. ارفع ملف Excel بصيغة xlsx أو xls أو CSV.');
  }
  const sheetName = workbook.SheetNames[0];
  if (!sheetName) throw new SheetFormatError('الملف مفيهوش أي شيت.');
  const sheet = workbook.Sheets[sheetName];

  // `raw: false` keeps numbers as displayed text, `defval` keeps empty cells stable.
  const matrix = XLSX.utils.sheet_to_json<Record<string, unknown>>(sheet, { defval: '', raw: false });
  if (matrix.length === 0) throw new SheetFormatError('الشيت فاضي — لازم صف عناوين وصف منتج واحد على الأقل.');

  const rows: ParsedRow[] = [];
  matrix.forEach((rawRow, index) => {
    if (rows.length >= MAX_ROWS) return;
    const mapped: Partial<Record<ImportKey, unknown>> = {};
    for (const [rawHeader, value] of Object.entries(rawRow)) {
      const key = HEADER_LOOKUP.get(normalizeHeader(rawHeader));
      if (key) mapped[key] = value;
    }

    // A completely empty row is not an error — suppliers often leave gaps.
    const hasValue = IMPORT_COLUMNS.some((column) => String(mapped[column.key] ?? '').trim() !== '');
    if (!hasValue) return;

    const row: ParsedRow = { rowNumber: index + 2, errors: [] };

    const name = String(mapped.name ?? '').trim();
    if (name.length < 2) row.errors.push('اسم المنتج مطلوب (حرفين على الأقل).');
    else if (name.length > 120) row.errors.push('اسم المنتج أطول من 120 حرف.');
    else row.name = name;

    const category = findCategory(mapped.category);
    if (!category) {
      row.errors.push(
        `التصنيف غير موجود. استخدم واحد من: ${PRODUCT_CATEGORIES.map((option) => option.nameAr).join(' / ')}`,
      );
    } else {
      row.categoryId = category.id;
    }

    const unit = findUnit(mapped.unit);
    if (!unit) {
      row.errors.push(`وحدة البيع غير معروفة. استخدم: ${PRODUCT_UNITS.map((item) => item.nameAr).join(' / ')}`);
    } else {
      row.unit = unit;
    }

    const price = parsePrice(mapped.price);
    if (price.error) row.errors.push(price.error);
    else {
      row.priceMinor = price.priceMinor;
      row.contactForPrice = price.contactForPrice;
    }

    const minOrderText = String(mapped.minOrderQuantity ?? '').replace(/,/g, '').trim();
    if (minOrderText) {
      const minOrder = Number(minOrderText);
      if (!Number.isInteger(minOrder) || minOrder <= 0) row.errors.push('أقل كمية لازم تكون رقم صحيح أكبر من صفر.');
      else row.minOrderQuantity = minOrder;
    }

    if (mapped.availability !== undefined) row.availability = parseAvailability(mapped.availability);

    const description = String(mapped.description ?? '').trim();
    if (description.length > 1_000) row.errors.push('الوصف أطول من 1000 حرف.');
    else if (description) row.description = description;

    rows.push(row);
  });

  if (rows.length === 0) throw new SheetFormatError('مفيش صفوف بيانات في الشيت.');
  const validRows = rows.filter((row) => row.errors.length === 0);
  if (validRows.length === 0) {
    throw new SheetFormatError('مفيش صف سليم في الشيت. راجع العمود «التصنيف» و«وحدة البيع» و«السعر».');
  }
  return rows;
}

/** Workbook the supplier downloads: the sheet + a guide sheet with the allowed values. */
export function buildImportTemplate(): Buffer {
  const rows = [
    IMPORT_COLUMNS.map((column) => column.headerAr),
    ['طماطم طازجة', 'خضروات وفاكهة', 'كجم', 12, 20, 'متوفر', 'طماطم بلدي درجة أولى'],
    ['مناديل ورقية', 'منظفات ومستهلكات', 'كرتونة', 42, 1, 'متوفر', ''],
  ];
  const sheet = XLSX.utils.aoa_to_sheet(rows);
  sheet['!cols'] = [{ wch: 28 }, { wch: 20 }, { wch: 12 }, { wch: 10 }, { wch: 10 }, { wch: 12 }, { wch: 40 }];

  const guide = XLSX.utils.aoa_to_sheet([
    ['دليل استخدام شيت المنتجات'],
    [],
    ['العمود', 'مطلوب؟', 'القيم المسموحة'],
    ['اسم المنتج', 'نعم', 'من حرفين إلى 120 حرف'],
    ['التصنيف', 'نعم', PRODUCT_CATEGORIES.map((category) => category.nameAr).join(' / ')],
    ['وحدة البيع', 'نعم', PRODUCT_UNITS.map((unit) => unit.nameAr).join(' / ')],
    ['السعر', 'لا', 'رقم بالجنيه (مثال: 12.5) أو «اتفاق سعري» أو اتركه فاضي'],
    ['أقل كمية', 'لا', 'رقم صحيح أكبر من صفر (الافتراضي 1)'],
    ['التوافر', 'لا', 'متوفر / غير متوفر (الافتراضي متوفر)'],
    ['الوصف', 'لا', 'حتى 1000 حرف'],
    [],
    ['ملاحظات'],
    ['• متغيرش أسماء الأعمدة في صف العناوين.'],
    ['• الحد الأقصى 500 صنف في الملف الواحد.'],
    ['• المنتجات اللي اسمها مكرر عندك بتتراح جنب وتظهر في التقرير.'],
    ['• الصور بتترفع من التطبيق بعد الاستيراد (اختياري).'],
  ]);
  guide['!cols'] = [{ wch: 20 }, { wch: 12 }, { wch: 90 }];

  const workbook = XLSX.utils.book_new();
  XLSX.utils.book_append_sheet(workbook, sheet, 'المنتجات');
  XLSX.utils.book_append_sheet(workbook, guide, 'دليل الاستخدام');
  return XLSX.write(workbook, { type: 'buffer', bookType: 'xlsx' }) as Buffer;
}
