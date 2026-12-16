import { CalendarClock, ClipboardCheck, IndianRupee, ListChecks, UserRoundCheck, UserRoundPlus } from 'lucide-react';
import { ComingSoon } from '../../components/ui/Badge';
import { ButtonLink } from '../../components/ui/ButtonLink';
import { IconCard } from '../../components/ui/Card';
import { PageHeader } from '../../components/ui/PageHeader';
import { Section } from '../../components/ui/Section';
import { COPY } from '../../content/site';
import { pageMetadata } from '../../lib/metadata';

export const metadata = pageMetadata(
  '/become-a-partner',
  'Become a Home-Help Partner',
  'Planned partner programme for home-help professionals. Registration is coming soon. Earnings are not guaranteed.',
);

const TOPICS = [
  { icon: CalendarClock, title: 'Flexible work', text: 'The partner app is being designed for you to choose which requests to accept.' },
  { icon: UserRoundPlus, title: 'Registration', text: 'Registration is planned through a separate partner app.' },
  { icon: UserRoundCheck, title: 'Verification', text: COPY.toBeAnnounced },
  { icon: ListChecks, title: 'Work allocation', text: 'Job requests are planned to appear in the app. Work is not guaranteed.' },
  { icon: IndianRupee, title: 'Earnings', text: `Earnings are not guaranteed. ${COPY.toBeAnnounced}` },
  { icon: ClipboardCheck, title: 'Terms of work', text: 'The draft Worker Terms are still pending approval.' },
];

export default function PartnerPage() {
  return (
    <>
      <PageHeader title="Become a partner">For home-help professionals looking for work. Partner registration is not open yet.</PageHeader>
      <Section id="what-to-expect" title="What to expect">
        <ul className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {TOPICS.map(({ icon, title, text }) => (
            <li key={title}>
              <IconCard icon={icon} title={title}>
                {text}
              </IconCard>
            </li>
          ))}
        </ul>
      </Section>
      <Section id="register" title="Register as a partner" tone="mist">
        <ComingSoon label="Partner registration" />
        <div className="mt-6 flex flex-col gap-3 sm:flex-row">
          <ButtonLink href="/contact?type=partner">Partner enquiries</ButtonLink>
          <ButtonLink href="/worker-terms" variant="secondary">
            Read the draft Worker Terms
          </ButtonLink>
        </div>
      </Section>
    </>
  );
}
