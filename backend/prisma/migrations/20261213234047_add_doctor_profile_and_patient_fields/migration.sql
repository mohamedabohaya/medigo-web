-- CreateEnum
CREATE TYPE "Gender" AS ENUM ('MALE', 'FEMALE');

-- AlterTable
ALTER TABLE "DoctorProfile" ADD COLUMN     "availableTimes" JSONB,
ADD COLUMN     "bankPalestineNumber" TEXT,
ADD COLUMN     "clinicImages" JSONB,
ADD COLUMN     "clinicName" TEXT,
ADD COLUMN     "jawwalPayNumber" TEXT,
ADD COLUMN     "personalImage" TEXT,
ADD COLUMN     "priceHomeVisit" DECIMAL(10,2),
ADD COLUMN     "pricePhoneConsult" DECIMAL(10,2),
ADD COLUMN     "waitingTime" TEXT;

-- AlterTable
ALTER TABLE "User" ADD COLUMN     "birthDate" TIMESTAMP(3),
ADD COLUMN     "gender" "Gender";
