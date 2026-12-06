import { createFileRoute } from '@tanstack/react-router';
import { z } from 'zod';
import { ContactForm } from '@/features/contact/components/ContactForm';
import { subjects } from '@/features/contact/contact.schema';

/** The URL keeps the subject: `/contact?subject=bug`. A wrong value is dropped, not an error. */
const searchSchema = z.object({
  subject: z.enum(subjects).optional().catch(undefined),
});

export const Route = createFileRoute('/contact')({
  validateSearch: searchSchema,
  component: ContactPage,
});

function ContactPage() {
  const { subject } = Route.useSearch();
  return <ContactForm subject={subject} />;
}
