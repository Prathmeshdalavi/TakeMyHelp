import { LegalPage } from '../../components/legal/LegalPage';
import { pageMetadata } from '../../lib/metadata';

export const metadata = pageMetadata(
  '/cancellation-refund',
  'Cancellation and Refund Policy (draft)',
  'Draft Takemyhelp Cancellation and Refund Policy, pending legal review.',
);

export default function CancellationRefundPage() {
  return (
    <LegalPage
      title="Cancellation and Refund Policy"
      intro="This draft is not final and is not yet in force. No cancellation charge, refund amount or deadline has been approved."
      sections={[
        { heading: 'Cancelling a booking' },
        { heading: 'Rescheduling' },
        { heading: 'If the customer is not available' },
        { heading: 'If the professional does not arrive' },
        { heading: 'Refunds' },
      ]}
    />
  );
}
