import { handleContact } from '../../../lib/contact/handle';

export const dynamic = 'force-dynamic';

export function POST(request: Request) {
  return handleContact(request);
}
