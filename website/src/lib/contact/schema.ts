import { z } from 'zod';

export const ENQUIRY_TYPES = ['customer', 'partner'] as const;
export type EnquiryType = (typeof ENQUIRY_TYPES)[number];

export const PARTNER_SUBJECT = 'Partner registration';

// Name and subject may end up in email headers, so no line breaks or other control characters.
const singleLine = (label: string, min: number, max: number) =>
  z
    .string()
    .trim()
    .min(min, `${label} must be at least ${min} characters.`)
    .max(max, `${label} must be at most ${max} characters.`)
    .regex(/^[^\p{Cc}\p{Zl}\p{Zp}]*$/u, `${label} must be a single line.`);

export const enquirySchema = z.object({
  type: z.enum(ENQUIRY_TYPES, 'Choose an enquiry type.'),
  name: singleLine('Name', 2, 80),
  email: z.string().trim().max(254, 'Email is too long.').pipe(z.email('Enter a valid email address.')),
  subject: singleLine('Subject', 3, 120),
  message: z
    .string()
    .trim()
    .min(10, 'Message must be at least 10 characters.')
    .max(2000, 'Message must be at most 2000 characters.'),
  consent: z.literal(true, 'Please agree before continuing.'),
});

export type Enquiry = z.infer<typeof enquirySchema>;
export type FieldErrors = Partial<Record<keyof Enquiry, string>>;

export function fieldErrors(error: z.ZodError): FieldErrors {
  const errors: FieldErrors = {};
  for (const issue of error.issues) {
    const field = issue.path[0] as keyof Enquiry | undefined;
    if (field && !errors[field]) errors[field] = issue.message;
  }
  return errors;
}
