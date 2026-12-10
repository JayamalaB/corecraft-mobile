import mongoose from 'mongoose';
import { Category } from '../src/modules/catalogue/category.model.js';
import { Service } from '../src/modules/catalogue/service.model.js';

const MONGO_URI = process.env.MONGO_URI || 'mongodb://localhost:27017/corecraft';

const categories = [
  { name: 'CCTV & Security', slug: 'cctv-security', icon: '📷', order: 1 },
  { name: 'Biometric Systems', slug: 'biometric', icon: '🔐', order: 2 },
  { name: 'Network & WiFi', slug: 'network-wifi', icon: '📡', order: 3 },
  { name: 'Electrical', slug: 'electrical', icon: '⚡', order: 4 },
  { name: 'Plumbing', slug: 'plumbing', icon: '🔧', order: 5 },
  { name: 'AC Service', slug: 'ac-service', icon: '❄️', order: 6 },
  { name: 'Carpentry', slug: 'carpentry', icon: '🪚', order: 7 },
  { name: 'Painting', slug: 'painting', icon: '🎨', order: 8 },
];

async function seed() {
  await mongoose.connect(MONGO_URI);
  console.log('Connected to MongoDB');

  // Upsert categories
  for (const cat of categories) {
    await Category.findOneAndUpdate({ slug: cat.slug }, cat, { upsert: true, new: true });
  }
  console.log(`✓ ${categories.length} categories seeded`);

  // Seed a sample CCTV service with requirement template
  const cctvCat = await Category.findOne({ slug: 'cctv-security' });
  if (cctvCat) {
    await Service.findOneAndUpdate(
      { name: 'CCTV Installation', categoryId: cctvCat._id },
      {
        name: 'CCTV Installation',
        categoryId: cctvCat._id,
        description: 'Professional CCTV camera installation with cable management and DVR/NVR setup.',
        bookingMode: 'ADMIN_QUOTE',
        requirementTemplate: [
          { key: 'cameraCount', label: 'Number of cameras', type: 'number', required: true },
          {
            key: 'cameraType',
            label: 'Camera type',
            type: 'select',
            options: ['Bullet', 'Dome', 'PTZ', 'Fisheye'],
            required: true,
          },
          { key: 'outdoorCameras', label: 'Any outdoor cameras?', type: 'boolean', required: true },
          {
            key: 'propertyType',
            label: 'Property type',
            type: 'select',
            options: ['Home', 'Office', 'Shop', 'Warehouse', 'Other'],
            required: true,
          },
          {
            key: 'existingSystem',
            label: 'Existing CCTV system?',
            type: 'boolean',
            required: false,
          },
          { key: 'additionalNotes', label: 'Additional notes', type: 'text', required: false },
        ],
        active: true,
      },
      { upsert: true, new: true },
    );
    console.log('✓ CCTV Installation service seeded');
  }

  await mongoose.disconnect();
  console.log('Done');
}

seed().catch((err) => {
  console.error('Seed failed:', err);
  process.exit(1);
});
