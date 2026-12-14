-- AlterTable
ALTER TABLE "Appointment" ADD COLUMN     "callType" TEXT,
ADD COLUMN     "patientAge" INTEGER,
ADD COLUMN     "patientGender" "Gender",
ADD COLUMN     "paymentAttachment" TEXT,
ADD COLUMN     "paymentAttachmentType" TEXT,
ADD COLUMN     "symptoms" TEXT;
