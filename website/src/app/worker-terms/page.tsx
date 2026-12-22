import { LegalPage } from '../../components/legal/LegalPage';
import { pageMetadata } from '../../lib/metadata';

export const metadata = pageMetadata('/worker-terms', 'Worker Terms (draft)', 'Draft Takemyhelp Worker Terms, pending legal review.');

export default function WorkerTermsPage() {
  return (
    <LegalPage
      title="Worker Terms"
      intro="This draft is not final and is not yet in force. Partner registration is not open."
      sections={[
        { heading: 'Eligibility and registration' },
        { heading: 'Verification' },
        { heading: 'Job requests and acceptance' },
        { heading: 'Conduct' },
        { heading: 'Earnings and payouts', body: <p>Earnings are not guaranteed. Details will be announced before launch.</p> },
        { heading: 'Suspension and removal' },
        { heading: 'Personal data' },
      ]}
    />
  );
}
