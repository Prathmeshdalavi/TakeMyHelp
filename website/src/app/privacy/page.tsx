import { LegalPage } from '../../components/legal/LegalPage';
import { pageMetadata } from '../../lib/metadata';

export const metadata = pageMetadata('/privacy', 'Privacy Policy (draft)', 'Draft Takemyhelp Privacy Policy, pending legal review.');

export default function PrivacyPage() {
  return (
    <LegalPage
      title="Privacy Policy"
      intro="This draft is not final and is not yet in force."
      sections={[
        {
          heading: 'Contact enquiries',
          body: (
            <p>
              The contact form is not active yet, so no enquiry is collected, sent or stored. How enquiries are used,
              who receives them and how long they are kept will be written here before the form is switched on.
            </p>
          ),
        },
        { heading: 'Information the apps will collect' },
        { heading: 'How information will be used and shared' },
        { heading: 'How long information will be kept' },
        { heading: 'Your choices and rights' },
        { heading: 'Cookies and analytics' },
        { heading: 'Privacy contact' },
      ]}
    />
  );
}
