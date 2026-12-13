// Optional: inserts one demo doctor so there's something to see in the
// Flutter Web app without waiting on a real Firebase signup/approval flow.
// Synthetic data only — matches "use synthetic demonstration data" from
// the brief. Safe to run more than once (upserts on firebaseUid).
require('dotenv').config();
const { PrismaClient, Role } = require('@prisma/client');

const prisma = new PrismaClient();

async function main() {
  const doctorUser = await prisma.user.upsert({
    where: { firebaseUid: 'demo-doctor-uid' },
    update: {},
    create: {
      firebaseUid: 'demo-doctor-uid',
      role: Role.DOCTOR,
      name: 'د. سارة أحمد',
      phone: '0599112233',
    },
  });

  const profile = await prisma.doctorProfile.upsert({
    where: { userId: doctorUser.id },
    update: {
      specialty: 'قلب وأوعية دموية',
      subSpecialty: 'Heart failure',
      price: 120,
    },
    create: {
      userId: doctorUser.id,
      specialty: 'قلب وأوعية دموية',
      subSpecialty: 'Heart failure',
      bio: 'استشارية أمراض قلب بخبرة 10 سنوات',
      price: 120,
      clinicCity: 'Gaza',
      clinicArea: 'Rimal',
      clinicStreet: 'Omar Al-Mukhtar St',
      offersClinicVisit: true,
      offersHomeVisit: true,
      ratingAvg: 4.6,
      ratingCount: 23,
    },
  });

  console.log('Seeded demo doctor profile id:', profile.id);
}

main()
  .catch((e) => {
    console.error(e);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
