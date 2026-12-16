import {
  Baby, Bath, BrushCleaning, ChefHat, CookingPot, HeartHandshake, Shirt, Sofa, Sparkles, Utensils, WashingMachine,
  type LucideIcon,
} from 'lucide-react';

export const SITE_URL = 'https://takemyhelp.com';

/** Every launch, availability and pricing statement comes from here, so they stay consistent. */
export const COPY = {
  comingSoon: 'Coming Soon',
  // The disclaimer and pricing lines are approved Hinglish wording: change them only with approval.
  serviceDisclaimer: 'Services launch par area ke hisaab se alag ho sakti hain.',
  pricing: 'Pricing launch ke saath announce hogi.',
  toBeAnnounced: 'Details will be announced before launch.',
} as const;

export const LAUNCH_AREAS = ['Mumbai', 'Navi Mumbai', 'Thane'] as const;

export const NAV_LINKS = [
  { href: '/services', label: 'Services' },
  { href: '/how-it-works', label: 'How It Works' },
  { href: '/become-a-partner', label: 'Become a Partner' },
  { href: '/safety', label: 'Safety' },
  { href: '/about', label: 'About' },
  { href: '/contact', label: 'Contact' },
] as const;

export const FOOTER_LINKS = [
  ...NAV_LINKS,
  { href: '/faq', label: 'FAQ' },
  { href: '/privacy', label: 'Privacy Policy (draft)' },
  { href: '/terms', label: 'Terms (draft)' },
  { href: '/cancellation-refund', label: 'Cancellation and Refund (draft)' },
  { href: '/worker-terms', label: 'Worker Terms (draft)' },
] as const;

export const serviceId = (name: string) => name.toLowerCase().replaceAll(' ', '-');

export const AREAS_TEXT = "Mumbai, Navi Mumbai and Thane";

export type Service = { name: string; description: string; icon: LucideIcon };

export const SERVICES: readonly Service[] = [
  { name: 'Utensil Cleaning', description: 'Help with washing and putting away everyday utensils.', icon: Utensils },
  { name: 'Sweeping and Mopping', description: 'Help with keeping floors clean.', icon: BrushCleaning },
  { name: 'Dusting and Cleaning', description: 'Help with dusting and general tidying.', icon: Sofa },
  { name: 'Clothes Washing and Folding', description: 'Help with laundry, from washing to folding.', icon: WashingMachine },
  { name: 'Kitchen Cleaning', description: 'Help with cleaning kitchen surfaces.', icon: CookingPot },
  { name: 'Bathroom Cleaning', description: 'Help with cleaning bathrooms.', icon: Bath },
  { name: 'Cooking', description: 'Help with preparing home meals.', icon: ChefHat },
  { name: 'Ironing', description: 'Help with pressing clothes.', icon: Shirt },
  { name: 'Deep Cleaning', description: 'A more detailed clean for the home.', icon: Sparkles },
  { name: 'Babysitting', description: 'Help with looking after children at home.', icon: Baby },
  { name: 'Elderly Care', description: 'Everyday support for older family members.', icon: HeartHandshake },
];

export const CUSTOMER_STEPS = [
  'Open the Takemyhelp app',
  'Select a service',
  'Choose duration and schedule',
  'Find an available professional',
  'Confirm your booking',
  'Receive the service',
  'Pay and share feedback',
] as const;

export const PARTNER_STEPS = [
  'Register in the partner app',
  'Complete your profile and verification',
  'See job requests',
  'Accept a job that suits you',
  'Complete the work',
] as const;

export type Faq = { question: string; answer: string };

export const FAQS: readonly Faq[] = [
  { question: 'Can I book a maid now?', answer: `Not yet. Takemyhelp is ${COPY.comingSoon.toLowerCase()}.` },
  { question: 'Which services are planned?', answer: `${SERVICES.map((s) => s.name).join(', ')}. ${COPY.serviceDisclaimer}` },
  { question: 'Which areas will you launch in?', answer: `Our planned launch areas are ${AREAS_TEXT}.` },
  { question: 'What will hourly pricing be?', answer: COPY.pricing },
  { question: 'How long can a booking be?', answer: COPY.toBeAnnounced },
  { question: 'What will professional verification involve?', answer: COPY.toBeAnnounced },
  { question: 'Which payment methods will be accepted?', answer: COPY.toBeAnnounced },
  { question: 'What is the cancellation policy?', answer: COPY.toBeAnnounced },
  { question: 'How will refunds work?', answer: COPY.toBeAnnounced },
  { question: 'How can I register as a worker?', answer: `Partner registration is ${COPY.comingSoon.toLowerCase()}.` },
  { question: 'How can I get support?', answer: COPY.toBeAnnounced },
  { question: 'When will the service be available?', answer: COPY.toBeAnnounced },
];
