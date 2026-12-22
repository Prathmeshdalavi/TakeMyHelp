import { BadgeCheck, FileText, LifeBuoy, Lock, ShieldCheck, UsersRound } from 'lucide-react';
import { ButtonLink } from '../../components/ui/ButtonLink';
import { IconCard } from '../../components/ui/Card';
import { PageHeader } from '../../components/ui/PageHeader';
import { Section } from '../../components/ui/Section';
import { COPY } from '../../content/site';
import { pageMetadata } from '../../lib/metadata';

export const metadata = pageMetadata(
  '/safety',
  'Our Approach to Safety',
  'How Takemyhelp is preparing its safety approach, support and data protection. Details will be announced before launch.',
);

const TOPICS = [
  { icon: BadgeCheck, title: 'Identity verification' },
  { icon: FileText, title: 'KYC' },
  { icon: UsersRound, title: 'Customer safety' },
  { icon: ShieldCheck, title: 'Booking verification' },
  { icon: LifeBuoy, title: 'Support and complaints' },
  { icon: Lock, title: 'Privacy and data protection' },
];

export default function SafetyPage() {
  return (
    <>
      <PageHeader title="Our Approach to Safety">
        We are preparing our safety approach and support process. {COPY.toBeAnnounced}
      </PageHeader>
      <Section id="topics" title="What we will explain">
        <ul className="rise grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {TOPICS.map(({ icon, title }) => (
            <li key={title}>
              <IconCard icon={icon} title={title}>
                To be announced.
              </IconCard>
            </li>
          ))}
        </ul>
        <div className="mt-8">
          <ButtonLink href="/privacy" variant="secondary">
            Read the draft Privacy Policy
          </ButtonLink>
        </div>
      </Section>
    </>
  );
}
