import { LegalPage } from '../../components/legal/LegalPage';
import { pageMetadata } from '../../lib/metadata';

export const metadata = pageMetadata('/terms', 'Terms and Conditions (draft)', 'Draft Takemyhelp Terms and Conditions, pending legal review.');

export default function TermsPage() {
  return (
    <LegalPage
      title="Terms and Conditions"
      intro="This draft is not final and is not yet in force. Takemyhelp is coming soon and bookings are not open."
      sections={[
        { heading: 'The service' },
        { heading: 'Accounts and eligibility' },
        { heading: 'Bookings' },
        { heading: 'Pricing and payments' },
        { heading: 'Responsibilities of customers and professionals' },
        { heading: 'Complaints and disputes' },
        { heading: 'Liability' },
      ]}
    />
  );
}
